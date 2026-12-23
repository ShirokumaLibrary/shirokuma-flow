---
name: reviewing-aws
description: AWS インフラ構成のレビューを行う。IAM ポリシー・セキュリティグループ・Well-Architected フレームワーク・コスト最適化・可用性設計をレビュー。Use when 「AWSレビュー」「インフラレビュー」「IAMレビュー」「aws review」「セキュリティグループレビュー」「Well-Architectedレビュー」と言われたとき。
allowed-tools: Read, Grep, Glob, Bash, WebSearch, WebFetch
model: opus
disable-model-invocation: true
---

# AWS インフラ構成レビュー

- **目的**: CDK などの IaC が作る AWS の構成を、IAM・ネットワーク・データ保護・可用性・コストの観点で確かめる。
- **始める条件**: `review-flow` のレビューか、人が直接頼んだ回（変更の無い既存の構成の点検を含む）で、対象が AWS のリソースの定義か、AWS SDK・接続先の設定を含む。どちらの回も検出コマンドを省かない。レビューの担い手が、この観点を自分の観点に足して使う。
- **完了**: 下の検出コマンドをすべて打ち、観点を上から順に当て、「判定と報告」の形で返した。

**読むだけで、コードも AWS のリソースも変えない**（直すのは `coding-cdk`）。

## 検出コマンド（毎回、リポジトリ全体に打つ）

差分に IAM やセキュリティグループの変更が見えなくても省かない（既にある緩い設定に、新しいリソースが乗ることがある）。

```bash
# CDK スタックファイル
find . -not -path "*/node_modules/*" -path "*/lib/*-stack.ts"
find . -not -path "*/node_modules/*" -path "*/bin/*.ts"

# IAM ポリシー
grep -r "PolicyStatement\|addToPolicy\|attachInlinePolicy" --include="*.ts" --exclude-dir=node_modules -l .

# セキュリティグループ
grep -r "SecurityGroup\|addIngressRule\|addEgressRule" --include="*.ts" --exclude-dir=node_modules -l .
```

出たファイルを読み、下の観点を上から順に当てる。

## 観点

### 1. IAM（最小権限）

| 問題 | 直し方 |
|------|---------|
| Action のワイルドカード（`"*"`・`"s3:*"`） | 要る Action を列挙する |
| Resource のワイルドカード（`"*"`） | ARN を指定する |
| 広い PassRole | 渡してよいロールの ARN に限る |
| `"Principal": "*"`・広いクロスアカウント | アカウントか IAM のエンティティを指定する |
| インラインポリシー | マネージドポリシーにする |
| 管理の操作に MFA の条件が無い | Condition に足す |

### 2. ネットワーク / セキュリティグループ

| 問題 | 直し方 |
|------|---------|
| `0.0.0.0/0` からの inbound（公開する ALB の 443 を除く。**CDN の後ろの ALB は除かず、CDN に絞らせる**） | セキュリティグループの参照か、特定の CIDR にする |
| 22 / 3389 を開けている | SSM Session Manager か VPN を使う |
| RDS / ElastiCache がパブリックサブネットにある | プライベートへ移す |
| セキュリティグループの間を CIDR で許している | セキュリティグループの参照にする |
| 機密のサブネットに NACL が無い | 追加の層として勧める |

### 3. データ保護

| 問題 | 直し方 |
|------|---------|
| EBS / RDS / S3 の暗号化が無い | 有効にする（要件があれば KMS キー） |
| S3 が公開されている | `blockPublicAccess: BlockPublicAccess.BLOCK_ALL` |
| 秘密値が Lambda などの環境変数に平文である | Secrets Manager / Parameter Store を使う |
| 本番の状態を持つリソースに、削除保護か `RETAIN` が無い | 付ける |
| CloudTrail・GuardDuty が無い | 有効にするよう勧める |

### 4. 可用性

| 問題 | 直し方 |
|------|---------|
| 本番が単一 AZ・RDS の Multi-AZ が無い | マルチ AZ にする（`multiAz: true`） |
| Auto Scaling の無い単一の EC2 | Auto Scaling Group に入れる |
| RDS のバックアップが無い・短い | 7 日以上にする |
| ALB のターゲットにヘルスチェックが無い | パスと閾値を設定する |

### 5. コストとタグ

| 問題 | 直し方 |
|------|---------|
| 過剰なインスタンスサイズ | Compute Optimizer の推奨と比べる |
| 長く動かすものがオンデマンドだけ | RI / Savings Plans を検討する |
| 要らない NAT Gateway・使われていない Elastic IP | 減らす・解放する |
| S3 にライフサイクルが無い | 古いオブジェクトを移すか消す |
| `Environment`・`Project`・`CostCenter` のタグが無い | スタックにまとめて付ける |

### 6. framework 既定との整合（Next.js アプリのとき）

**コンテナフレーバー**は cdk-nextjs の container 系 construct（`NextjsGlobalContainers` / `NextjsRegionalContainers`）、**汎用コンテナ経路**は cdk-nextjs を使わず ECS Fargate などで自前で組む構成を指す。construct の選び方は、CloudFront が使えなければ `NextjsRegional*`、使えれば `NextjsGlobal*` で、小規模・可変のトラフィックは Functions、大きく予測できる常時稼働は Containers。

| 見ること | 扱い |
|------|---------|
| cdk-nextjs を使わず、汎用コンテナ経路で組んでいる | **違反ではない**。設計に理由が無ければその記載を求め、構成の変更は求めない |
| construct が規模・トラフィック・CloudFront の可否に合っていない | 選んだ根拠を確かめる。迷えば既定の `NextjsGlobalFunctions` |
| Web（cdk-nextjs）と RDS が同じスタックにある | 分ける |
| cdk-nextjs の経路で、Network / Stateful / Stateless の 3 分割が無い | **違反ではない**（construct がネットワークとアプリ層を内側に持つ）。NEEDS_REVISION にしない |

最後の行の例外は cdk-nextjs の経路だけ。汎用コンテナ経路で全リソースを 1 つのスタックに集めているのは指摘する。

## 判定と報告

報告の形・深刻度の定義・判定行の契約は、委任ブリーフで渡される `shirokuma-flow` プラグインのレビューの様式に従い、このスキルは観点だけを足す。ブリーフの無い回（人が直接頼んだ回）は、指摘ごとに場所・深刻度（Critical / High / Medium / Low）・理由・直し方を書いて返す。

- 判定行は `**レビュー結果:** PASS` か `**レビュー結果:** NEEDS_REVISION` のどちらか 1 つ。値を並べて書かない（並べると PASS と読み取られ、差し戻しが消える）。
- **Critical か High があれば NEEDS_REVISION**（IAM のワイルドカード・公開アクセス・暗号化なし など）。
- 所見には、深刻度・ファイルと行・問題・直し方を書く。打った検出コマンドと、0 件だったこと・打てなかったことも書く。
- 置き場は委任ブリーフが決める。頼まれていなければ、判定行を最初の行に置いて返事に含める。GitHub へのコメントは頼まれた回だけ書き、**PR へのコメントでは判定行をフェンスの外に書かない**（判定の記録と読まれ、merge が人の確認へ回る。記録はメインが CLI で書く）。
