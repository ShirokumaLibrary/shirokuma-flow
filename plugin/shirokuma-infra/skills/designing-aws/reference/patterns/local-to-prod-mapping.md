# ローカル↔本番マッピングテーブル

compose で使っているサービス（base と断片）を洗い出し、この表で本番のリソースを引く。**断片を足していないサービスは、本番のリソースも要らない**。

## サービスマッピング一覧

| ローカル | 本番 AWS | 備考 |
|---------------|----------------|------|
| PostgreSQL / MySQL | RDS / Aurora（同じエンジン） | 方式の選び方は [aws-resource-patterns.md](aws-resource-patterns.md) |
| Valkey / Redis | ElastiCache（Valkey エンジン） | |
| LocalStack の S3・SQS・SNS・EventBridge・Secrets Manager | 同名の AWS サービス | |
| MinIO | S3 | API は互換 |
| Mailpit | SES | 送信者の検証・バウンスへの対応が要る |
| Elasticsearch | OpenSearch Service | |
| MongoDB | DocumentDB | 互換性を必ず確かめる |
| DynamoDB Local | DynamoDB | |
| アプリ（汎用） | ECS Fargate | ポートとヘルスチェックのパスを確かめる |
| アプリ（Next.js） | cdk-nextjs | [nextjs-deploy.md](nextjs-deploy.md)。使わないと決めたら汎用と同じ行 |
| 静的資産を配る nginx など | CloudFront + S3、または CloudFront + アプリのオリジン | ここでは経路を決めない。[static-asset-delivery.md](static-asset-delivery.md) |
| リバースプロキシの nginx | ALB | **本番に nginx が残るかを明示する**（長時間接続があると、対処が変わる。[long-lived-connections.md](long-lived-connections.md) の 3） |

Next.js のビルド: cdk-nextjs を選んだら、standalone 出力を本番へ持ち出さない（ローカルの compose は `target: dev` のまま）。standalone のマルチステージ Dockerfile を本番のイメージに使うのは、汎用コンテナ経路だけ。

## エンドポイント切り替えパターン

アプリのコードは同じにし、`AWS_ENDPOINT_URL` の有無だけでローカルと本番を切り替える。値は [env-mapping.md](env-mapping.md)。クライアントは、`AWS_ENDPOINT_URL` が在るときだけ、接続先・ダミーの認証情報・S3 の path style を差し替える。**本番には `AWS_ENDPOINT_URL` もアクセスキーも置かない**。

## サービス別移行チェックリスト

**RDS**

- [ ] TLS で接続する（`rds.force_ssl` の既定が有効なのは、RDS for PostgreSQL は 15 以降、Aurora PostgreSQL は 17 以降。それより前は自分で有効にする。検証は [aws-resource-patterns.md](aws-resource-patterns.md) の `verify-full`）
- [ ] バックアップの保持期間・マルチ AZ・削除保護
- [ ] `max_connections` とアプリのプールの合計（Lambda やタスクの数だけ増える）

**ElastiCache**

- [ ] クラスターモードの有無・自動フェイルオーバー（マルチ AZ）
- [ ] 転送中の暗号化・セキュリティグループはアプリからだけ許す

**SQS**

- [ ] Standard（順序不問）か FIFO（順序保証）
- [ ] 可視性タイムアウトは処理時間より長く・DLQ（`maxReceiveCount` は 3 が目安）・保持期間

**S3**

- [ ] パブリックアクセスブロックをすべて有効・暗号化
- [ ] 本番のバケットはバージョニングを有効・ライフサイクル
- [ ] ブラウザから直接アップロードするなら CORS（要るオリジンだけ）

**SES**

- [ ] 送信ドメインの検証・サンドボックスの解除の申請（人が行う）
- [ ] バウンスと苦情の通知・送信の上限

## コスト概算（ap-northeast-1、2024年時点）

| サービス | 構成 | 月額概算 |
|---------|---------|---------|
| RDS PostgreSQL | t4g.micro（Single AZ・開発向け） | ~$15 |
| RDS PostgreSQL | t4g.small（Multi AZ・小規模の本番） | ~$60 |
| ElastiCache Valkey | cache.t4g.micro | ~$15 |
| ECS Fargate | 0.25vCPU / 0.5GB × 2 タスク | ~$15 |
| ALB | 最小のトラフィック | ~$20 |
| NAT Gateway | 1 つ | ~$45/AZ + データ処理料 |

桁を掴むための参考値。設計に書く額は AWS Pricing Calculator で、使うリージョンについて試算する。
