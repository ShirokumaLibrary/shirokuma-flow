---
name: coding-cicd
description: CI/CD パイプラインの構築・修正を支援する。GitHub Actions テンプレート（CI=lint→test→build、CD=環境別デプロイ）を提供。Use when 「CI/CD」「GitHub Actions」「パイプライン」「デプロイワークフロー」「ci-test」「cd-deploy」と言われたとき。
allowed-tools: Read, Write, Edit, Bash, Grep, Glob
disable-model-invocation: true
---

# CI/CD コーディング

- **目的**: CI（lint・テスト・ビルド）と CD（環境別デプロイ）の GitHub Actions workflow を実装・修正する。
- **始める条件**: `implement-flow` の実装の段（是正の回を含む）か、人が直接頼んだ回で、変更の対象が `.github/workflows/` かデプロイの手順である。AWS リソースの設計は `designing-aws`、CDK のコンストラクトは `coding-cdk`、ローカルの compose は `coding-infra` が扱う。
- **完了**: 下の「検証」を通し、結果と採った前提を実装サマリー（`implement-flow` の品質ゲートの段で書く）に書いた。merge の後に該当 job の run が実際に作られたことを確かめる項目を、実装サマリーと PR 本文に書いた。Issue へのコメントは依頼元が名指した回だけ書く。commit と PR 作成はこのスキルでは行わず、`implement-flow` の段の順序へ戻る。

## 方針を決める

`CLAUDE.md`・Issue 本文・設計に CI/CD の方針があれば従う。無ければ、次を課題の本文と既存のファイルから導き、採った前提を実装サマリーに書く。導けず、作るものが変わる項目だけを問う（作業セッションは依頼元へ返す）。

- ツール（GitHub Actions / ほか / 不要）・CI の範囲・CD の範囲（自動 / 手動 / 不要）・デプロイ先・環境の構成
- **「不要」と決まったら、その旨を記録して終える**（勧めて入れない）。

あわせて、既存の workflow（重複と競合）・`package.json` の script 名・パッケージマネージャーとロックファイル・`.nvmrc` / `.node-version` を読む。

## 実装の決まり

- **AWS の認証は OIDC だけを使う**。IAM アクセスキーをコードにも Secrets にも置かない（長く使える資格が漏れると、気づくまで使われ続ける）。
- **`permissions` は job に要る分だけ**を明示する。
- **production の job には必ず人の承認を付ける**（GitHub Environments の Required reviewers。使えるプランと使えないときの扱いは [reference/patterns/deploy-strategies.md](reference/patterns/deploy-strategies.md)「GitHub Environments 承認フロー設計」）。`environment:` の名前は GitHub の側と完全に一致させる。
- **mainline のブランチ名は決め打ちせず実測する**（`gh repo view --json defaultBranchRef -q .defaultBranchRef.name`）。`{MAIN_BRANCH}` と `{DEV_BRANCH}` は必ず別名にする——同名だと 1 回の push で dev / staging / prod が同時に発火し、本番まで巻き込む。dev 用のブランチが無いなら、別名に置き換えず、雛形のヘッダの手順で dev 経路を消す。
- **利用者が使うサービスは、止めない手段を既定にする**（利用者のいない開発環境は対象外）。止める手順（人が打つ手順書を含む）を書く前に、止めない手段が在るかを確かめる。設計か確定した ADR が停止を定めた段はそれに従い、変えるなら手順だけを変えず、先に設計か ADR を改める（手順と決定が食い違うと、次に読む人がどちらに従うか分からない）。
- CD の中の CDK のデプロイは、独自に書かず `coding-cdk` スキルに任せる（同スキルが workflow の雛形を持つ）。
- **CI のデプロイと、AI が手元から打つデプロイは別に扱う**。CI では、人が先に用意した workflow・ロール・ブランチの保護が宛先と権限を縛る（mainline への merge を AI に任せた構成では、merge の後に人は挟まらない）。手元にはその縛りが無いので、AI が本番以外の環境へ `cdk deploy` を打てるのは、導入先が宛先を宣言し、`coding-cdk` の「宣言した環境へのデプロイ」の判定が `ai` を返した回だけである。含まれるクラウドの権限の変更も、同じ節の条件で扱う。
- DB のスキーマ変更を伴うデプロイは、戦略を決めた後に [reference/patterns/db-migration-delivery.md](reference/patterns/db-migration-delivery.md) の 4 軸を決めてから組む（決めずに入れると、失敗が後続の job へ伝わらない形になりやすい）。

雛形はヘッダの「カスタマイズ箇所」を正本として `{...}` を全件置き換える。置き換え漏れの多くは赤くならない（[reference/patterns/github-actions-patterns.md](reference/patterns/github-actions-patterns.md)「雛形のプレースホルダを置き換える」）。

## 検証

- [ ] `grep -rnE "\{[A-Z_]+\}" .github/workflows/` が 0 件
- [ ] `{MAIN_BRANCH}` に入れた値が実測値と一致し、`{DEV_BRANCH}` に入れた値と別名
- [ ] `actionlint` が通る（入っていなければ、確かめていないと書く）
- [ ] `on:` のブランチとパス・`needs:` の依存・`environment:` の名前・secret の名前が意図どおり
- [ ] GitHub の側に、Environments の保護とロール ARN の secret が在る（無ければ、人に頼む設定として実装サマリーと PR 本文に書く）
- [ ] すべての `uses:` がコミット SHA で固定されている
- [ ] DB マイグレーションを含むなら、`db-migration-delivery.md`「実装後の確認」の全項目

## リファレンス（要るときに Read する）

| ドキュメント | 内容 | 読むとき |
|---|---|---|
| [reference/patterns/github-actions-patterns.md](reference/patterns/github-actions-patterns.md) | プレースホルダの置き換え・OIDC と信頼ポリシー・secrets・action の固定 | workflow を書く |
| [reference/patterns/deploy-strategies.md](reference/patterns/deploy-strategies.md) | 戦略の実現・承認フロー・ロールバック・デプロイの後の確かめ・イメージのタグ・手元からの deploy | CD を書く |
| [reference/patterns/db-migration-delivery.md](reference/patterns/db-migration-delivery.md) | マイグレーションの媒体・打つ位置・失敗時の扱い・流す版・ネットワーク | DB のスキーマ変更を伴う（戦略を決めた直後） |
| [reference/templates/ci-test-build.yml.template](reference/templates/ci-test-build.yml.template) | lint → test → build の CI | CI を作る |
| [reference/templates/cd-deploy.yml.template](reference/templates/cd-deploy.yml.template) | dev → staging → prod の CD | CD を作る |
