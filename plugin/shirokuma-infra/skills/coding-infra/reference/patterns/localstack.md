# LocalStack パターン集

AWS 依存（S3 / SQS / SNS / Secrets Manager 等）をローカルで使うために、base の compose へ重ねる断片の決まり。サービス定義は雛形 [`compose.localstack.yml.template`](../templates/compose.localstack.yml.template)、重ね方と `networks:` の扱いは [docker-compose.md](docker-compose.md) の「断片合成」節。

## 版と認証トークン（先に決める）

- 2026-03-23 から LocalStack は単一の統合イメージになり、`latest` は認証トークン（`LOCALSTACK_AUTH_TOKEN`）が無いと起動しない。無償プランは**非商用に限られる**（出典: https://blog.localstack.cloud/the-road-ahead-for-localstack/ ・ https://blog.localstack.cloud/localstack-single-image-next-steps/ 。2026-12 に照合）。
- それより前のタグに固定すれば認証なしで動くが、更新とセキュリティパッチを受けられない。雛形は 4 系に固定している。`:4` のようなメジャーだけのタグがどう扱われ続けるかは出典に無いので、使う前に起動を確かめる。
- どちらを使うか（トークンと契約を用意するか、旧版に固定するか）は、導入先の人に確かめて決める。トークンは `.env` に置き、コミットしない。

## Next.js 本体（コンピュート層）は再現しない

LocalStack が受け持つのは周辺の AWS サービスだけで、Next.js アプリは通常の Web サーバーのコンテナとして compose で起動する。cdk-nextjs の Lambda 構成でも同じで、Lambda / API Gateway のエミュレーションは要らない（アプリは普通の Next.js のサーバーとして動き、Lambda のイベントとの変換は本番のランタイムだけが受け持つ）。下の表の Lambda は、Next.js 以外の Lambda 関数を書くときにだけ使う。

## 初期化スクリプト

雛形 [`localstack-init.sh.template`](../templates/localstack-init.sh.template) を `./scripts/localstack/init/01-setup-resources.sh` に展開し、`chmod +x` する（実行権限が無いと走らない）。断片がこのディレクトリを `/etc/localstack/init/ready.d/` にマウントし、起動後に `NN-*.sh` をアルファベット順で実行する。

`SERVICES` の既定は `s3,sqs,sns,secretsmanager,ses`。初期化スクリプトの `ses verify-email-identity` に `ses` が要る（メールの捕捉そのものは mailpit 断片が行う）。使わないなら両方から削る。

## サービスの対応表

| サービス | 利用可否 | 備考 |
|---------|---------|------|
| S3・SQS・SNS・DynamoDB | 可 | フルサポート |
| Lambda | 可 | Docker ソケットが必要。ARM64 ホストでは関数作成時に `--architectures arm64` を明示する（省略すると x86_64 前提のイメージが使われ、`exec format error` から `Timeout while starting up lambda environment` になる） |
| EventBridge・Secrets Manager・SSM Parameter Store・SES | 可 | 基本サポート |
| API Gateway・Cognito | 一部 | 制限あり |
| RDS・ElastiCache | 不可 | 有償プランのみ（ローカルは PostgreSQL / Valkey のコンテナを使う） |
| ELBv2 / ALB | **不明** | 追試状況: 要確認（未追試）。「Community では提供されず有償プラン扱い（`Included in Plans: Base, Ultimate`・`Persistence: Not Supported`）」との報告がある（第三者報告の中継）。出典: https://docs.localstack.cloud/references/coverage/coverage_elbv2/ 。ALB を前提にする構成を組む前に、使う版の出典ページで可否を確定する |

- 「利用可否」は `可` / `一部` / `不可` / `不明` の 4 値。追試状況の `要確認（未追試）` は「中継元のある主張で、作成側が確かめていない」、`実測（<版と条件>）` は「作成側が括弧の版と条件で測った」を表す。どちらも、使う版で確かめる。
- **この表は調べ始める入口で、根拠にしない**。ELBv2 の行を除き、統合イメージより前の Community 版についての値で、今の版では変わっていることがある。可否が判断を左右するときは https://docs.localstack.cloud/references/coverage/ で使う版を確かめる。表に無いことを「使えない」と読まない。

## アプリ側のエンドポイント設定

切り替えは `AWS_ENDPOINT_URL` の有無だけで行う（`NODE_ENV` などの別の条件や URL の直書きを使わない）。

```typescript
import { S3Client } from '@aws-sdk/client-s3';

// AWS_ENDPOINT_URL が在る環境だけローカル（LocalStack）として扱う。本番には置かない
const isLocal = !!process.env.AWS_ENDPOINT_URL;

export const s3Client = new S3Client({
  region: process.env.AWS_REGION,
  ...(isLocal && {
    endpoint: process.env.AWS_ENDPOINT_URL,
    credentials: { accessKeyId: 'test', secretAccessKey: 'test' },
    forcePathStyle: true, // LocalStack の S3 に必須
  }),
});
```

SQS・SNS など path style の要らないクライアントは、SDK v3 が `AWS_ENDPOINT_URL` と認証情報を環境変数から読むので、`endpoint` を書かなくてよい。タイムアウトと再試行の設定は `coding-aws` が扱う。

`.env`（ローカルだけ）に置く値:

```dotenv
AWS_ENDPOINT_URL=http://localhost:4566   # アプリをコンテナで動かすなら http://localstack:4566
AWS_ACCESS_KEY_ID=test                   # LocalStack は任意の値を受け付ける。aws CLI にも要る
AWS_SECRET_ACCESS_KEY=test
AWS_REGION=us-east-1                     # SDK v3 が読む
AWS_DEFAULT_REGION=us-east-1             # aws CLI が読む
```

- **本番には `AWS_ENDPOINT_URL` もキーも置かない**。リージョンは `{region}` を明示し、認証は IAM ロール / ECS タスクロールで渡す。
- コマンドは `awslocal`（`pip install awscli-local`。エンドポイントとダミーの認証情報を付ける `aws` のラッパー）か `aws --endpoint-url http://localhost:4566` で打つ。

## うまくいかないとき

| 症状 | 見るところ |
|------|------|
| 初期化スクリプトが走らない | マウント先が `/etc/localstack/init/ready.d/` か・実行権限があるか |
| S3 の URL のエラー | SDK に `forcePathStyle: true` があるか |
| Lambda の呼び出しがタイムアウトする | ARM64 ホストでの `--architectures arm64` の指定漏れ・ランタイムイメージの初回の取得 |
| 再起動後にデータが消える | `localstack-data` ボリュームのマウント |
