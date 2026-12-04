# デプロイ戦略パターン

## 戦略の比較と選択

戦略（Rolling / Blue/Green / Canary / Recreate）の比較表（概要・ダウンタイム・ロールバック速度・適用場面）と選択基準は、designing-cicd の `reference/patterns/cicd-design-patterns.md`「デプロイ戦略選択」節が持つ。本ファイルは選んだ戦略の実現方法と手順を持ち、比較表は持たない。

> **DB スキーマ変更を伴うデプロイ**では、戦略の選択だけでは決まらない軸が 4 つ残る（実行媒体・打つ位置・失敗時の扱い・ネットワーク）。**戦略を決めた直後に** [db-migration-delivery.md](db-migration-delivery.md) を読んで 4 軸を決める。**失敗時の扱いは戦略ごとに違う**ので、同ファイルの「軸 3: 失敗時の扱い（デプロイ戦略ごと）」を選んだ戦略と対応させて読む。

### GitHub Actions での実現

| 戦略 | GitHub Actions の実装 |
|------|----------------------|
| Rolling | ECS Update Service / Kubernetes apply（デフォルト動作） |
| Blue/Green | ECS Blue/Green（CodeDeploy 統合）または ALB 重み付けルーティング |
| Canary | ALB の加重ターゲットグループ / Lambda エイリアスの重み付け |
| Recreate | `docker compose down && docker compose up` / ECS Force New Deployment |

## GitHub Environments 承認フロー設計

### 推奨構成（3環境）

```
開発ブランチ push      → dev 環境（自動デプロイ）
                              ↓ 成功
mainline ブランチ push → staging 環境（自動デプロイ）
                              ↓ 成功 + 手動承認
                        production 環境（手動承認後デプロイ）
```

> **mainline** はそのリポジトリの既定ブランチ（`main` / `master` / `develop` 等）。`gh repo view --json defaultBranchRef -q .defaultBranchRef.name` で確認する。**開発ブランチ**は dev 環境へ自動デプロイする別のブランチ（`develop` / `dev` 等）で、**mainline とは必ず別名**でなければならない（同じだと 1 回の push で dev / staging / prod が同時に発火する）。開発ブランチを持たない運用なら dev 経路そのものを削除する。
>
> ワークフローの `on.push.branches` や `if:` 条件、および**本ファイル中の shell 例に出るブランチ名**は、すべて自分のリポジトリの実際の名前に読み替えること。`main` 決め打ちは、mainline が `main` でないときデプロイが赤くならずに skip される＝**沈黙する**失敗になる。

### GitHub Environments 設定手順

1. リポジトリ Settings → Environments → New environment
2. 各環境を作成:
   - `dev`: Protection rules なし（自動）
   - `staging`: Protection rules なし（自動、または Required reviewers 1名）
   - `production`: Required reviewers（最低1名）+ Wait timer（任意）

### ワークフローでの参照

```yaml
jobs:
  deploy-dev:
    environment: dev          # 自動デプロイ
    runs-on: ubuntu-latest

  deploy-staging:
    environment: staging      # 自動または軽量承認
    needs: deploy-dev

  deploy-prod:
    environment: production   # 必須手動承認
    needs: deploy-staging
```

> `environment:` に指定する名前は GitHub Environments の名前と完全一致が必要。

### Deployment Protection Rules

| ルール | 設定箇所 | 推奨値 |
|--------|---------|--------|
| Required reviewers | GitHub Environments 設定 | production: 最低1名 |
| Wait timer | GitHub Environments 設定 | production: 0〜5分（デプロイ前の最終確認猶予） |
| Branch policy | GitHub Environments 設定 | production: mainline ブランチのみ許可 |

## ロールバック手順

### パターン 1: 前のリリースタグを再デプロイ（推奨）

前のタグを再プッシュして CD ワークフローをトリガーする。イメージタグが不変であることが前提。

```bash
# 前のリリースタグを確認
git tag -l --sort=-version:refname | head -5

# mainline ブランチ名を実測する（決め打ちしない）
MAIN_BRANCH="$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name)"

# 本番に出ている mainline の先端を起点にする（今いるブランチの HEAD ではない）
git fetch origin
# --no-track: upstream を mainline に付けない（宛先を書かない push が mainline へ向かわないように）
git switch --no-track -c "rollback/{説明}" "origin/$MAIN_BRANCH"

# revert コミットを作り、rollback ブランチ経由で mainline へ PR を出す
git revert --no-commit HEAD
git commit -m "revert: {説明} (#N)"
git push origin "rollback/{説明}"
gh pr create --base "$MAIN_BRANCH" --head "rollback/{説明}" --fill
# merge されると mainline への push で CD がトリガーされる
```

> **AI が打つ回の PR 作成は verb を使う**。上のブロックの最後の PR 作成（GitHub CLI の生のコマンド）は人が打つ形の例である。shirokuma-flow を導入したリポで AI が打つ回は `shirokuma-flow pr create --base <mainline> --head <rollback ブランチ> --title <題>`（本文は `--body` / `--body-file`）を使う。shirokuma-hooks を入れた構成では、AI が打つ生の PR 作成は hook が止める。
>
> ⚠️ **起点ブランチを明示すること**。`git revert HEAD` は実行時のカレントブランチに依存するので、feature ブランチ上でそのまま実行すると本番と無関係なコミットを revert し、PR に余計な差分まで巻き込む。上のように `origin/$MAIN_BRANCH` から切り直す。
>
> ⚠️ ブランチ名を決め打ちしないこと。mainline を `main` から移行済みでも**旧 `main` ブランチが残っている**リポジトリでは `git push origin main` が**成功してしまい**、revert が誰も見ていないブランチに積まれて CD がトリガーされない——ロールバックが静かに空振りする。緊急時ほどこの沈黙は高くつく。保護が無く緊急で直接 push する場合も、決め打ちではなく `git push origin "HEAD:$MAIN_BRANCH"` と実測値を使う。
>
> ⚠️ **二次防御層（hook の block 判定）が引用符で括った引数をどう照合するかの正本は `gate limits --sub asset-delay` の E11** で、ここには写さない（照合しない形と倒れる向きも同項が持つ）。上のブロックが `"$MAIN_BRANCH"` / `"rollback/{説明}"` を括っているのは、変数展開と空白を含みうる値を裸にすると語分割・グロブで壊れるからで、**その引用は外さない**。不可逆・外向き操作の停止境界の正本は shirokuma-flow プラグインの `autonomous-flow` skill の `reference/criteria/irreversible-operations.md`。実際の判定は `shirokuma-flow hooks evaluate` に当該コマンド形を渡して確かめられる。

> ⚠️ **PR 経由は「直接 push 禁止」は回避できるが、保護のすべてを回避できるわけではない**。required reviewers や required status checks が設定されていれば、この PR も approve と CI 完走を待たないと merge できない——緊急ロールバックで実際に詰まるのはここ。**平時のうちに**緊急時の扱い（admin merge を許可するか・誰が承認できるか・production Environments の承認者は誰か）を決めておくこと。手順として回らないことに障害中に気づくのが最悪。

### パターン 2: GitHub Actions の re-run（緊急時）

GitHub UI または CLI から前の成功した run を再実行する。

```bash
# 前の run を確認
gh run list --workflow=cd.yml --limit 5

# 特定の run を再実行
gh run rerun {run-id}
```

> **AI が打つ回の再実行は verb を使う**。上の再実行は人が打つ形の例で、shirokuma-flow を導入したリポで AI が打つ回は `shirokuma-flow run rerun <run の id か URL>` を使う（失敗したジョブだけなら `--failed`）。run の一覧を読むだけの `gh run list` は対応する verb が無い読み取りなので、そのまま使ってよい。

### パターン 3: ECS の手動ロールバック（最終手段）

```bash
# 現在のサービス設定を確認
aws ecs describe-services \
  --cluster {cluster-name} \
  --services {service-name} \
  --query 'services[0].taskDefinition'

# 前のタスク定義リビジョンにロールバック
aws ecs update-service \
  --cluster {cluster-name} \
  --service {service-name} \
  --task-definition {family-name}:{previous-revision}
```

## デプロイ前チェックリスト

| チェック項目 | 確認方法 |
|------------|---------|
| テスト全件パス | CI ワークフローの結果確認 |
| ビルド成功 | CI の build ジョブ確認 |
| staging での動作確認 | テスト・煙幕テスト（smoke test）実行 |
| マイグレーション計画 | DB スキーマ変更がある場合は前後互換性を確認。**どちらの互換性が要るかは打つ位置で決まる**ので、先に [db-migration-delivery.md](db-migration-delivery.md) の「軸 2: 打つ位置（順序）」で位置を決める |
| ロールバック可否 | 不可逆な変更（DB マイグレーション）の有無を確認。判定は [db-migration-delivery.md](db-migration-delivery.md) の「軸 2: 打つ位置（順序）」の「段 1 と段 3 を同じデプロイに混ぜない」で行う |
| 監視設定 | デプロイ後のアラート閾値・通知先を確認 |

## イメージのタグを commit から作り、上書きさせない

- コンテナイメージのタグは commit の SHA から作る（`latest` や日付を使わない）。ECR のリポジトリは `imageTagMutability: IMMUTABLE`（CDK では `TagMutability.IMMUTABLE`）にする。作業ツリーに未コミットの変更があれば（`git status --porcelain` が空でなければ）ビルドと push を止める。
- **何を防ぐか**: 同じタグを別の中身で上書きできると、どの commit が本番で動いているかが分からなくなり、前のタグへ戻すロールバックが前の中身へ戻らない。未コミットの変更を含むビルドは、タグの commit とは違う中身になる。
- 追試状況: `要確認（未追試）`。ECR が同じタグの push を拒むことは本物のレジストリで確かめる。aws-cdk-lib 2.274.0 の `TagMutability` に `IMMUTABLE` があることは型定義で照合した。

## CI を使わず手元から deploy する型

CI を置かない（置けない）構成で手元から deploy するときは、deploy のスクリプトに次の止め方を入れる。

| 止め方 | 何を防ぐか |
|---|---|
| 引数は許可した値（環境名など）の一覧に当たるものだけ受ける | 打ち間違いの環境名や余計な引数で、意図しない宛先・挙動になる |
| 挙動を変える環境変数（`AWS_PROFILE`・`AWS_REGION`・`CDK_*` など）や、ユーザー設定（`~/.cdk.json` 等）があれば止める | 打った人の手元の設定で宛先や挙動が変わる（人によって結果が違う） |
| 書き込む前に宛先のアカウント ID とリージョン（`aws sts get-caller-identity` の結果）を表示し、環境名を手で入力させる | 別のアカウント（本番など）の資格のまま deploy する |

- 追試状況: `要確認（未追試）`。止める対象の環境変数とユーザー設定の一覧は、使う CLI の版のドキュメントで確かめる。CI がある構成では CI の deploy（本ファイル「GitHub Environments 承認フロー設計」節）を使う。
