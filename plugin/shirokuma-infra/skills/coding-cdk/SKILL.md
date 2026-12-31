---
name: coding-cdk
description: AWS CDK（TypeScript）でインフラコンストラクトの実装・修正を行う。designing-aws の設計成果物をもとに L2/L3 コンストラクト実装・スタック分割・環境別設定管理・CI/CD 連携を担当。Use when 「CDK実装」「CDKコンストラクト」「CDKスタック」「インフラ実装」「cdk deploy」「cdk synth」と言われたとき。
allowed-tools: Read, Write, Edit, Bash, Grep, Glob
disable-model-invocation: true
---

# CDK コーディング

- **目的**: `designing-aws` / `designing-cdk` の設計をもとに、AWS CDK v2（TypeScript）のコンストラクトを実装・修正する。
- **始める条件**: `implement-flow` の実装の段（是正の回を含む）か、人が直接頼んだ回で、変更の対象が CDK のコード（`*-stack.ts`・`bin/*.ts`・`cdk.json`）である。リソースの選定やスタック分割を変える必要が出たら、ここで決めずに設計へ差し戻す。ローカルの compose は `coding-infra` が扱う。
- **完了**: 型チェック・`cdk synth`・テスト（在れば）が通り、下の「実装の決まり」を確かめた結果と `cdk diff` の要点を実装サマリー（`implement-flow` の品質ゲートの段で書く）に書いた。Issue へのコメントは依頼元が名指した回だけ書く。commit と PR 作成はこのスキルでは行わず、`implement-flow` の段の順序へ戻る。

## 実装

1. プロジェクトの `CLAUDE.md`・設計（Issue 本文の「AWS リソース設計」節）・既存の CDK（`cdk.json`・`bin/`・`lib/`・`aws-cdk-lib` の版）を読む。
2. 着手の前に、変更ファイルと確認事項（L2/L3 の選択の根拠・Props・スタック間の受け渡し・環境別設定の注入）を実装サマリーに書く。
3. 下のリファレンスの決まりに沿って書く。

## 実装の決まり

- **秘密値をコードに書かない**。SSM Parameter Store / Secrets Manager から参照する。
- **prod の状態を持つリソースは `RETAIN` と削除保護を付ける**（環境で分ける形は [reference/patterns/environment-config.md](reference/patterns/environment-config.md)）。
- **スタック間は Props か SSM / Secrets Manager の名前解決で渡す**。CFN export（`cdk.Fn.importValue` / `exportName`）は既定にしない（export 元のスタックの更新・削除がロックされる）。
- **設計のスタック分割を崩さない**（Network / Stateful / Stateless。cdk-nextjs の構成は Web / Data の 2 分割）。
- L1 は最終手段。L2 の escape hatch で済まないかを先に見る。`any` を使わず、Props に型を付ける。

## 検証

```bash
cd {infra-dir}
npx tsc --noEmit
npx cdk synth          # cdk-nextjs を使う構成では Docker が要る
npx cdk diff           # 実アカウントの資格が要る。引けない回は、引けなかったことを書く
npm test               # スナップショット・アサーション
```

`synth` と `diff` は、変更が効く環境ごとに `--context env=<環境名>` を付けて打つ（既定の環境だけだと、prod だけの分岐を確かめないまま通る）。

**`cdk destroy`・`cdk bootstrap` は打たない**（実 AWS を変え、取り消しにくい）。**`cdk deploy` は、下の「宣言した環境へのデプロイ」の判定が `ai` を返した回だけ打つ**。ほかの回は、コマンド・対象のスタックと環境・`cdk diff` の要点を示して人に渡す。

## 宣言した環境へのデプロイ

導入先が flow の設定（下の config キー）に本番以外の宛先と授権を宣言し、合成結果がその宛先と一致した回だけ、AI が手元から `cdk deploy` を打てる。宣言が無い構成では、AI はデプロイを打たない。その環境に CI のデプロイがあれば、手元から打たずに CI を使う。

| config キー | 意味 |
|---|---|
| `deploy.environments` | 任せる宛先。`<環境名>=aws://<アカウント ID>/<リージョン>/<スタック名>` の配列 |
| `deploy.authorizedFor: ai` | その宛先への `cdk deploy` を AI に任せる |
| `deploy.permissionChangesAuthorizedFor: ai` | 権限を広げる変更を含むデプロイも任せる（単独では何も開かない） |

宣言を AI が自分の判断で足さない（足す・変えるのは、人の依頼で起動した `changing-config` だけ）。効くのは、既定ブランチに取り込まれた後である。

1. 変更をコミットし、`git fetch origin <既定ブランチ>` を打つ（撤回された宣言を古いまま読まないため）。
2. `npx cdk synth --context env=<環境名> --output <作業ツリーの外のディレクトリの絶対パス>` で 1 回だけ合成し、以後の判定・差分・デプロイは同じ合成結果を使う。`cdk` はどれも、`cdk.json` のあるディレクトリで打つ。合成の後に `git status --porcelain` を見て、`cdk.context.json` などの変更があれば、コミットしてから合成し直す（6 で記録するコミットと中身を揃えるため）。
3. 判定を引く。`<ID>` は `npx cdk list --app <合成結果>` の各行の階層の ID で（`<ID> (<スタック名>)` と出る行は括弧より前だけ）、`*` は使わない。英数字・`-`・`_`・`/` 以外の字を含む ID は、コマンドに載せずに人へ渡す。

   ```bash
   shirokuma-flow gate deploy-target --env <環境名> --cdk-dir <cdk.json のあるディレクトリの絶対パス> --assembly <合成結果の絶対パス> --stack <ID> [--stack <ID>...]
   ```

   `operations` の `declared-env-cdk-deploy` が `runBy:"ai"` でない回は、打たずに人へ渡す（理由は `problems`）。判定が通るように引数・環境変数・設定ファイルを変えない。

   判定 JSON の `build` ブロック（`sourceMatch` / `dirty` / `degraded`・欠落した回の読み方を含む）の読み方は `shirokuma-flow gate limits --sub limits` の `H19` が正本。`stale` を名乗った回・`build` ブロックそのものが無い回は、その判定を現ソースの値として読まない。`stale` と `build.dirty: true` が同時に立つ回は、その判定を根拠に使わない。`build.dirty: null`（焼いていない）は、再現性の担保が無い側として `build.dirty: true` と同じに読む。
4. 差分を見る。
   1. `npx cdk diff --help` に `--security-only`・`--fail-on`・`broadening` のどれかが無い版では、権限の拡大を見分けられないので人へ渡す。
   2. `npx cdk diff <ID>... --app <合成結果> --exclusively --security-only --fail-on broadening` を打ち、終了コードを見る。`declared-env-cdk-deploy-permission-changes` が `runBy:"human"` の回に 0 以外なら、理由を問わず人へ渡す。
   3. `npx cdk diff <ID>... --app <合成結果> --exclusively --fail-on never` で全体の差分を読み、下の「人へ戻す変更」に当たるかを見る。差分を引けない回と迷う回は人へ渡す。
5. `npx cdk deploy <ID>... --app <合成結果> --exclusively --require-approval broadening` を打つ。
   - `--require-approval never` に替えてよいのは、権限の側の操作も `runBy:"ai"` で、「人へ戻す変更」に当たらないと 4 で確かめた回だけ（ほかに使うのは CI の workflow の中だけ）。
   - `--all`・`--yes`・`--force`・`--hotswap`・`--allow-change`・`--role-arn`・`--toolkit-stack-name` は使わない。承認待ちで止まった回に、引数を変えて通さない。
6. 環境名・スタック・コミット・権限の変更の一覧・結果を、課題か PR のコメントに残す（アカウント ID と資格の値は書かない）。失敗した回は、自動で打ち直さずに結果を読む。

**人へ戻す変更**（判定が `ai` でも、差分に 1 つでもあれば打たずに人へ渡す）

- 本番か、宣言に無い宛先へのデプロイ（別のアカウントやリージョンへ配る StackSet を含む）
- デプロイに使うロール（CI のロール・bootstrap のロール）と、その信頼と権限の変更
- 権限の上限（permissions boundary・組織のポリシー）を外す・緩める変更
- 管理者に当たる権限の付与（`AdministratorAccess`・全操作を全リソースに許す文・IAM を自由に変えられる権限）
- 宣言したアカウントの外・外部の ID 基盤・不特定の相手を信頼する変更と、リソースを一般公開する変更
- IAM ユーザーと長期のアクセスキーの作成
- データを持つリソースの削除・置き換えと、保護（削除保護・保持の設定・バックアップ）を外す変更
- 上に当たるか迷う変更

**機械が見るのは宛先と CDK の設定までで、差分が「人へ戻す変更」に当たるかは読んで決める**。読み違えても、判定を引かずに打っても、止める層は無い。権限を広げる変更も任せる導入先には、先に人が bootstrap の CloudFormation 実行ロールを絞るか permissions boundary を付けることを勧める。本番と同じアカウントを使う環境では権限の変更が本番に届くので、`deploy.permissionChangesAuthorizedFor` を置かないことを勧める。

## GitHub Actions の雛形を使うとき

[reference/templates/github-actions-cdk.yml.template](reference/templates/github-actions-cdk.yml.template) はヘッダの Placeholders 節を正本として、`{...}` を全件置き換える。

- **`{MAIN_BRANCH}` は決め打ちせず実測する**（`gh repo view --json defaultBranchRef -q .defaultBranchRef.name`）。`{DEV_BRANCH}` は必ず別名にする——同名だと 1 回の push で dev / staging / prod が同時に発火し、本番まで巻き込む。
- dev 用のブランチが無いなら、別名に置き換えず、ヘッダの手順（1〜6）で dev 経路を消す。
- 置き換えの後、`grep -rnE "\{[A-Z_]+\}" .github/workflows/` が 0 件になることを確かめる。**「緑だから置換済み」とは言えない**——ブランチ名の置き換え漏れは、workflow が動かないか job が skip されるだけで赤くならない。merge の後に、該当 job の run が実際に作られたことも確かめる（実装の段では見られないので、確かめる項目として実装サマリーと PR 本文に書く）。
- **OIDC のロール**は環境ごとに分け、信頼ポリシーの `sub` をその環境だけに限る。`environment:` を持つ job（雛形の deploy）の `sub` は `repo:{ORG}/{REPO}:environment:{環境名}` になり、雛形のヘッダの例のブランチの形では AssumeRole が拒否される。新しく作った・名前を変えた・移管したリポジトリでは、所有者とリポジトリの ID が入る形になることがあるので、実際のトークンの `sub` で確かめる。
- **`environment:` の形はブランチを縛らない**。ブランチの制限も承認も無いと、ブランチを push できる人なら誰でも `environment: production` と書いた workflow で本番のデプロイロールへ届く。GitHub Environments の側で、production にデプロイできるブランチを `{MAIN_BRANCH}` に置いたブランチだけに限る（設定は人が行う）。**この制限と environment の secret は、GitHub Free の private リポジトリでは使えない**（2026 年 12 月の時点。出典は次の項の URL）。その構成では deploy の job に `environment:` を書かず、環境ごとのロールの `sub` をブランチの形（`repo:{ORG}/{REPO}:ref:refs/heads/{ブランチ名}`）で縛り、ARN は環境ごとに別の名前のリポジトリ secret に置く。
- **production には人の承認（Required reviewers）を付ける。GitHub Free・Pro・Team では public リポジトリでしか使えず**（2026 年 12 月の時点）、使えない構成で `environment: production` とだけ書くと、承認なしで本番へ進む（出典: https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments ）。そのときは production を push で動かさず、人が `workflow_dispatch` で起動する形にし、承認の代わりであることと、起動する前に staging の動作を人が確かめることを、人に伝える。雛形には起動の口が無いので足し、`deploy-prod` の `if` を手動の起動と `{MAIN_BRANCH}` に限る形へ替え、`needs: deploy-staging` を外す（残すと skip されて緑のまま終わる）。
- **`diff` job は `environment:` を持たない**ので、deploy のロールでは拒否される。PR（`repo:{ORG}/{REPO}:pull_request`）と開発ブランチの形だけを許す、読み取りだけのロールを別に作って差し替える。権限は、bootstrap が作る lookup ロール（`cdk-*-lookup-role-*`）への `sts:AssumeRole` に絞り、`cdk diff` に `--method=template`（受け付けない古い CLI では `--no-change-set`）を付ける（この権限と引数で `diff` が通ることの追試状況: `要確認（未追試）`）。**deploy のロールの `sub` に `pull_request` を足さない**（PR から deploy のロールへ届く）。PR へのコメントには `pull-requests: write` も足す。

## リファレンス（要るときに Read する）

| ドキュメント | 内容 | 読むとき |
|---|---|---|
| [reference/patterns/cdk-constructs.md](reference/patterns/cdk-constructs.md) | L2/L3 の選択・Props・escape hatch・汎用コンテナ経路の `AppService` | コンストラクトを書く |
| [reference/patterns/environment-config.md](reference/patterns/environment-config.md) | 環境別の設定・秘密値・削除ポリシー・資源の有無の表・lookup の扱い | 環境ごとに値や資源を分ける |
| [reference/patterns/cdk-aspects.md](reference/patterns/cdk-aspects.md) | Aspects でのタグ付け・暗号化・コストの検査 | ガバナンスを入れる |
| [reference/patterns/cdk-nextjs-construct.md](reference/patterns/cdk-nextjs-construct.md) | cdk-nextjs の版の要件・最小の実装・`overrides` | cdk-nextjs をデプロイ先にする |
| [reference/templates/stack-structure.ts.template](reference/templates/stack-structure.ts.template) | Network / Stateful / Stateless の 3 分割 | 汎用コンテナ経路のスタックを作る |
| [reference/templates/web-rds-split-stack.ts.template](reference/templates/web-rds-split-stack.ts.template) | Web（cdk-nextjs）/ Data（RDS）の 2 分割 | cdk-nextjs と RDS を組む |
| [reference/templates/github-actions-cdk.yml.template](reference/templates/github-actions-cdk.yml.template) | OIDC・`cdk diff` / `cdk deploy` の workflow | CI/CD を作る |
| `designing-aws` の `reference/patterns/operational-notifications.md` | 運用の通知の重大度と本文・AI への指示を貼るときの守り | アラームや通知を足す |
