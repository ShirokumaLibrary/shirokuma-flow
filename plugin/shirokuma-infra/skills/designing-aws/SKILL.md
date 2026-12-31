---
name: designing-aws
description: ローカル開発環境（docker-compose）から本番 AWS リソースへのマッピングを設計する。リソース選定・構成設計・CDK コンストラクト設計判断（L2 vs L3）をカバー。Use when 「AWS設計」「リソース設計」「インフラ設計」「本番構成設計」「CDK設計」「クラウド設計」と言われたとき。
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, WebFetch, WebSearch
model: opus
disable-model-invocation: true
---

# AWS リソース設計

- **目的**: ローカル開発環境のサービスを本番の AWS リソースへ対応させ、リソースの選定・構成・CDK の方針を設計として書く。
- **始める条件**: `design-flow` の設計の起案の段か、人が直接頼んだ回で、AWS のリソースか、それを使う SDK・接続先の設定を足す・変える課題である。設計雛形の Design Brief 節（目的・制約・スコープ）に沿って、このスキルの観点を当てる。
- **完了**: 下の「設計に書くこと」が設計成果物にそろい、「確かめること」を通した。設計レビューと承認はこのスキルでは行わず、`design-flow` の段の順序へ戻る。

書くのは設計の成果物（設計 Issue の本文・設計ドキュメント）だけ。CDK のコードは `coding-cdk` が書き、**AWS のリソースは作らない・変えない**（Bash は読み取りのコマンドだけに使う）。Terraform / Pulumi の設計は扱わない。

## 進め方

1. プロジェクトの `CLAUDE.md`・compose（base と断片）・既存の CDK を読み、サービス・ランタイム・対象のアカウントとリージョンを把握する。
2. **デプロイ先の分岐を最初に決める——cdk-nextjs をデプロイ先にするか**。
   - **する**（Next.js アプリの既定。上書きしてよい）→ [reference/patterns/nextjs-deploy.md](reference/patterns/nextjs-deploy.md) の選定マトリクスから construct を選び（版ごとの要件も同ファイルの「互換契約」）、3 はその周辺のリソース（RDS など）について行う。
   - **しない**（非 Next.js のアプリと、cdk-nextjs を使わないと決めた Next.js アプリ）→ 汎用コンテナ経路。[reference/patterns/aws-resource-patterns.md](reference/patterns/aws-resource-patterns.md) のコンピュート選定から始める。
   - 「コンテナで動かすか」ではこの分岐は決まらない（cdk-nextjs の中にもコンテナの構成がある）。語の定義は `nextjs-deploy.md`「2 つのコンテナ経路」節。どちらかで互換契約の適用と、既存の Dockerfile を捨てるかが反転する。
3. compose のサービスを列挙し、[reference/patterns/local-to-prod-mapping.md](reference/patterns/local-to-prod-mapping.md) で対応するリソースを決める。要件（可用性・スケール）を満たす最小の構成から選び、選んだ理由を書く。
4. **CDN から静的資産を配るなら `static-asset-delivery.md`、SSE / ストリーミング / WebSocket を持つなら `long-lived-connections.md` を、構成に依らず必ず通す**（どちらの誤りも、デプロイが緑のまま壊れる）。
5. 使うリージョンでの提供状況を、AWS のリージョン別サービス一覧で確かめる。

## 設計に書くこと

「AWS リソース設計」の見出しの下に書く（実装の段が、この見出しで探す）。

- サービスの対応（ローカルのサービス → AWS リソース・設定の方針）
- リソースごとの主要な設定・スケーリング・コストの概算（詳細は AWS Pricing Calculator に任せる）
- CDK のコンストラクトのレベル（L2 / L3）と、選んだ理由
- ネットワーク（VPC・サブネット・セキュリティグループ）
- セキュリティ（IAM ロール・秘密値の管理・公開範囲）
- 主要な決定と根拠

横断の決定を ADR に切り出したら、決めた内容（What）をどの文書に書くかを、規範 `docs-placement` 第 1 節の基準で決める。置き場のカテゴリは `shirokuma-flow gate vocab --field adr-landing-category` が返す値から選ぶ（この領域だけのカテゴリは無い）。

## 確かめること

- [ ] ローカルの全サービスに対応するリソースがある
- [ ] DB と内部サービスがプライベートサブネットにあり、公開する口が要るものだけに限られている
- [ ] IAM ロールが最小権限（アクションとリソースの両方を絞る）
- [ ] 秘密値を Secrets Manager / Parameter Store で管理し、環境変数に平文で渡さない
- [ ] 本番の状態を持つリソースに、削除保護・バックアップ・マルチ AZ の要否が書かれている
- [ ] スタックを分けている（Network / Stateful / Stateless。cdk-nextjs の構成は Web / Data）
- [ ] スケーリングが要件に合い、コストの概算が現実的
- [ ] 静的資産を配るなら、配信経路（A: オリジン / B: S3）の根拠と、Content-Type・圧縮・キャッシュを確かめた結果（確かめていなければ、そう書く）
- [ ] 長時間接続を持つなら、実効アイドルタイムアウト値・heartbeat 間隔・前段の有無と種別・切断時の挙動の 4 点（引けない値は「引けなかった」と書く。空欄にしない）

## リファレンス（要るときに Read する）

| ドキュメント | 内容 | 読むとき |
|---|---|---|
| [reference/patterns/nextjs-deploy.md](reference/patterns/nextjs-deploy.md) | cdk-nextjs の construct の選定・互換契約・移行 | Next.js アプリをデプロイする |
| [reference/patterns/aws-resource-patterns.md](reference/patterns/aws-resource-patterns.md) | コンピュート・DB・メッセージング（メール・通知など外への送信を含む）・ストレージ・ネットワーク・セキュリティの選定 | リソースを選ぶ・外への送信を設計する |
| [reference/patterns/local-to-prod-mapping.md](reference/patterns/local-to-prod-mapping.md) | ローカルと本番の対応表・移行のチェックリスト・コスト概算 | 対応を決める |
| [reference/patterns/static-asset-delivery.md](reference/patterns/static-asset-delivery.md) | 静的資産の配信経路と配信属性・追試状況の書き方 | CDN から静的資産を配る |
| [reference/patterns/long-lived-connections.md](reference/patterns/long-lived-connections.md) | 接続の寿命・heartbeat・前段のバッファリング（ALB 経路） | 長時間接続を持つ・LB の後ろに置く |
| [reference/patterns/env-mapping.md](reference/patterns/env-mapping.md) | 環境変数の名前と、本番での渡し方 | 環境変数・秘密値を設計する |
| [reference/patterns/account-isolation.md](reference/patterns/account-isolation.md) | アカウント分離の段階 | 本番と検証の境界を決める |
| [reference/patterns/operational-notifications.md](reference/patterns/operational-notifications.md) | 運用の通知の重大度と本文・AI への指示を貼るときの守り | 運用の通知・アラートを設計する |
