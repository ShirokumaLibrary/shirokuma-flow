# アカウント分離戦略パターン

本番と検証をどのアカウント境界で分けるか。**マルチアカウントでの分離を既定の方向とし**、小さく始め、移行のトリガーに当たったら次へ進む。先回りでフル分離にしない。

**management アカウントにはワークロードを置かない**（請求・SCP・Organizations の管理だけ。侵害されたときに全アカウントへ及ぶため）。

| フェーズ | アカウント構成 | 環境の分け方 | このフェーズへ進むトリガー |
|---------|--------------|------------|------------|
| **Phase 0**（出発点・迷ったらここ） | ワークロード用 1 つ（できれば management を分ける） | CDK context（`--context env=prod`）とスタック名のプレフィックス（`MyApp-prod-*`） | — |
| **Phase 1**（本番隔離） | management + prod + （dev / staging 合同） | prod を別アカウントへ | 本番の稼働開始（実ユーザーのデータが発生）・本番を開発の誤操作や侵害から離したい・コンプライアンス要件 |
| **Phase 2**（フル分離） | management + Workloads OU（dev / staging / prod）+ Security OU（log-archive / audit）の 4〜6 | アカウント境界で環境を分ける | 複数チーム・staging にも隔離が要る・コストをアカウントで分けたい |

- log-archive は全アカウントの CloudTrail / Config のログの集約先（変更できない保存先）、audit は GuardDuty / Security Hub の委任管理。
- SCP は OU 単位で当て、環境ごとの制限（リージョン・危険な API）を入れる。
- アカウント・OU・SCP を作る・変える操作は人が行う。設計には構成と理由を書く。

## CDK 対応

| 項目 | 対応 |
|------|------|
| account / region | `bin/app.ts` に環境ごとの `{ account, region }` の表を持ち、スタックの `env` へ明示する。Phase 0 でも同じ形にしておけば（値は全環境で同じ）、後は値を替えるだけで移れる |
| cross-account の deploy | GitHub Actions の OIDC ロールをアカウントごとに作る（workflow が読む secret も `CDK_DEPLOY_ROLE_ARN` と `CDK_DEPLOY_ROLE_ARN_PROD` に分ける） |
| bootstrap | アカウント × リージョンごとに `cdk bootstrap` が要る |
| **共用アカウントの bootstrap** | 他のアプリと同じアカウントを使うときは、`cdk bootstrap --qualifier {qualifier} --toolkit-stack-name {toolkit-stack}` で専用の bootstrap を作り、アプリ側も同じ qualifier で合成する（`cdk.json` の context `@aws-cdk/core:bootstrapQualifier`、または `DefaultStackSynthesizer` の `qualifier`） |

- **専用の bootstrap が何を防ぐか**: 既定の bootstrap を共有すると、他のアプリによる作り直し・版の更新・権限の変更が自分の deploy に効き、デプロイ用のロールとアセットのバケットも共有になる。
- 追試状況: `要確認（未追試）`。本物のアカウントでの bootstrap は試していない。aws-cdk 2.1146.0 の CLI が `--qualifier`・`--toolkit-stack-name` を持ち、aws-cdk-lib 2.274.0 の合成器が context `@aws-cdk/core:bootstrapQualifier` を読むことはパッケージの中身で照合した。

アカウントの分離とスタックの分離（[aws-resource-patterns.md](aws-resource-patterns.md)「スタック分割パターン」）は別の層なので、**どのフェーズでも、本番の DB は別スタックに置き、`deletionProtection` と `RemovalPolicy.RETAIN` を付ける**。
