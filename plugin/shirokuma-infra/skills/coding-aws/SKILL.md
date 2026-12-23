---
name: coding-aws
description: AWS SDK を使ったアプリケーションコードの実装、または AWS サービス設定のセットアップガイダンスを提供する（IaC ではなく SDK コード・コンソール操作・AWS CLI ベースの作業）。Use when 「S3実装」「SES実装」「SNS実装」「SQS実装」「Cognito実装」「IAMロール設定」と言われたとき。
allowed-tools: Read, Write, Edit, Bash, Grep, Glob
disable-model-invocation: true
---

# AWS コーディング

- **目的**: AWS SDK（v3）を使うアプリケーションコードを実装し、コンソール / AWS CLI でのサービス設定を案内する。
- **始める条件**: `implement-flow` の実装の段（是正の回を含む）か、人が直接頼んだ回で、変更の対象が `@aws-sdk/*` を使うコードか LocalStack のエンドポイント設定であるか、コンソール / AWS CLI でのサービス設定の案内が要る。CDK コンストラクトは `coding-cdk`、AWS リソースの設計は `designing-aws`、compose の設定は `coding-infra` が扱う。
- **完了**: 型チェックと単体テストが通り、LocalStack を使う構成ではその動作確認も通り（使わない構成・対応していないサービスは、確かめていないことと理由を書く）、下の決まりを確かめた結果を実装サマリー（`implement-flow` の品質ゲートの段で書く）に書いた。Issue へのコメントは依頼元が名指した回だけ書き、状態遷移は `implement-flow` の段の順序で行う（この skill では打たない）。

## 実装

1. プロジェクトの `CLAUDE.md` と既存の SDK 設定（`src/lib/aws.ts` 等）、`designing-aws` の設計があればそれを読む。
2. 着手の前に、変更ファイルと確認事項（エンドポイントの切り替え・IAM 権限・タイムアウトとリトライ・型）を実装サマリーに書く。
3. クライアントは [reference/patterns/sdk-localstack-patterns.md](reference/patterns/sdk-localstack-patterns.md) の形で作る。

## 決まり

- **認証情報をコードに埋め込まない**。本番は IAM ロール、CI は OIDC、秘密値は Secrets Manager から渡す。
- **IAM は必要な Action とリソースだけを許す**。
- リージョンとエンドポイントをコードに直書きしない（`AWS_REGION`・`AWS_ENDPOINT_URL` から読む）。
- SDK は v3（`@aws-sdk/client-*`）を使う。v2（`aws-sdk`）は使わない。
- 本番の AWS を変える CLI コマンドは打たず、コマンドを示して人に渡す（取り消しにくく、対象のアカウントを取り違えうるため）。打つ人が先に `aws sts get-caller-identity` で対象のアカウントを確かめるよう書き添える。
