---
name: reviewing-cicd
description: GitHub Actions ワークフローのレビューを行う。デプロイ戦略・シークレット管理・権限設計・ジョブ構成をレビュー。Use when 「CICDレビュー」「GitHub Actionsレビュー」「ワークフローレビュー」「cicd review」「デプロイパイプラインレビュー」と言われたとき。
allowed-tools: Read, Grep, Glob, Bash, WebSearch, WebFetch
model: opus
disable-model-invocation: true
---

# CI/CD パイプライン コードレビュー

- **目的**: GitHub Actions の workflow を、秘密値・権限・デプロイの安全・効率の観点で確かめる。
- **始める条件**: `review-flow` のレビューか、人が直接頼んだ回（変更の無い既存の構成の点検を含む）で、対象が `.github/workflows/` かデプロイの手順を含む。レビューの担い手が、この観点を自分の観点に足して使う。
- **完了**: 下の検出コマンドをすべて打ち、観点を上から順に当て、「判定と報告」の形で返した。

**読むだけで、workflow を変えず、デプロイも走らせない**（直すのは `coding-cicd`）。

## 検出コマンド（毎回、すべての workflow に打つ）

```bash
# workflow の一覧
find .github/workflows -name "*.yml" -o -name "*.yaml"

# 秘密値の使用箇所
grep -r "secrets\." .github/workflows/

# AWS の認証
grep -r "aws-actions/configure-aws-credentials" .github/workflows/
```

## 観点

### 1. 秘密値

| 問題 | 直し方 |
|------|---------|
| ログに出す（`echo ${{ secrets.KEY }}`） | 出さない |
| 全 job の `env` に秘密値を置く | 要る job か step だけに置く |
| API キーやパスワードの直書き | Secrets にし、直書きした値は人に失効させてもらう |
| `pull_request_target` を使う（特に PR のコードを動かす）・PR の題名や本文やブランチ名を `run:` に直に差し込む | `pull_request` にする（`pull_request_target` は、フォークの PR から起動した回にも秘密値が渡る）。差し込む値は `env` で受ける |
| `uses:` がタグ参照 | コミット SHA で固定する |

### 2. 権限

| 問題 | 直し方 |
|------|---------|
| `permissions: write-all`・`permissions` の指定が無い | job ごとに要る分だけを明示する（`contents: read` など） |
| 長期の AWS 認証情報を Secrets に置く | OIDC（`aws-actions/configure-aws-credentials`）にする |
| 信頼ポリシーの `sub` がワイルドカード・本番のロールへ開発の経路から届く | 環境ごとにロールを分け、`sub` を限る |

### 3. デプロイの安全

mainline は `main` の決め打ちで探さず、`gh repo view --json defaultBranchRef -q .defaultBranchRef.name` で実際の名前を確かめてから見る。

| 問題 | 直し方 |
|------|---------|
| mainline への push で、承認なしに prod へデプロイする | `environment` と承認を付ける |
| `on.*.branches` や `if:` のブランチ名が、実際の mainline・開発ブランチと合わない | 合わせる（合わないと job が skip されるだけで、赤くならない） |
| テストとビルドが通る前にデプロイする | `needs` で待つ |
| ロールバックの手順が無い | 手順を書く |
| 停止を伴うデプロイ・全トラフィックを一度に切り替える | 要件に応じて Blue/Green・段階的な切替を検討する |
| `--no-rollback` を使う | 使わない |
| `cdk deploy --all` で毎回全スタックを出す | 変えるスタックを指定する |
| CI の `cdk deploy` が対話の承認を待つ | `--require-approval never` にする（承認は `environment` で取る） |
| `cdk bootstrap` を毎回打つ | 初回だけにする |
| デプロイ後のドリフトを見ていない | CloudFormation のドリフト検出を足す（`cdk diff` はデプロイ済みのテンプレートと手元の差で、手で変えられた設定は見えない） |

### 4. CI の中身と効率

| 問題 | 直し方 |
|------|---------|
| lint・型チェック・テストが無い、または飛ばしている | 必須の job にする |
| 依存の脆弱性の検査が無い | `npm audit` / `pnpm audit` などを足す |
| 依存のキャッシュが無い | `actions/setup-node` の `cache` と `cache-dependency-path` を使う |
| 並列にできる job が直列 | `needs` を見直す |
| 環境ごとのテストを手で繰り返す | `strategy.matrix` を使う |
| `timeout-minutes` が無い（既定は 360 分） | 適切な値にする |
| 失敗したときのログやアーティファクトが残らない | `if: failure()` で上げる |

## 判定と報告

報告の形・深刻度の定義・判定行の契約は、委任ブリーフで渡される `shirokuma-flow` プラグインのレビューの様式に従い、このスキルは観点だけを足す。ブリーフの無い回（人が直接頼んだ回）は、指摘ごとに場所・深刻度（Critical / High / Medium / Low）・理由・直し方を書いて返す。

- 判定行は `**レビュー結果:** PASS` か `**レビュー結果:** NEEDS_REVISION` のどちらか 1 つ。値を並べて書かない（並べると PASS と読み取られ、差し戻しが消える）。
- **Critical か High があれば NEEDS_REVISION**（秘密値の漏洩・`permissions: write-all`・承認なしの prod デプロイ など）。
- 所見には、深刻度・ファイルと行・問題・直し方を書く。打った検出コマンドと、0 件だったこと・打てなかったことも書く。
- 置き場は委任ブリーフが決める。頼まれていなければ、判定行を最初の行に置いて返事に含める。GitHub へのコメントは頼まれた回だけ書き、**PR へのコメントでは判定行をフェンスの外に書かない**（判定の記録と読まれ、merge が人の確認へ回る。記録はメインが CLI で書く）。
