# サービス移行パターン

既存サービスのイメージ・名前・ボリュームを変えるときの決まり。

## イメージ・サービス名の変更（例: Redis → Valkey）

Redis 7.4 以降はライセンスが RSALv2 / SSPLv1（8.0 から AGPLv3 も選べる。7.2 以前は BSD-3-Clause のまま）に変わったので、Valkey（BSD-3-Clause・Redis 互換 API）への移行を推奨する。Valkey が互換なのは Redis 7.2 まで。その範囲の機能だけを使うアプリなら、コードで直すのは、接続先のキーを替える回の、それを読む箇所だけ（手順 3）。Redis 7.4 以降のデータファイルは Valkey と互換が無いので、ボリュームを引き継がない。

1. `docker compose stop {old-service}` で止める。
2. `compose.yaml` のサービス名・イメージ・`container_name`・ボリュームを変える（キャッシュの新しい形は雛形 [`compose.valkey.yml.template`](../templates/compose.valkey.yml.template)）。
3. 名前を参照している所も直す: `.env` / `.env.example` のキー・他サービスの `depends_on`・アプリの接続文字列（ホスト名＝サービス名）・`scripts/*.sh`・README と `CLAUDE.md` のサービス一覧。エンジン名を含むキー（`REDIS_URL` など）は、エンジン名を含まない `CACHE_URL` へ寄せる（キャッシュの接続先のキーは `CACHE_` で始める）。
4. `docker compose up -d {new-service}` で起動し、ヘルスチェックとアプリからの接続を確かめる。
5. `docker compose rm -f {old-service}` で旧コンテナを消す（`compose.yaml` から旧サービスの定義を消した後は名前で引けないので、コンテナ名で `docker rm` する）。**旧ボリュームは残し、消すかは人に確かめる**。

コンテナ名だけを変える回は、旧コンテナを止めて消してから `container_name` を書き換えて起動する。

## ボリューム移行

使っているコンテナを止めてから、データを新しいボリュームへ写す。

```bash
docker run --rm -v {old-volume}:/source:ro -v {new-volume}:/dest alpine sh -c "cp -av /source/. /dest/"
docker run --rm -v {new-volume}:/data alpine ls /data   # 写ったことを確かめてから compose.yaml のボリューム名を変える
```

PostgreSQL のメジャーを上げる回はこの写し方では移せない。旧イメージで起動して `pg_dump` で吸い出し、新しい構成へ restore する（雛形 `docker-compose.dev.yml.template` のコメント）。

## ロールバック

新サービスを止め、`compose.yaml` を旧設定に戻して旧サービスを起動する。戻す前に `git diff compose.yaml` を見て、移行以外の変更が混ざっていれば `git checkout` せず、移行の分だけを手で戻す（未コミットの変更を失わないため）。
