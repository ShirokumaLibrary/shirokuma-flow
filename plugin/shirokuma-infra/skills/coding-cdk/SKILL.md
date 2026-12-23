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

**`cdk deploy`・`cdk destroy`・`cdk bootstrap` は打たない**（実 AWS を変え、取り消しにくい）。要る回は、コマンド・対象のスタックと環境・`cdk diff` の要点を示して人に渡す。`--require-approval never` は CI の workflow の中だけで使う。

## GitHub Actions の雛形を使うとき

[reference/templates/github-actions-cdk.yml.template](reference/templates/github-actions-cdk.yml.template) はヘッダの Placeholders 節を正本として、`{...}` を全件置き換える。

- **`{MAIN_BRANCH}` は決め打ちせず実測する**（`gh repo view --json defaultBranchRef -q .defaultBranchRef.name`）。`{DEV_BRANCH}` は必ず別名にする——同名だと 1 回の push で dev / staging / prod が同時に発火し、本番まで巻き込む。
- dev 用のブランチが無いなら、別名に置き換えず、ヘッダの手順（1〜6）で dev 経路を消す。
- 置き換えの後、`grep -rnE "\{[A-Z_]+\}" .github/workflows/` が 0 件になることを確かめる。**「緑だから置換済み」とは言えない**——ブランチ名の置き換え漏れは、workflow が動かないか job が skip されるだけで赤くならない。merge の後に、該当 job の run が実際に作られたことも確かめる（実装の段では見られないので、確かめる項目として実装サマリーと PR 本文に書く）。
- **OIDC のロール**は環境ごとに分け、信頼ポリシーの `sub` をその環境だけに限る。`environment:` を持つ job（雛形の deploy）の `sub` は `repo:{ORG}/{REPO}:environment:{環境名}` になり、雛形のヘッダの例のブランチの形では AssumeRole が拒否される。新しく作った・名前を変えた・移管したリポジトリでは、所有者とリポジトリの ID が入る形になることがあるので、実際のトークンの `sub` で確かめる。
- **`environment:` の形はブランチを縛らない**。ブランチの制限も承認も無いと、ブランチを push できる人なら誰でも `environment: production` と書いた workflow で本番のデプロイロールへ届く。GitHub Environments の側で、production にデプロイできるブランチを `{MAIN_BRANCH}` に置いたブランチだけに限る（設定は人が行う）。**この制限と environment の secret は、GitHub Free の private リポジトリでは使えない**。その構成では deploy の job に `environment:` を書かず、環境ごとのロールの `sub` をブランチの形（`repo:{ORG}/{REPO}:ref:refs/heads/{ブランチ名}`）で縛り、ARN は環境ごとに別の名前のリポジトリ secret に置く。
- **production には人の承認（Required reviewers）を付ける。GitHub Free・Pro・Team では public リポジトリでしか使えず**、使えない構成で `environment: production` とだけ書くと、承認なしで本番へ進む（出典: https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments ）。そのときは production を push で動かさず、人が `workflow_dispatch` で起動する形にし、承認の代わりであることと、起動する前に staging の動作を人が確かめることを、人に伝える。雛形には起動の口が無いので足し、`deploy-prod` の `if` を手動の起動と `{MAIN_BRANCH}` に限る形へ替え、`needs: deploy-staging` を外す（残すと skip されて緑のまま終わる）。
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
