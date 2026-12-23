---
name: coding-infra
description: ローカル開発インフラ（docker-compose・スクリプト）の実装・修正を行う。サービス追加・コンテナ設定変更・起動スクリプト整備を担当。Use when 「コンテナ追加」「サービス追加」「docker-compose修正」「起動スクリプト作成」「インフラ設定」と言われたとき。
allowed-tools: Read, Write, Edit, Bash, Grep, Glob
disable-model-invocation: true
---

# インフラ コーディング

- **目的**: ローカル開発環境（docker-compose・Dockerfile・起動スクリプト・env の雛形）を実装・修正し、動くことを確かめる。本番インフラ（AWS・Terraform・CI/CD）は対象外。
- **始める条件**: `implement-flow` の実装の段（是正の回を含む）か、人が直接頼んだ回で、変更の対象が Compose ファイル・Dockerfile・ローカルの起動スクリプトである。
- **完了**: 下の「動作確認」が通り（docker を動かせない回は、確かめていないことを書く）、変更ファイル・確認の結果・測っていない経路を実装サマリー（`implement-flow` の品質ゲートの段で書く）に書いた。Issue へのコメントは依頼元が名指した回だけ書く。commit と PR 作成はこのスキルでは行わず、`implement-flow` の段の順序へ戻る。

## 実装

1. プロジェクトの `CLAUDE.md` と既存の compose（base と断片）を読み、構造と命名を踏襲する。置き場（`{compose-dir}`）・ファイル名・命名・ポート・版の決め方は [reference/patterns/infra-conventions.md](reference/patterns/infra-conventions.md) が定める。
2. 着手の前に、変更ファイルと確認事項（ポートの競合・`depends_on` の整合・ヘルスチェック）を実装サマリーに書く。
3. 雛形を使って書く。イメージは版を明示し（`latest` を使わない）、本番に準じるサービスにはヘルスチェックを付ける。

## 動作確認

`{compose-dir}` で打つ。

```bash
docker compose config                                      # 構文の確認
docker compose up -d {service-name}
docker compose ps                                          # ヘルスチェック
docker compose logs --tail 100 {service-name}
docker compose up -d --force-recreate {service-name}       # 設定を変えた後は、作り直してから測る
```

- **`--force-recreate` は、設定を変えたサービスだけを名指しする**。対象を書かないと db も作り直される。named volume の無いサービスでは、コンテナの中のデータが消え、コマンドの成否にも `docker compose ps` にも出ない。先に named volume があることを確かめる。
- **上のコマンドはブラウザで動くことを確かめていない**（`Origin` ヘッダを送らない）。dev サーバをブラウザから使う構成では、[reference/patterns/docker-compose.md](reference/patterns/docker-compose.md) の「疎通確認が測っていないもの」節の対照を取り、取った / 取っていないを実装サマリーに書く。

## リファレンス（要るときに Read する）

| ドキュメント | 内容 | 読むとき |
|---|---|---|
| [reference/patterns/infra-conventions.md](reference/patterns/infra-conventions.md) | compose の置き場・命名・ポート・版の確かめ方・`.env*` の ignore・ヘルスチェック | 作業の前（毎回） |
| [reference/patterns/docker-compose.md](reference/patterns/docker-compose.md) | プロジェクト名の固定・一回きりのタスクの待ち方・断片の合成・設定変更の反映・疎通確認の限界 | サービスの追加・修正と、動作確認の結果を読むとき |
| [reference/patterns/dockerfile.md](reference/patterns/dockerfile.md) | マルチステージビルド・dev ステージ・デプロイ先での分岐・`.dockerignore` | Dockerfile を書く・直す |
| [reference/patterns/localstack.md](reference/patterns/localstack.md) | LocalStack の版と認証・初期化スクリプト・サービスの対応表・エンドポイント | AWS のサービスをローカルで使う |
| [reference/patterns/service-migration.md](reference/patterns/service-migration.md) | イメージ変更・リネーム・ボリューム移行・ロールバック | サービスを移行する |
| [reference/templates/docker-compose.dev.yml.template](reference/templates/docker-compose.dev.yml.template) | db＋app の最小 compose | compose が無い初期化 |
| [reference/templates/db-init.sql.template](reference/templates/db-init.sql.template) | DB 初期化 SQL | 同上 |
| [reference/templates/dev-up.sh.template](reference/templates/dev-up.sh.template) | 起動＋ヘルスチェック待ち | 同上 |
| [reference/templates/docker-compose-service.yml.template](reference/templates/docker-compose-service.yml.template) | サービス 1 個の雛形 | 既存 compose へサービスを足す |
| [reference/templates/compose.localstack.yml.template](reference/templates/compose.localstack.yml.template) | LocalStack 断片（S3 / SQS / SNS / Secrets） | base に `-f` で重ねる |
| [reference/templates/compose.mailpit.yml.template](reference/templates/compose.mailpit.yml.template) | Mailpit 断片（SES 相当） | 同上 |
| [reference/templates/compose.valkey.yml.template](reference/templates/compose.valkey.yml.template) | Valkey 断片（ElastiCache 相当） | 同上 |
| [reference/templates/localstack-init.sh.template](reference/templates/localstack-init.sh.template) | LocalStack の初期リソース | localstack 断片を使う |
