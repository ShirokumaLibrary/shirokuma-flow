---
name: reviewing-infra
description: ローカル開発インフラのコードレビューを行う。Dockerfile のベストプラクティス・Compose ファイルの設計・LocalStack 設定・セキュリティをレビュー。Use when 「Dockerfileレビュー」「docker-composeレビュー」「ローカル環境レビュー」「infra review」「コンテナレビュー」「LocalStackレビュー」と言われたとき。
allowed-tools: Read, Grep, Glob, Bash, WebSearch, WebFetch
model: opus
disable-model-invocation: true
---

# ローカル開発インフラ コードレビュー

- **目的**: Dockerfile・compose（base と断片）・LocalStack の設定を、秘密値・イメージ・起動の確かさ・本番との一貫性の観点で確かめる。
- **始める条件**: `review-flow` のレビューか、人が直接頼んだ回（変更の無い既存の構成の点検を含む）で、対象が Dockerfile・compose・`.env*`・LocalStack の設定を含む。レビューの担い手が、この観点を自分の観点に足して使う。
- **完了**: 下の検出コマンドをすべて打ち、観点を上から順に当て、「判定と報告」の形で返した。

**読むだけで、ファイルを変えず、イメージのビルドも起動もしない**（直すのは `coding-infra`）。

## 検出コマンド（毎回、リポジトリ全体に打つ）

差分に `.env` が見えなくても省かない（既に追跡されている秘密値は、差分には出ない）。

```bash
# Dockerfile の確認
find . -not -path "*/node_modules/*" -name "Dockerfile*"

# Compose ファイルの確認（既定名・overlay・ハイフン区切りの名前）
find . -not -path "*/node_modules/*" \( -name "compose.yaml" -o -name "compose.yml" -o -name "compose.*.yaml" -o -name "compose.*.yml" -o -name "docker-compose*.yaml" -o -name "docker-compose*.yml" \)

# .dockerignore の確認
find . -not -path "*/node_modules/*" -name ".dockerignore"

# .env ファイルの確認
find . -not -path "*/node_modules/*" -name ".env*" -not -name "*.example"
```

**見つかった `.env*` の値を、報告にもコメントにも写さない**（ファイル名と、追跡されているかだけを書く）。

## 観点

### 1. セキュリティ

| 問題 | 直し方 |
|------|---------|
| `.env` が ignore されていない・追跡されている | ignore し、`.env.example` を置く。追跡された値は人に失効させてもらう |
| `ARG SECRET_KEY` などでビルドに秘密値を渡す | BuildKit の secret を使う |
| compose に環境変数の実値を直書き・推測できる既定のパスワード | `.env` から渡す |
| root で実行する（`USER` が無い） | non-root のユーザーにする（本番のイメージなら High、開発用のステージだけなら Low） |
| `privileged: true` | 要る capability だけを付ける |
| ポートを `0.0.0.0` に出す（`5432:5432` も同じ） | `127.0.0.1:5432:5432` にする |

### 2. Dockerfile

| 問題 | 直し方 |
|------|---------|
| ベースイメージが `latest` | 版を固定する（例: `node:24-alpine`） |
| 1 つのステージに全依存 | 開発・ビルド・本番に分ける |
| `COPY . .` が依存のインストールより前 | ロックファイル → インストール → ソースの順にする |
| `.dockerignore` が無い・足りない | `node_modules`・`.git`・ビルドの生成物・`.env*` を除く |
| `apt-get` のキャッシュが残る | 同じ `RUN` で `rm -rf /var/lib/apt/lists/*` |
| `EXPOSE` が無い | 使うポートを書く |

### 3. compose

| 問題 | 直し方 |
|------|---------|
| ほかが待つサービスに `healthcheck` が無い・`depends_on` に condition が無い | 足して `condition: service_healthy` にする |
| データを持つサービスが匿名ボリューム（`node_modules` の退避は除く） | 名前付きボリュームにする |
| ネットワークの宣言が無い | `{project}-network` を 1 つ宣言する |
| `version:` がある | 消す（Compose Spec では要らない） |
| `restart: always` | 開発では `unless-stopped` |

### 4. LocalStack

| 問題 | 直し方 |
|------|---------|
| コードに `http://localhost:4566` を直書き | `AWS_ENDPOINT_URL` で切り替える（本番では設定しない） |
| `SERVICES` が無い | 使うものだけ列挙する |
| データが毎回消える | 残したいなら `PERSISTENCE=1` か名前付きボリューム（使う版とプランで効くかを確かめる） |
| イメージが `latest`・要らない有償版 | 版を固定する。2026-12 時点の統合イメージ（`latest`）は、認証トークンが無いと起動しない |
| LocalStack と本番の設定が混ざる | `AWS_PROFILE` か環境ごとの `.env` で分ける（`AWS_ENDPOINT_URL` の有無・`AWS_REGION`・`AWS_DEFAULT_REGION`） |

### 5. 本番との一貫性

DB やキャッシュの種類とメジャー版が、`designing-aws` の設計（本番）とずれていれば指摘する。

## 判定と報告

報告の形・深刻度の定義・判定行の契約は、委任ブリーフで渡される `shirokuma-flow` プラグインのレビューの様式に従い、このスキルは観点だけを足す。ブリーフの無い回（人が直接頼んだ回）は、指摘ごとに場所・深刻度（Critical / High / Medium / Low）・理由・直し方を書いて返す。

- 判定行は `**レビュー結果:** PASS` か `**レビュー結果:** NEEDS_REVISION` のどちらか 1 つ。値を並べて書かない（並べると PASS と読み取られ、差し戻しが消える）。
- **Critical か High があれば NEEDS_REVISION**（秘密値の漏洩・本番イメージの root 実行 など）。
- 所見には、深刻度・ファイルと行・問題・直し方を書く。打った検出コマンドと、0 件だったこと・打てなかったことも書く。
- 置き場は委任ブリーフが決める。頼まれていなければ、判定行を最初の行に置いて返事に含める。GitHub へのコメントは頼まれた回だけ書き、**PR へのコメントでは判定行をフェンスの外に書かない**（判定の記録と読まれ、merge が人の確認へ回る。記録はメインが CLI で書く）。
