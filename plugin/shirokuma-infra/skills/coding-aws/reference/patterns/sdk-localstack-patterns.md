# AWS SDK / LocalStack 実装パターン

## クライアント設定（LocalStack と本番の切り替え・タイムアウト）

```typescript
import { S3Client } from '@aws-sdk/client-s3';
import { NodeHttpHandler } from '@smithy/node-http-handler';

// AWS_ENDPOINT_URL が在る環境だけローカル（LocalStack）として扱う。本番には置かない
const isLocal = !!process.env.AWS_ENDPOINT_URL;

export const s3Client = new S3Client({
  region: process.env.AWS_REGION, // 既定のリージョンを持たない（環境変数にも共有設定の profile にも region が無いときは SDK がエラーにする）
  requestHandler: new NodeHttpHandler({
    connectionTimeout: 3_000,      // 接続を張るまで
    requestTimeout: 10_000,        // 要求と応答の全体。SQS の WaitTimeSeconds や大きな転送より長くする
    throwOnRequestTimeout: true,   // これが無いと requestTimeout は警告を出すだけで、要求は待ち続ける
  }),
  ...(isLocal && {
    endpoint: process.env.AWS_ENDPOINT_URL,
    credentials: { accessKeyId: 'test', secretAccessKey: 'test' },
    forcePathStyle: true,          // LocalStack の S3 に必須
  }),
});
```

- **切り替えは `AWS_ENDPOINT_URL` の有無だけで行う**（`NODE_ENV` などの別の条件や URL の直書きを使わない）。本番の環境に置くと本番がローカル扱いになるので、置くのはローカルの `.env` だけにする。
- SDK v3 は `AWS_DEFAULT_REGION` を読まない。`.env` には `AWS_REGION` を置く（AWS CLI も使うなら `AWS_DEFAULT_REGION` も並べて置く）。
- SDK v3 は `AWS_ENDPOINT_URL` を自動で読むので、path style も認証情報の差し替えも要らないクライアントでは `endpoint` を書かなくてよい。

### タイムアウトが例外として返るかを確かめる

- **何を防ぐか**: 既定はどちらのタイムアウトも 0（無効）で、相手が接続を受けたまま応答しないと要求が終わらない。要求を待つ処理（リクエストの処理・キューの消費）が詰まり、上流のタイムアウトが先に切れて原因が見えなくなる。
- **確かめ方**: 受け付けるだけで応答しないサーバ（`net.createServer(() => {})` を手元で立てる）へ要求を送り、`TimeoutError` で reject されることをテストで確かめる。`requestTimeout` だけを付けた形は、警告を 1 行出して待ち続ける。
- `@smithy/node-http-handler` は SDK が間接に入れる依存なので、厳密に解決するパッケージマネージャ（pnpm の既定など）では `package.json` に直接の依存として足す（足さないと import が解決できない）。
- 追試状況: 実測（`@smithy/node-http-handler` 4.12.1。応答しないサーバへの要求は、`throwOnRequestTimeout` 無しでは 5 秒たっても終わらず、付けると 1 秒で `TimeoutError`）。版で既定が変わりうるので、使う版で上のテストを回す。

## エラー処理

`S3ServiceException` などサービスごとの例外型と `error.name`（`NoSuchKey` 等）で分け、再試行してよいかは `error.$retryable` で見る。判別できない例外は握りつぶさず投げ直す。SQS は、処理が終わってから `DeleteMessage` する（先に消すと、処理の失敗でメッセージを失う）。

## AWS CLI でのサービス設定（人に渡すコマンド）

- S3 バケットを作るときは、暗号化（`put-bucket-encryption`）とパブリックアクセスブロックの 4 項目（`BlockPublicAcls`・`IgnorePublicAcls`・`BlockPublicPolicy`・`RestrictPublicBuckets`）をすべて `true` にする `put-public-access-block` を必ず対で書く。
- `create-bucket` の `LocationConstraint` は、`us-east-1` のときだけ書かない（書くとエラーになる）。
- GitHub Actions からの認証は、アクセスキーではなく OIDC プロバイダー（`https://token.actions.githubusercontent.com`・client id `sts.amazonaws.com`）とロールで渡す。ロールは環境ごとに分け、信頼ポリシーの `sub` を `repo:{ORG}/{REPO}:environment:{環境名}`（`environment:` を持つ job）か `repo:{ORG}/{REPO}:ref:refs/heads/{ブランチ名}` の 1 つに限る。`repo:{ORG}/{REPO}:*` のような広い形は使わない（どのブランチや PR からでもロールへ届く）。`environment:` の形はブランチを縛らないので、GitHub Environments の側で production にデプロイできるブランチを mainline に限る（無いと、ブランチを push できる人なら誰でも本番のロールへ届く）。この制限を使えない構成（GitHub Free の private リポジトリ）では、deploy の job に `environment:` を書かず、環境ごとのロールの `sub` をブランチの形で縛る。

## LocalStack での確認

`aws --endpoint-url=http://localhost:4566 s3 ls` のように、エンドポイントを明示して打つ（付け忘れると本物の AWS へ届く）。
