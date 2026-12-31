# cdk-nextjs コンストラクト実装パターン

cdklabs/cdk-nextjs で Next.js アプリを AWS へデプロイするときの、版ごとの前提・最小の実装・差し替え方。cdk-nextjs は既定のデプロイ先で、要件によって別の構成を選んでよい。どの construct を選ぶか・コストは設計で決める（`designing-aws` が扱う）。設計に無ければ `NextjsGlobalFunctions` を既定とし、CloudFront が使えない環境だけ `NextjsRegional*` にする。

## 版ごとの前提（先に確かめる）

cdk-nextjs は experimental（v0.x）で、マイナーの更新でも後方非互換がある。`shirokuma-flow versions --npm cdk-nextjs next` で版を引き、`cdk-nextjs@<版>` の形で固定する。**prop 名は、固定した版の型定義（`node_modules/cdk-nextjs/lib`）と README で必ず照合する**。下の表は、型定義と README を読んで照合した 2 つの版の違い（2026-12。デプロイはしていない）。

| 前提 | 0.5 系（0.5.16） | 0.8 系（0.8.10） |
|---|---|---|
| Next.js | 16.2 以上（画像最適化キャッシュの公開 API が要る） | 16.4.5 以上（それより古いと `next build` が失敗する） |
| `next.config` の `adapterPath` | 要る（下の例） | 通常は要らない（cdk-nextjs がビルドのときに adapter を渡す）。自分でビルドする（`skipBuild`）・アプリ側の依存に cdk-nextjs が無い回だけ設定する |
| Docker | どの construct でも要る（コンテナイメージの Lambda） | Containers の 2 種だけ要る（Functions は zip の Lambda） |
| Node.js | v24（または LTS） | 22.2 以上 |
| `healthCheckPath` | どの construct でも必須 | Containers の 2 種だけにある |
| Lambda の設定の差し替え | `overrides.nextjsFunctions.dockerImageFunctionProps` | `overrides.nextjsFunctions.functionProps` |
| 持ち込みの `cacheBucket` / `revalidationTable` | `buildId` で分かれ、複数のデプロイで共有できる | **1 つのデプロイ専用にする**（デプロイ後の掃除が、共有先のほかのデプロイのキャッシュを消す）。テーブルは `ttl` 属性の TTL を有効にする |

- どの版でも `output: "standalone"` は使わない（cdk-nextjs の adapter と両立しない）。standalone 前提の Dockerfile は汎用コンテナ経路だけに置く。
- Next.js の版にはセキュリティ告知による下限もある（2026-10 時点で 16.4.1）。`shirokuma-flow versions` の `vulnerabilities` で確かめ、上の要件と高いほうに合わせる。

### next.config の互換設定例（`adapterPath` が要る版・回）

```typescript
import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  adapterPath: import.meta.resolve("cdk-nextjs/adapter"),
  // `output: "standalone"` は書かない
};

export default nextConfig;
```

## 最小実装: `NextjsGlobalFunctions`

CloudFront + Lambda + S3（静的資産）+ S3 / DynamoDB（キャッシュ）を 1 つの construct で作る既定の構成。

```typescript
import { join } from "node:path";
import * as cdk from "aws-cdk-lib";
import { Construct } from "constructs";
import { NextjsGlobalFunctions } from "cdk-nextjs";

export class WebStack extends cdk.Stack {
  constructor(scope: Construct, id: string, props: cdk.StackProps) {
    super(scope, id, props);

    const site = new NextjsGlobalFunctions(this, "Site", {
      // Next.js アプリ（package.json と next.config）の場所
      // CommonJS の CDK プロジェクトでは import.meta.dirname の代わりに __dirname
      buildDirectory: join(import.meta.dirname, "..", "..", "web"),
      healthCheckPath: "/api/health", // 0.5 系だけ。0.8 系の Functions には無い
    });

    // 人とスクリプトが読む出力。CFN export にしない
    new cdk.CfnOutput(this, "SiteUrl", { value: site.url });
  }
}
```

- キャッシュ層（本体の S3 と、タグの失効を持つ DynamoDB）は construct が作り、接続情報を `CDK_NEXTJS_*` 環境変数で渡す。アプリ・ローカル環境の側でモデル化しない。
- Lambda は既定で VPC の外に置かれ、NAT は要らない。VPC 内の RDS へ届かせるときは `vpc` を渡す（NAT は無条件に足さない。同じ VPC の RDS には要らず、S3・DynamoDB は Gateway 型、Secrets Manager などは Interface 型の VPC エンドポイントで届く）。

## 既存リソースの持ち込みと差し替え

持ち込みは `overrides` ではなく、construct の直下の props で渡す（上の表の両方の版で同じ）。

| 持ち込むもの | prop | 使える construct |
|---|---|---|
| キャッシュの S3 / 失効の DynamoDB | `cacheBucket` / `revalidationTable`（キーは `pk`・`sk`、どちらも文字列） | すべて |
| 静的資産の S3 | `staticAssetsBucket` | すべて |
| CloudFront | `distribution` | Global の構成 |
| ALB / ECS クラスタ | `alb` / `ecsCluster` | Containers の 2 種 |

- stateful なスタックに置いた資源は、インターフェース型（`IBucket`・`ITableV2` など）を Props で受け取って渡す。アプリが使う RDS / ElastiCache は、cdk-nextjs の construct と別のスタックに置く。
- 持ち込んだ ALB にポート 80 のリスナーが既に在ると、construct が作るリスナーと重なってデプロイが失敗する。README の `removeAutoCreatedListener()` を使う。
- `overrides` は内側の CDK construct へ props を渡す口で、例えば Lambda のメモリとアプリの環境変数は次の形になる（`environment` という直下の prop は無い。渡した値は `CDK_NEXTJS_*` に足される）。秘密の ARN を渡したら、Lambda の実行ロールへその秘密だけの読み取り（`dbSecret.grantRead(...)`）も付ける。

```typescript
overrides: {
  nextjsFunctions: {
    // 0.8 系では functionProps
    dockerImageFunctionProps: {
      memorySize: 1024,
      environment: { DATABASE_SECRET_ARN: dbSecret.secretArn }, // 秘密値そのものは入れない
    },
  },
},
```

組織のタグ・暗号化・コストの検査は、construct が作る資源にも [cdk-aspects.md](cdk-aspects.md) の Aspects を Stack に当てて効かせる。

## 手書き `AppService` と cdk-nextjs の使い分け

判定軸はフレームワーク名ではなく「cdk-nextjs をデプロイ先にするか」。非 Next.js なら cdk-nextjs は選べないが、逆（汎用コンテナ経路なら非 Next.js）は成り立たない。

| 状況 | 使うもの |
|---|---|
| Next.js で、CloudFront を使える | `NextjsGlobalFunctions`（既定） |
| Next.js で、高いトラフィックが予測できる | `NextjsGlobalContainers` |
| Next.js で、CloudFront を使えない（GovCloud など） | `NextjsRegional*` |
| 非 Next.js のコンテナアプリ、または cdk-nextjs を採らないと決めた Next.js アプリ | 手書きの `AppService`（[cdk-constructs.md](cdk-constructs.md)。汎用コンテナ経路） |

## 検証

型チェックと `cdk synth` で確かめる（Docker が要る版・構成では先に起動しておく）。実 AWS への `cdk deploy` による確かめは、`coding-cdk` の SKILL.md「宣言した環境へのデプロイ」の判定が `ai` を返した回だけ行い、ほかの回は人に渡す。
