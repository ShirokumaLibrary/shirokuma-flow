---
name: designing-cdk
description: CDK コンストラクト設計を行う。スタック分割方針・L2/L3 コンストラクト選択根拠・Props インターフェース設計・Aspects ガバナンス設計をカバー。Use when 「CDK設計」「コンストラクト設計」「スタック設計」「CDKアーキテクチャ」「Aspects設計」「CDK構造設計」と言われたとき。
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, WebFetch, WebSearch
model: opus
disable-model-invocation: true
---

# CDK コンストラクト設計

- **目的**: CDK v2 のコードの構造（スタック分割・コンストラクトのレベル・Props・Aspects・スタック間の受け渡し）を設計として決める。
- **始める条件**: `design-flow` の設計の起案の段か、人が直接頼んだ回で、CDK のコードの構造を足す・変える課題である。どの AWS リソースを使うかは `designing-aws`、ローカルの compose は `designing-infra`、コードは `coding-cdk` が扱う。
- **完了**: [reference/patterns/cdk-design-patterns.md](reference/patterns/cdk-design-patterns.md) の「設計に書くこと」が設計成果物にそろい、「確かめること」を通した。設計レビューと承認はこのスキルでは行わず、`design-flow` の段の順序へ戻る。

書くのは設計の成果物（設計 Issue の本文・設計ドキュメント）だけで、コードは変えない（Bash は読み取りのコマンドだけに使う）。

## 進め方

1. プロジェクトの `CLAUDE.md` と既存の CDK（`cdk.json`・`bin/`・`lib/`・`aws-cdk-lib` の版・今のスタック分割）を読む。
2. 設計雛形の Design Brief 節（目的・制約・スコープ）に沿って、reference の観点を 1 つずつ決め、根拠を書く。既存のスタックの分け方を変えるなら、状態を持つリソースが作り直されないかを必ず確かめる。
3. 横断の決定を ADR に切り出したら、決めた内容（What）をどの文書に書くかを、規範 `docs-placement` 第 1 節の基準で決める。置き場のカテゴリは `shirokuma-flow gate vocab --field adr-landing-category` が返す値から選ぶ（この領域だけのカテゴリは無い）。
