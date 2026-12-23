---
name: reviewing-cdk
description: AWS CDK コードのレビューを行う。コンストラクト設計・Aspects パターン・スタック分割・テスト・型安全性をレビュー。Use when 「CDKレビュー」「コンストラクトレビュー」「cdk review」「IaCレビュー」「スタックレビュー」と言われたとき。
allowed-tools: Read, Grep, Glob, Bash, WebSearch, WebFetch
model: opus
disable-model-invocation: true
---

# AWS CDK コードレビュー

- **目的**: CDK v2（TypeScript）のコードを、型・環境設定・スタック分割・テスト・コンストラクト設計の観点で確かめる。
- **始める条件**: `review-flow` のレビューか、人が直接頼んだ回（変更の無い既存の構成の点検を含む）で、対象が CDK のコードを含む。レビューの担い手が、この観点を自分の観点に足して使う。IAM・ネットワーク・データ保護は `reviewing-aws` の観点 1〜3 で見る。**そのスキルを渡されていない回も省かず、観点 2 の「AWS のリソースの安全」を必ず見る**。
- **完了**: 下の検出コマンドをすべて打ち、観点を上から順に当て、「判定と報告」の形で返した。

**読むだけで、コードを変えず、`cdk deploy` も打たない**（直すのは `coding-cdk`）。

## 検出コマンド（毎回、リポジトリ全体に打つ）

```bash
# CDK の構造
find . -not -path "*/node_modules/*" -path "*/lib/*.ts" | grep -v "test"
find . -not -path "*/node_modules/*" -path "*/bin/*.ts"
find . -not -path "*/node_modules/*" -path "*/cdk/*" \( -name "*.test.ts" -o -name "*.spec.ts" \)

# Aspects の使用
grep -r "Aspects\|IAspect" --include="*.ts" --exclude-dir=node_modules -l .

# テスト
grep -r "Template.fromStack\|assertions" --include="*.ts" --exclude-dir=node_modules -l .

# JSDoc タグの lint（拡張 @shirokuma-library/typescript が入っていなければ飛ばし、飛ばしたと報告に書く）
shirokuma-flow typescript lint -p .
```

`cdk synth` の出力があれば、CloudFormation のテンプレートも見る。

## 観点

### 1. 型安全性

| 問題 | 直し方 |
|------|---------|
| Props や変数の `any` | CDK の型を使う |
| トークン（synth の時点で決まらない値）を文字列として比べる・加工する | `cdk.Token.isUnresolved()` で確かめる |
| `process.env.X` をそのまま使う | 無ければ例外で止める |
| `node.scope` を型アサーションで取り出す | 要る値を Props で受け取る |

### 2. 環境設定とセキュリティ

| 問題 | 直し方 |
|------|---------|
| `cdk.json` の context やコードに秘密値がある | Secrets Manager / SSM を使う |
| ARN・アカウント ID の直書き | SSM / context / `cdk.Aws.ACCOUNT_ID` にする |
| dev と prod の分岐が各所に散っている | 環境ごとの表か Props にまとめる |
| prod の状態を持つリソースに、`RETAIN` か削除保護が無い | 付ける |
| 暗号化の検査が手作業 | Aspects でまとめて検査する |
| タグをリソースごとに付けていて、漏れがある | `Tags.of(stack)` でまとめて付ける |

AWS のリソースの安全（`reviewing-aws` を渡されていない回も見る）: IAM の Action / Resource / Principal の `*`、`0.0.0.0/0` からの inbound、パブリックサブネットの DB、公開された S3、暗号化なし、平文の秘密値。

### 3. スタック分割

| 問題 | 直し方 |
|------|---------|
| 1 つのスタックに全リソース | Network / Stateful / Stateless に分ける |
| スタック間の循環する依存 | 一方向にする |
| `Fn.importValue`・export に頼る | Props か SSM / Secrets Manager の名前解決にする |
| 細かすぎる分割 | デプロイの単位にまとめる |
| 状態を持つリソースの ID・置き場所を変えている | 作り直しでデータが消えないかを `cdk diff` で確かめさせる |

### 4. テスト

| 問題 | 直し方 |
|------|---------|
| スナップショットだけ | 要点を確かめるアサーションを足す |
| 主要なコンストラクトにテストが無い | 足す |
| 生の CloudFormation を比べている | `Template.fromStack()` を使う |
| 不正な Props・境界値を試していない | 足す |

### 5. コンストラクト設計

| 問題 | 直し方 |
|------|---------|
| L1（`Cfn*`）の多用 | 合う L3、無ければ L2 を使い、要るときだけ L1 |
| 全 Props が必須 | 安全な既定があるものを任意にする（削除保護や公開の有無は、黙った既定にしない） |
| Stack に全リソースを直に書く | 機能ごとのコンストラクトに分ける |
| 意味の無い ID（`Resource1`） | 役割を表す名前にする（既にデプロイ済みの状態を持つリソースの ID は変えない） |
| `this` ではなく親のスコープを渡す | 最小のスコープを渡す |

### 6. framework 既定との整合（Next.js アプリのとき）

**コンテナフレーバー**は cdk-nextjs の container 系 construct（`NextjsGlobalContainers` / `NextjsRegionalContainers`）、**汎用コンテナ経路**は cdk-nextjs を使わず ECS Fargate などで自前で組む構成を指す。construct の選び方は、CloudFront が使えなければ `NextjsRegional*`、使えれば `NextjsGlobal*` で、小規模・可変のトラフィックは Functions、大きく予測できる常時稼働は Containers。

| 見ること | 扱い |
|------|---------|
| cdk-nextjs を使わず、汎用コンテナ経路で組んでいる | **違反ではない**。設計に理由が無ければその記載を求め、構成の変更は求めない |
| construct（`NextjsGlobal*` / `NextjsRegional*`）が規模・トラフィック・CloudFront の可否に合っていない | 選んだ根拠を確かめる。迷えば既定の `NextjsGlobalFunctions` |
| Web（cdk-nextjs）と RDS が同じスタックにある | 分ける |
| cdk-nextjs の経路で、3 分割が無い・1 つの construct に集まっている | **違反ではない**（construct がネットワークとアプリ層を内側に持つ）。観点 3・5 を機械的に当てない |

最後の行の例外は cdk-nextjs の経路だけ。汎用コンテナ経路で 1 つのスタックや construct に集めているのは指摘する。

## 判定と報告

報告の形・深刻度の定義・判定行の契約は、委任ブリーフで渡される `shirokuma-flow` プラグインのレビューの様式に従い、このスキルは観点だけを足す。ブリーフの無い回（人が直接頼んだ回）は、指摘ごとに場所・深刻度（Critical / High / Medium / Low）・理由・直し方を書いて返す。

- 判定行は `**レビュー結果:** PASS` か `**レビュー結果:** NEEDS_REVISION` のどちらか 1 つ。値を並べて書かない（並べると PASS と読み取られ、差し戻しが消える）。
- **Critical か High があれば NEEDS_REVISION**（秘密値の直書き・prod のデータが消える変更 など）。
- 所見には、深刻度・ファイルと行・問題・直し方を書く。打った検出コマンドと、0 件だったこと・打てなかったことも書く。
- 置き場は委任ブリーフが決める。頼まれていなければ、判定行を最初の行に置いて返事に含める。GitHub へのコメントは頼まれた回だけ書き、**PR へのコメントでは判定行をフェンスの外に書かない**（判定の記録と読まれ、merge が人の確認へ回る。記録はメインが CLI で書く）。
