# デプロイ戦略パターン

選んだ戦略の実現方法・承認・ロールバックの手順。戦略は設計で決まったものに従う。設計に無ければ、通常の更新は Rolling、止められない本番は Blue/Green、リスクの高い変更を段階的に出すなら Canary、止めない戦略を採れず、停止を許せるなら Recreate を選び、理由を実装サマリーに書く。DB のスキーマ変更を伴うときは、戦略を決めた直後に [db-migration-delivery.md](db-migration-delivery.md) の 4 軸を決める（失敗時の扱いは戦略ごとに違う）。

| 戦略 | 実現 |
|------|----------------------|
| Rolling | ECS のサービス更新（既定の動作） |
| Blue/Green | ECS Blue/Green、または ALB の重み付け |
| Canary | ALB の加重ターゲットグループ / Lambda エイリアスの重み付け |
| Recreate | 停止してから起動（`docker compose down` → `up`）。ダウンタイムが出る |

## GitHub Environments 承認フロー設計

開発ブランチへの push → dev（自動）、mainline への push → staging（自動）→ **production（人の承認の後）**。

| 環境 | 保護 |
|---|---|
| `dev` | なし |
| `staging` | なし、または Required reviewers 1 名 |
| `production` | **Required reviewers を最低 1 名**・デプロイできるブランチを mainline に限る・Wait timer は任意 |

- **Required reviewers は、GitHub Free・Pro・Team では public リポジトリでしか使えない**（出典: https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments 。2026-12 に照合）。使えない構成で `environment: production` とだけ書くと、承認なしで本番へ進む。そのときは production を push で動かさず、人が `workflow_dispatch` で起動する形にし、承認の代わりであることを人に伝える。
  - `cd-deploy` の雛形では、`deploy-prod` の `if` から push の条件を消し、手動側に `github.ref == 'refs/heads/{MAIN_BRANCH}'` を足し（無いとどのブランチからでも本番へ出せる）、`needs` を `check-ci` に替える（`deploy-staging` のままだと、手動の実行で staging が skip され、production も skip されて緑のまま終わる）。
  - `coding-cdk` の雛形には `workflow_dispatch` も `check-ci` も無い。起動の口を足し、`deploy-prod` の `if` を手動の起動と `{MAIN_BRANCH}` に限る形へ替え、`needs: deploy-staging` を外す（残すと同じく skip されて緑のまま終わる）。
- **GitHub Free の private リポジトリでは、environment の secret とデプロイ元ブランチの制限も使えない**（出典は上と同じ）。その構成では deploy の job に `environment:` を書かず、環境ごとのロールの `sub` をブランチの形で縛り、ARN は環境ごとに別の名前のリポジトリ secret に置く。
- 保護の設定は人が行う（リポジトリの Settings → Environments）。
- mainline は既定ブランチの実際の名前（`gh repo view --json defaultBranchRef -q .defaultBranchRef.name`）。開発ブランチとは別名でなければならない（同じだと 1 回の push で 3 環境が同時に発火する）。`main` の決め打ちは、mainline が違う名前のとき job が skip されるだけで赤くならない。

## ロールバック手順

**どのパターンも本番を変えるので、AI は状態と打つコマンドを示し、実行は人の指示を受けてから行う**。DB の縮約（列の削除など）が済んでいると、コードだけを戻しても動かない（[db-migration-delivery.md](db-migration-delivery.md) の軸 2）。

### パターン 1: revert の PR で前の状態へ戻す（推奨）

原因の変更を revert する PR を mainline へ出し、merge で CD を動かす。

```bash
# mainline ブランチ名を実測する（決め打ちしない）
MAIN_BRANCH="$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name)"

# 本番に出ている mainline の先端を起点にする（今いるブランチの HEAD ではない）
git fetch origin
# --no-track: 宛先を書かない push が mainline へ向かわないように、upstream を付けない
git switch --no-track -c "rollback/{説明}" "origin/$MAIN_BRANCH"

# 原因の変更のコミットを指定する（merge commit なら -m 1 を足す）
git revert --no-commit {原因のコミット}
git commit -m "revert: {説明} (#N)"
git push origin "rollback/{説明}"
gh pr create --base "$MAIN_BRANCH" --head "rollback/{説明}" --fill
```

- **最後の PR 作成は人が打つ形の例**。shirokuma-flow を導入したリポで AI が打つ回は `shirokuma-flow pr create --base <mainline> --head <rollback ブランチ> --title <題>`（本文は `--body` / `--body-file`）を使う（shirokuma-hooks を入れた構成では、生の PR 作成は hook が止める）。
- **起点を明示する**。`git revert HEAD` を feature ブランチの上で打つと、本番と関係のないコミットを戻し、余計な差分まで PR に入る。
- **ブランチ名を決め打ちしない**。mainline を移した後も旧 `main` が残っているリポでは、`git push origin main` が成功して CD が動かず、ロールバックが静かに空振りする。
- `"$MAIN_BRANCH"` などの引用符は外さない（語の分割と glob の展開で壊れる）。
- **PR を経由しても、保護は残る**。required reviewers や required status checks があると、緊急時もそれを待つ。緊急時の扱い（誰が承認できるか・管理者の merge を許すか）を平時に決めておくよう、人に伝える。保護を外す・迂回する操作は AI が選ばない。
- 取り消せない操作・外へ出る操作（本番へのデプロイ・データの削除・保護や権限の変更）は、パターンによらず、人の明示の指示が無いまま AI が打たない（`coding-cdk` の「宣言した環境へのデプロイ」で任された権限の変更だけは、その節に従う）。

### パターン 2: GitHub Actions の re-run（緊急時）

前の成功した run を `gh run list --workflow=cd.yml --limit 5` で探し、再実行する。人が打つなら `gh run rerun {run-id}`、shirokuma-flow を導入したリポで AI が打つなら `shirokuma-flow run rerun <run の id か URL>`（失敗した job だけなら `--failed`）。

### パターン 3: ECS の手動ロールバック（最終手段）

```bash
# 現在のタスク定義
aws ecs describe-services --cluster {cluster-name} --services {service-name} \
  --query 'services[0].taskDefinition'

# 前のリビジョンへ戻す（人が打つ）
aws ecs update-service --cluster {cluster-name} --service {service-name} \
  --task-definition {family-name}:{previous-revision}
```

コードと workflow は新しい版のままなので、次のデプロイで元に戻る。パターン 1 を続けて行う。

## デプロイ前チェックリスト

- [ ] CI のテストとビルドが通っている
- [ ] staging で動作を確かめた（スモークテスト）
- [ ] DB のスキーマ変更があれば、打つ位置を決め、その位置に要る互換性を確かめた（[db-migration-delivery.md](db-migration-delivery.md) の軸 2）
- [ ] ロールバックできるか（段 1 と段 3 を同じデプロイに混ぜていないか）
- [ ] デプロイ後のアラートの閾値と通知先

## デプロイの後の確かめ

デプロイの成功の表示だけで終えず、次の順に確かめる。前で外れたら、後ろへ進まない。

1. **デプロイした版が動いているか**: 実行中のタスク（関数）が、デプロイした commit のイメージを使っている。前の版が動き続けていても 2〜4 は通るので、最初に見る。
2. **生存**: ヘルスチェックが応答する。
3. **DB に届く応答**: DB を読む経路が応答する（ヘルスチェックは DB に触れない軽い経路に向けるので、2 では分からない）。
4. **画面**: 主要な画面が開く。

- **本番には、状態を変えない要求だけを送る**。GET でも、書き込みを起こす口は除く。
- **出力は、合否・パス・件数だけにする**。応答の本文や秘密の値をログに残さない。
- 追試状況: `要確認（未追試）`。版の確かめは `未確認`。前の版が動いたままの状態を本番ではない環境で作り、1 で落ちることを確かめる。

## イメージのタグを commit から作り、上書きさせない

- コンテナイメージのタグは commit の SHA から作る（`latest` や日付を使わない）。ECR のリポジトリは `imageTagMutability: IMMUTABLE`（CDK では `TagMutability.IMMUTABLE`）にする。作業ツリーに未コミットの変更があれば（`git status --porcelain` が空でなければ）ビルドと push を止める。
- **何を防ぐか**: 同じタグを別の中身で上書きできると、どの commit が本番で動いているかが分からなくなり、前のタグへ戻すロールバックが前の中身へ戻らない。未コミットの変更を含むビルドは、タグの commit とは違う中身になる。
- 追試状況: `要確認（未追試）`。ECR が同じタグの push を拒むことは本物のレジストリで確かめる。aws-cdk-lib 2.274.0 の `TagMutability` に `IMMUTABLE` があることは型定義で照合した。

## CI を使わず手元から deploy する型

CI を置かない（置けない）構成で手元から deploy するときは、deploy のスクリプトに次の止め方を入れる。CI がある構成では CI の deploy を使う。

| 止め方 | 何を防ぐか |
|---|---|
| 引数は許可した値（環境名など）の一覧に当たるものだけ受ける | 打ち間違いの環境名や余計な引数で、意図しない宛先・挙動になる |
| 挙動を変える環境変数（`AWS_PROFILE`・`AWS_REGION`・`CDK*` など）や、ユーザー設定（`~/.cdk.json` 等）があれば止める | 打った人の手元の設定で宛先や挙動が変わる（人によって結果が違う） |
| 書き込む前に宛先のアカウント ID とリージョン（`aws sts get-caller-identity` の結果）を表示し、環境名を手で入力させる | 別のアカウント（本番など）の資格のまま deploy する |

環境名の手入力は人が行う（AI が代わりに入力しない）。CDK で `coding-cdk` の「宣言した環境へのデプロイ」の判定が `ai` の回は、宛先の照合が手入力の代わりになるので、AI は手入力を求めるスクリプトではなく、同じ節の形で `cdk deploy` を打つ。判定が見るのは宛先と CDK の設定までなので、スクリプトがほかの検査（`AWS_PROFILE`・`AWS_REGION`・資格のアカウントなど）も持つ回は、同じことを打つ前に確かめ、確かめられない回は人へ渡す。上の止め方の追試状況: `要確認（未追試）`。止める対象の環境変数とユーザー設定の一覧は、使う CLI の版のドキュメントで確かめる。
