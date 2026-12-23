---
name: designing-cicd
description: CI/CD パイプラインのアーキテクチャ設計を行う。ワークフロー構成設計・デプロイ戦略選択・環境分離設計・OIDC 認証設計をカバー。Use when 「CI/CD設計」「パイプライン設計」「デプロイ戦略設計」「GitHub Actions設計」「環境分離設計」「デプロイアーキテクチャ」と言われたとき。
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, WebFetch, WebSearch
model: opus
disable-model-invocation: true
---

# CI/CD パイプライン設計

- **目的**: GitHub Actions の CI/CD の構成（workflow・デプロイ戦略・環境の分離・AWS の認証・DB マイグレーション）を設計として決める。
- **始める条件**: `design-flow` の設計の起案の段か、人が直接頼んだ回で、CI/CD かデプロイの方式を足す・変える課題である。workflow のファイルは `coding-cicd`、CDK の構造は `designing-cdk`、AWS のリソースは `designing-aws` が扱う。
- **完了**: [reference/patterns/cicd-design-patterns.md](reference/patterns/cicd-design-patterns.md) の「設計に書くこと」が設計成果物にそろい、「確かめること」を通した。設計レビューと承認はこのスキルでは行わず、`design-flow` の段の順序へ戻る。

書くのは設計の成果物（設計 Issue の本文・設計ドキュメント）だけで、workflow は変えない（Bash は読み取りのコマンドだけに使う）。

## 進め方

1. プロジェクトの `CLAUDE.md`・既存の `.github/workflows/`・デプロイ先・ブランチの運用・パッケージマネージャーを読む。
2. 設計雛形の Design Brief 節（目的・制約・スコープ）に沿って、reference の観点を 1 つずつ決め、根拠を書く。
3. **prod へ人の承認なしでデプロイする設計にしない**。要件がそれを求めるときは、設計で決めずに人に確かめる（作業セッションは依頼元へ返す）。
4. 横断の決定を ADR に切り出したら、決めた内容（What）をどの文書に書くかを、規範 `docs-placement` 第 1 節の基準で決める。置き場のカテゴリは `shirokuma-flow gate vocab --field adr-landing-category` が返す値から選ぶ（この領域だけのカテゴリは無い）。
