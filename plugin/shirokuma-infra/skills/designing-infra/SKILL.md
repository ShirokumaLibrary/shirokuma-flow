---
name: designing-infra
description: ローカル開発インフラの設計を行う。docker-compose サービス構成設計・マルチステージ Dockerfile 設計・サービス分割方針・ポート割り当て計画をカバー。Use when 「インフラ設計」「docker-compose設計」「ローカル環境設計」「コンテナ設計」「Dockerfile設計」「開発環境設計」と言われたとき。
allowed-tools: Read, Write, Edit, Bash, Glob, Grep, WebFetch, WebSearch
model: opus
disable-model-invocation: true
---

# ローカル開発インフラ設計

- **目的**: ローカル開発環境の compose と Dockerfile の構成（サービス・依存・ボリューム・ポート・環境変数・ステージ）を設計として決める。
- **始める条件**: `design-flow` の設計の起案の段か、人が直接頼んだ回で、ローカルの compose か Dockerfile の構成を足す・変える課題である。ファイルは `coding-infra`、AWS の本番は `designing-aws`、CI/CD は `designing-cicd` が扱う。
- **完了**: [reference/patterns/infra-design-patterns.md](reference/patterns/infra-design-patterns.md) の「設計に書くこと」が設計成果物にそろい、「確かめること」を通した。設計レビューと承認はこのスキルでは行わず、`design-flow` の段の順序へ戻る。

書くのは設計の成果物（設計 Issue の本文・設計ドキュメント）だけで、compose も Dockerfile も変えない（Bash は読み取りのコマンドだけに使う）。

## 進め方

1. プロジェクトの `CLAUDE.md` と、既存の compose・Dockerfile・ポートの割り当てを読む。置き場は決め打ちしない（既存の compose があればその置き場と名前を使う。無ければ、リポジトリ直下か、インフラ一式をまとめるディレクトリに `compose.yaml` を置く）。

   ```bash
   find . -maxdepth 3 \( -name 'compose*.y*ml' -o -name 'docker-compose*.y*ml' \) -not -path '*/node_modules/*'
   find . -not -path '*/node_modules/*' -name 'Dockerfile*'
   ```

2. 設計雛形の Design Brief 節（目的・制約・スコープ）に沿って、reference の観点を 1 つずつ決め、根拠を書く。
3. 横断の決定を ADR に切り出したら、決めた内容（What）をどの文書に書くかを、規範 `docs-placement` 第 1 節の基準で決める。置き場のカテゴリは `shirokuma-flow gate vocab --field adr-landing-category` が返す値から選ぶ（この領域だけのカテゴリは無い）。
