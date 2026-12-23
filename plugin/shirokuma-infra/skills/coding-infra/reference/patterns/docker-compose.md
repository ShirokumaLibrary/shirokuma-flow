# docker-compose パターン集

コマンド例は `{compose-dir}` で打つ（置き場・base と断片の名前は [infra-conventions.md](infra-conventions.md) の「compose の置き場とファイル名」節）。サービスの定義は雛形（[`docker-compose.dev.yml.template`](../templates/docker-compose.dev.yml.template)＝db と app・[`docker-compose-service.yml.template`](../templates/docker-compose-service.yml.template)・各断片）を使う。雛形の次の点を崩さない。

- ポートは `127.0.0.1:` に絞り（ホストの外へ公開しない）、番号は `.env` の変数にする。
- `container_name`・ボリュームの `name:`・ネットワークの `name:` に `{project}` を付ける。
- データは named volume に置く（無いとコンテナの作り直しで消える）。
- postgres は、イメージのメジャーとマウント先を対で見る（理由は雛形のコメント）。
- 新しく足すキャッシュは Redis ではなく Valkey（Redis 7.4 以降はライセンスが変わり、BSD-3-Clause ではない）。

`compose.override.yaml`（または `docker-compose.override.yml`）は、`-f` 無しの `docker compose` が base に自動で重ねる個人用の上書き。ignore する（追跡すると、個人の上書きが全員の環境へ入る）。

## プロジェクト名を固定する（トップレベル `name:`）

base の先頭に `name: {project}` を置く。

- **何を防ぐか**: `name:` が無いと、Compose はプロジェクト名を `{compose-dir}` のディレクトリ名から作る。置き場を動かした・別の作業ツリーから起動した回にプロジェクト名が変わり、既存のコンテナ・名前の付いていないボリュームを見失って新しく作る（データが空に見える）。
- **限界**: 同じホストで同じ compose を 2 つの作業ツリーから同時に立てると、同じコンテナを奪い合う。並べて立てる回は `docker compose -p <別名>` で起動し、`-p` では変わらない次も別の値にする: `container_name`・ボリュームとネットワークの `name:`（どちらも ignore した `compose.override.yaml` で上書きする。`-f` を付ける起動では自動で読まれないので、最後に `-f compose.override.yaml` も足す）・ホスト側のポート（`.env`）。`container_name` かポートが重なると起動に失敗し、ボリュームかネットワークの `name:` が重なると、警告が出るだけで同じものを共有する（データが混ざる）。
- 追試状況: 実測（Docker Compose v5.5.1 の `docker compose config` がトップレベル `name:` をプロジェクト名として出すこと・v5.6.1 で 2 組を並べて立て、名前とポートが重なった回の失敗と共有を確認）。

## 一回きりのタスク（マイグレーション）を待つ

```yaml
migrate:
  image: {migrate-image}
  restart: "no"                     # 一回きり。終わったら再起動しない
  environment:
    - DATABASE_URL=postgresql://{migrate-user}:${MIGRATE_PASSWORD}@db:5432/{db-name}   # DDL を流せる強い資格
  depends_on:
    db:
      condition: service_healthy
app:
  environment:
    - DATABASE_URL=postgresql://{app-user}:${APP_DB_PASSWORD}@db:5432/{db-name}       # 読み書きだけの弱い資格
  depends_on:
    migrate:
      condition: service_completed_successfully   # exit 0 で終わるまで app を起動しない
```

- **何を防ぐか**: ①アプリがスキーマの古い DB に接続して起動時に失敗する ②アプリの資格で DDL を流せる（アプリが乗っ取られると表を消せる）。マイグレーションを強い資格の別サービスにし、アプリは DDL を持たない別ロールで、その正常終了を待つ。ロールは DB 初期化 SQL（`db/init/`）で作る。
- マイグレーションが exit 0 以外で終わると、app は作られたまま起動しない（`docker compose ps -a` で `created`。`up -d` の出力に `service "migrate" didn't complete successfully`）。
- **一回きりのタスクと dev サーバには `restart: "no"` を明示する**: `unless-stopped` を写すと、終わったマイグレーションが Docker の再起動のたびに流れ直し、手で止めた dev サーバも勝手に戻る。
- 追試状況: 実測（Docker Compose v5.5.1。一回きりのサービスが exit 0 なら app が起動・exit 1 なら app は `created` のまま）。

## 断片合成

base に、使う分だけ断片を `-f` で重ねる（base ファイルを編集しない）。

```sh
docker compose -f compose.yaml -f compose.localstack.yml up -d
./scripts/dev-up.sh "-f compose.yaml -f compose.localstack.yml -f compose.mailpit.yml"   # ヘルスチェック待ちつき
```

- `dev-up.sh` は合成の `-f ...` を 1 引数で受け、引数なしなら `compose.yaml` 単独で起動する。base を別の名前（既存の `docker-compose.yml` など）で持つなら、`-f` で渡すか雛形の既定値を書き換える（そのままだとファイルを見つけられず落ちる）。
- **top-level `networks:` は base だけが宣言する**。断片側は service の `networks: [{project}-network]` の参照だけを書く。断片で `external: true` を宣言すると、マージで base の宣言を上書きし、事前の `docker network create` が無いと `up` が `network ... declared as external, but could not be found` で落ちる。volume は断片側で宣言してよい（`{project}` を付ける）。
- `include:` で base に取り込む方式は、断片を選ぶたびに base を編集することになる。それでよいプロジェクトだけが使う。

## traefik + dnsmasq の導入を検討する条件

次の両方を満たすときだけ検討する（`/var/run/docker.sock` のマウント・mkcert・OS の resolver 設定を全員に求めるため）。欠ける間は `localhost` 直で進める。単一アプリの HTTPS だけなら mkcert 等で足りる。

- 1 ホストで複数アプリを同時に立て、ホスト名で振り分けたい。
- OAuth コールバック・Secure Cookie など、平文の `localhost` では成立しない機能を扱う。

## 設定変更を反映させる（`up -d` は作り直さないことがある）

`docker compose up -d` の出力が `Recreated` ではなく `Started`（または `Running`）のときは、古い設定のコンテナがそのまま動いている。エラーにはならず、「この設定は効かない」という誤った結論になる。

```sh
docker compose up -d --force-recreate {service}
docker compose exec {service} env | grep -E '^(PORT|NODE_ENV)='   # 実際に入った値を見る
```

- 設定が効かないと結論する前に、`--force-recreate` で測り直す。
- イメージの中身を変えたときは `--build` が要る。

## 疎通確認が測っていないもの（dev サーバを複数立てる構成）

`curl` / `wget` による疎通確認（ヘルスチェックを含む）は `Origin` ヘッダを送らないので、リクエスト元オリジンで挙動が変わる経路を踏まない。代表例は、開発サーバのクロスオリジン開発リクエストの許可リスト（Next.js の `allowedDevOrigins` 等。設定名は使う版のドキュメントで確かめる）。HTML と `/api/health` は 200 のまま、開発用アセット（JS チャンク等）だけが拒否され、ブラウザでは hydration されない。全部緑でも「ブラウザで動く」と読まない。

自分の環境で対照を取る（結果はフレームワークの版で変わる）。

```sh
# 設定を変えたら、先に作り直す（上の節）
ASSET_URL="http://localhost:{ホスト側ポート}/{実在する開発用アセットのパス}"   # 例: /_next/static/chunks/... のうち実在する 1 本
curl -s -o /dev/null -w 'no-origin=%{http_code}\n' "$ASSET_URL"
curl -s -o /dev/null -w 'with-origin=%{http_code}\n' \
  -H "Origin: http://localhost:{ブラウザで開いているポート}" "$ASSET_URL"
```

- 両方が同じ値になるまで「確認できた」と言わない。`no-origin=200` / `with-origin=403` は、疎通確認だけが緑の状態である。
- 対照は 2 軸で取る: ①許可リスト設定の有無 ②コンテナ内で dev サーバが listen しているポート（フレームワークが見るのはコンテナ内のポートなので、ホスト側のマッピングだけを変えても一致しないことがある）。片方だけを動かすと原因を取り違える。
