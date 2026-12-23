# ローカル開発インフラ設計パターン

設計で決めることと、その既定を置く。プロジェクトの `CLAUDE.md` に決まりがあれば、それを優先する。

## 命名・ポート・版

- コンテナは `{project}-{service}`、ボリュームは `{project}-{service}-data`、ネットワークは `{project}-network`（同じホストの別プロジェクトと衝突させない）。
- 既定のポート: PostgreSQL 5432・アプリ 3000・Valkey 6379・Mailpit 1025 / 8025・LocalStack 4566。
- PostgreSQL と Valkey は、本番の AWS が提供する最新の系列にローカルも揃える。版は `shirokuma-flow versions --docker postgres valkey/valkey --node-lts --aws-rds postgres --aws-elasticache valkey` で確かめ、確かめられなかった要素は人に伝える。

## サービス構成設計

| 分類 | 例 | 決めること |
|---------|-----------|---------|
| アプリ | Next.js・Node.js の API | コンテナで動かすか、ホストで動かすか |
| DB | PostgreSQL・MySQL | 永続化・初期化 SQL |
| キャッシュ | Valkey | データを残すか |
| メッセージング | RabbitMQ・Kafka | 管理 UI のポート |
| AWS エミュレーション | LocalStack | 使うサービス・版と認証トークン（2026-12 時点の統合イメージ（`latest`）は認証トークンが無いと起動せず、無償プランは非商用に限られる。旧版に固定すれば無しで動くが更新を受けられない。どちらにするかは人に確かめる） |
| 補助 | Mailpit・Adminer | 要るときだけ重ねる断片にするか |

- **base は db とアプリだけにし、ほかは断片（`compose.<用途>.yml`）で使う分だけ重ねる**。
- 起動順は `healthcheck` と `depends_on` の `condition: service_healthy` で決める。
- ホスト側のポートは `127.0.0.1` に束ね、`.env` でずらせるようにする。

## Dockerfile 設計（マルチステージビルド）

| ステージ | 中身 |
|---------|---------|
| `base` | ランタイムとパッケージマネージャー |
| `deps` | 全依存の `node_modules`（devDependencies を含む。ビルドと開発の両方が使う） |
| `dev` | `deps` + ソース + 開発サーバー（compose の `target: dev` が名指す。本番のイメージに含めない） |
| `builder` | ビルド |
| `runner` | 本番の実行に要るものだけ・non-root |

- ステージの名前は変えない（`coding-infra` の compose の雛形が `target: dev` でこの名前を指す）。
- cdk-nextjs をデプロイ先にするなら `builder` と `runner` は作らない（本番用の Dockerfile は cdk-nextjs が作る）。
- ベースイメージは `node:{version}-alpine`、ネイティブモジュールが動かなければ `-slim`。版は固定し、`latest` を使わない。

## 設計に書くこと

- サービスの一覧（イメージ・役割・公開するポート・依存先）
- ボリューム（named か bind か・目的）
- Dockerfile のステージ（作るもの・作らないもの）
- 環境変数（`.env.example` に載せるもの）
- 主要な決定と根拠

## 確かめること

- [ ] ほかが待つサービスに `healthcheck` があり、`depends_on` が `service_healthy` を待つ
- [ ] ポートが既存の割り当てと競合しない
- [ ] 残すべきデータに named volume がある
- [ ] `.env.example` があり、秘密の値を含まない
- [ ] イメージの版が固定されている
- [ ] 本番のイメージに開発の依存と秘密値が入らない
