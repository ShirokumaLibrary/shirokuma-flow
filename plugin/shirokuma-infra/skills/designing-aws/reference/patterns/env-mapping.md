# 環境変数マッピングパターン

ローカル（compose / LocalStack）と本番（AWS）で、同じ変数名に違う値を渡すための決まり。

## 名前と値

| プレフィックス | 変数 | ローカル（`.env.local`） | 本番 |
|---|---|---|---|
| `DATABASE_` | `DATABASE_URL` | `postgresql://user:password@localhost:5432/myapp` | Secrets Manager から注入 |
| | `DATABASE_SSL` | `false` | `true`（[aws-resource-patterns.md](aws-resource-patterns.md) の `verify-full`） |
| `CACHE_` | `CACHE_URL` | `redis://localhost:6379` | `rediss://{ElastiCache エンドポイント}:6379`（TLS） |
| `STORAGE_` | `STORAGE_BUCKET` | `my-bucket` | 本番のバケット名 |
| `QUEUE_` | `QUEUE_URL` | LocalStack の URL | SQS の URL |
| `MAIL_` | `MAIL_HOST` / `MAIL_PORT` | `localhost` / `1025` | `email-smtp.{region}.amazonaws.com` / `587` |
| | `MAIL_USER` / `MAIL_PASSWORD` | 置かない | Secrets Manager から注入 |
| `AWS_` | `AWS_ENDPOINT_URL` | `http://localhost:4566` | **置かない** |
| | `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` | `test` | **置かない**（IAM のタスクロール） |
| | `AWS_REGION` / `AWS_DEFAULT_REGION` | `us-east-1` | `{region}` |

- **キャッシュの接続先は、エンジン名を含まない `CACHE_URL` に揃える**（`REDIS_URL`・`VALKEY_URL` は使わない。エンジンを替えてもキーが変わらない）。
- AWS SDK for JavaScript v3 は `AWS_REGION` を読み、`AWS_DEFAULT_REGION` は読まない（aws CLI 向け）。両方を同じ値で置く。
- cdk-nextjs のキャッシュ層への接続情報（`CDK_NEXTJS_*`）は construct が本番で注入するので、この表にも `.env*` にも書かない。

## `.env` ファイル

| ファイル | 中身 | Git |
|---------|------|---------|
| `.env.example` | 要る変数の一覧とサンプル値（秘密値を書かない） | **追跡する** |
| `.env.local` | ローカルの実際の値 | 追跡しない |
| `.env.production` | 本番の、秘密でない値 | 追跡しない |

ignore は `.env*` と `!.env.example` の 2 行で書く（`.env` だけを並べると、後から増えた `.env.local` などの実値が追跡に入る）。

### Next.js の変数区分

- プレフィックスの無い変数は、サーバー側だけで読める。
- **`NEXT_PUBLIC_` の変数はビルド時に埋め込まれ、ブラウザに公開される。秘密値を入れない**。実行時の環境変数では変えられないので、環境ごとに切り替えたい値を置くと、イメージの作り直しが要る（静的資産の配信元 URL の判断は [static-asset-delivery.md](static-asset-delivery.md) の 2）。

## 秘密値の渡し方

| 動く場所 | 渡し方 |
|------------|------|
| ECS | **タスク定義の `secrets`**（`ecs.Secret.fromSecretsManager(secret, 'url')`）。アプリは `process.env` で読むだけで済み、取得の権限をタスク実行ロールに閉じられる |
| Lambda | 実行時に Secrets Manager / SSM から取って、メモリに保持する。関数の環境変数に平文で置かない |

DB の認証情報・API キーのように入れ替える値は Secrets Manager、秘密でない設定値は SSM Parameter Store（Standard）か `environment` に置く。
