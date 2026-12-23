# Next.js 本番 AWS デプロイパターン（cdk-nextjs 既定）

Next.js アプリの既定のデプロイスタックは cdklabs/cdk-nextjs。固定ではなく上書き可能な既定で、要件によってコンテナフレーバーや汎用コンテナ経路を選んでよい。版の要件は下の「互換契約」。prop 名と実装は `coding-cdk` が扱う。

## 2 つのコンテナ経路（語の定義）

「コンテナで動かす」だけでは設計が決まらない。cdk-nextjs の中にもコンテナの構成があり、**cdk-nextjs の中に留まるか外へ出るか**が分岐の実体である。この 2 つを次の語で呼び分ける。

| 語 | 指すもの | 下の「互換契約」 | `output: "standalone"` 前提の Dockerfile |
|---|---|---|---|
| **コンテナフレーバー** | cdk-nextjs の container 系 construct（`NextjsGlobalContainers` / `NextjsRegionalContainers`） | **効く** | 使わない（Dockerfile は construct が生成する） |
| **汎用コンテナ経路** | cdk-nextjs を使わず、汎用のコンピュート（ECS Fargate + ALB 等）で組む構成 | **効かない** | そのまま正しい（自前で持つ） |

- 設計文書でもこの 2 語をそのまま使う。「従来の」「新しい」のような言い方や英語の別名に言い換えると、どちらを指すのか分からなくなり、互換契約の適用が反転する。
- **判定軸はフレームワーク名ではなく「cdk-nextjs をデプロイ先にするか」**。Next.js アプリが汎用コンテナ経路を選んでもよい。
- **決め方**: cdk-nextjs の ISR・キャッシュ層・静的資産の配信を使うなら cdk-nextjs（下の選定マトリクス）。自前で持つ・持たないなら汎用コンテナ経路（[aws-resource-patterns.md](aws-resource-patterns.md) のコンピュート選定）。
- 既存の Dockerfile を捨てるかどうかがここで決まる。決める前に Dockerfile に手を入れない。

## 4 アーキテクチャ construct の選定マトリクス（サービス規模 × CloudFront 可否 × トラフィック）

| construct | 構成要素 | 選ぶ場面 |
|-----------|---------|---------|
| `NextjsGlobalFunctions`（**既定**） | CloudFront + Lambda + S3 静的資産 + S3/DynamoDB キャッシュ層 | 小規模・PoC・可変か低いトラフィック。VPC/NAT 不要・従量課金でアイドルが安い |
| `NextjsGlobalContainers` | CloudFront + ALB + ECS Fargate + S3 + DynamoDB | 中〜大規模・予測可能な高いトラフィック・常時稼働で最低のレイテンシ |
| `NextjsRegionalContainers` | ALB + ECS Fargate + S3 + DynamoDB | CloudFront が使えない環境（GovCloud 等）で、コンテナ運用 |
| `NextjsRegionalFunctions` | API Gateway + Lambda + S3 + DynamoDB | CloudFront が使えない環境（GovCloud 等）で、サーバーレス運用 |

1. CloudFront が使えない → `NextjsRegional*`（運用のしかたでコンテナかサーバーレス）。
2. 使える → 規模とトラフィックで Global の 2 つから選ぶ。迷ったら `NextjsGlobalFunctions`。

cdk-nextjs の 0.8 系には 5 つ目の `NextjsGlobalWebFunctions`（Lambda Web Functions を使う Global の構成）がある。使えるリージョンが限られ、WebSocket に対応しない。選ぶなら、固定した版の README で条件を確かめる。

## 後から construct を変える（移行容易性）

| 移行 | 容易性 |
|------|-------|
| `NextjsGlobalFunctions` ⇄ `NextjsGlobalContainers` | **比較的容易**。差はコンピュートだけ。CloudFront のディストリビューションが作り直されるなら DNS の切替が要るので、新しい construct を別の id で立ててから切り替える |
| `NextjsGlobal*` ⇄ `NextjsRegional*` | **実質再設計**。配信・URL・キャッシュの経路が変わる |

拡大が見えているなら、キャッシュ層（`cacheBucket`・`revalidationTable`）を最初から別スタックに置いて持ち込む（construct を替えてもキャッシュが残る）。**0.8 系では、この 2 つを複数のデプロイで共有しない**（デプロイ後の掃除が、共有先のキャッシュを消す）。新旧を並べて切り替える間も 2 つのデプロイになるので、新しい側には専用のものを作り、旧い側のものを渡さない（キャッシュは温め直しになる）。

## 既定フレーバー `NextjsGlobalFunctions` のコスト

小規模のトラフィックで月額 ~$8 が目安（従量課金）。ALB（~$20/月・常時）や NAT Gateway を持つ構成より、出発点として安い。前提のリージョンと時点は [local-to-prod-mapping.md](local-to-prod-mapping.md)「コスト概算」と同じで、実額は AWS Pricing Calculator で試算する。

## Lambda VPC アタッチ + NAT のトレードオフ

VPC の中の RDS / ElastiCache へ届かせるには、Lambda を VPC にアタッチする。**NAT Gateway を無条件に足さず、到達先ごとに要るエンドポイントを確かめる**。

- 同じ VPC の中の RDS など: NAT は要らない。
- S3・DynamoDB（cdk-nextjs のキャッシュ層を含む）: Gateway 型の VPC エンドポイントで届く（無料）。
- Secrets Manager・SQS・SNS・SES など: Interface 型のエンドポイントが要り、AZ ごとの時間課金とデータ処理料が掛かる。使う数が増えると NAT Gateway と比べる。

一般則は [aws-resource-patterns.md](aws-resource-patterns.md) の「NAT Gateway vs VPC Endpoint」。

## 互換契約（ハード要件）

cdk-nextjs の**どの construct でも**効く（コンテナフレーバーでも免除されない）。効かないのは汎用コンテナ経路だけ。

- **`output: "standalone"` を使わない**。cdk-nextjs は公開の adapter API でビルドし、standalone 出力と両立しない。
- **`adapterPath`・Next.js・Node.js・Docker の要件は、固定した cdk-nextjs の版で変わる**。設計の時点で版を決め、下の表で照らす（型定義と README を読んで照合した 2 つの版。デプロイはしていない。ほかの版は、その版の README で確かめる）。Next.js にはセキュリティ告知による下限（2026-10 時点で 16.4.1）もある。
- **版を固定する**。cdk-nextjs は experimental（v0.x）で、更新に後方非互換がありうる。上げる前にリリースノートで確かめる。

| 前提 | 0.5 系（0.5.16） | 0.8 系（0.8.10） |
|---|---|---|
| Next.js | 16.2 以上 | 16.4.5 以上 |
| `adapterPath` | 要る | 通常は要らない |
| Docker | どの construct でも要る | Containers の 2 種だけ要る |
| Node.js | v24（または LTS） | 22.2 以上 |
| キャッシュ層の持ち込み | 複数のデプロイで共有できる | 1 つのデプロイ専用にする |

## ローカル開発ループには Lambda/API Gateway エミュレーションが不要

アプリは普通の Next.js のサーバーとして動くので、ローカルでは compose の dev サーバーをそのまま使う。Lambda のイベントとの変換は cdk-nextjs のランタイムが本番でだけ受け持つ。LocalStack で Lambda / API Gateway を再現するのは、Next.js 以外の Lambda 関数を書くときだけ。

## キャッシュ層

ISR / data cache / full route cache の本体（S3）と、タグの失効のメタデータ（DynamoDB）は construct が作り、接続情報を `CDK_NEXTJS_*` 環境変数で渡す。アプリとローカルの compose でモデル化しない。

## construct を選んだ後に通すもの

- 静的資産: [static-asset-delivery.md](static-asset-delivery.md)（配置は construct が作るが、配信属性のどこまでを決めるかは未確認）
- SSE / ストリーミング: [long-lived-connections.md](long-lived-connections.md)（ALB を持たない構成の接続の寿命は未確認。値が引けなければ「引けなかった」と書く）
