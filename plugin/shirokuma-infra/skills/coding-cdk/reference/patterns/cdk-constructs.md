# CDK コンストラクトパターン

## レベルの選び方

上から順に、要件に合う最初のものを使う。

1. **L3（AWS Solutions Constructs・CDK Patterns・cdk-nextjs）**: 構成が合致するとき。
2. **L2**: Props で要件を満たせるとき。
3. **L2 + escape hatch**: L2 の Props に無い設定が要るとき。`bucket.node.defaultChild as s3.CfnBucket` から `addPropertyOverride('<CloudFormation のパスカルケースの名前>', …)` で足し、L2 が対応したら置き換えられるようコメントを残す。
4. **L1**: 1〜3 で書けないときだけ。理由をコメントに書く。

## Props と合成

- 動作に必須のもの（VPC など）と、環境で値が変わるもの（環境名・台数）は Required にする。安全な既定がある項目だけを Optional にし、既定はコンストラクタの中で解決する。
- **環境で変わる安全設定（削除保護・`RemovalPolicy`・公開の有無）を黙った既定にしない**（呼び出し側が渡し忘れたときに、prod が緩い側で作られる）。
- 受け取る型は `IVpc`・`ICluster`・`IBucket` などのインターフェース型にする。ほかが参照するリソースは `public readonly` で公開する。
- スタック・コンストラクト・リソース ID は PascalCase。**リソース ID（論理 ID の元）を変えると、リソースが作り直される**。状態を持つリソースでは変えない。

## 汎用コンテナ経路の `AppService`（Fargate + ALB）

汎用コンテナ経路（cdk-nextjs をデプロイ先にせず、ECS Fargate などで自前で組む構成。cdk-nextjs の Containers の construct は含まない）で使う形。cdk-nextjs との使い分けは [cdk-nextjs-construct.md](cdk-nextjs-construct.md)「手書き `AppService` と cdk-nextjs の使い分け」節。

- `ecs.FargateTaskDefinition`・`ecs.FargateService`（`desiredCount` は環境ごとに渡す。prod は 2 以上）・`elbv2.ApplicationLoadBalancer` を 1 つのコンストラクトにまとめ、`service` と `loadBalancer` を公開する。
- コンテナの秘密値は `secrets`（`ecs.Secret`）で渡し、`environment` に入れない。ログは `ecs.LogDrivers.awsLogs`。
- ALB のヘルスチェックは `/health` など、依存先に触れない軽い経路に向ける。
- リスナーは HTTPS にし、HTTP は HTTPS へ転送する。CDN の後ろに置くなら、受け口を CDN に絞る——ALB のセキュリティグループを CDN のオリジン向けマネージドプレフィックスリストからだけ開け、CDN だけが付ける秘密のヘッダをリスナールールで確かめる（プレフィックスリストだけでは、同じ CDN を使う他者からも届く）。
