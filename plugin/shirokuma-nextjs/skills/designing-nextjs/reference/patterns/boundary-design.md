# 境界設計パターン（server/client 境界・データ取得層）

server/client の境界と、書き込みの口・再検証について、設計で決めることと守ることを置く。

## 境界の原則

- page / layout / セクションは server のまま、インタラクティブな末端（フォーム・トグル・メニュー）だけを client にする。`"use client"` のファイルから import されるものはすべて client のバンドルに入る。
- 境界を越えて渡してよいのは、シリアライズ可能な props と server action の参照だけ。**秘密情報（API キー・接続文字列・セッション秘密）は渡さない**。
- データは server で取り、互いに依存しない取得は並列にする。client での取得は、ユーザー操作に応じた追加取得などの理由があるときだけにする。

## server/client の合成

- データを取る部品は server に保ち、client の部品へは props か `children` / スロットで渡す。client のファイルから import したものはすべて client になるが、`children` で渡した中身は server のまま残る（例: client の `<Modal>` に server で描いた中身を渡す）。
- 状態は、サーバーで取れるものは props、共有したい絞り込み・並び替えは URL の search params、client だけの共有状態は Context で持ち、外部ストアは足りないときだけ足す。

## 書き込みの口: server action か route handler か

| 条件 | 選ぶもの |
|------|---------|
| 同一オリジンのフォーム送信・変更 | server action |
| 認可を経路の一覧で一元管理する構成 | route handler（[route-design.md](route-design.md) の最後の節） |
| Webhook・サードパーティのクライアント・外部へ公開する API | route handler |

どちらでも、認証・入力検証・認可をその口の中で行う。**CSRF 対策（Origin と Host の比較）が組み込まれているのは server action だけ**なので、cookie で認証する route handler では Origin の検証を自分で入れる。破壊的な操作にはレート制限を設計に入れる（組み込みの保護には無い）。

### server action の中の順序

設計では、action ごとに次の順で何をするかを書く。

1. **認証**: 最初に確かめる。読み取りだけの action でも省かない（action は公開の HTTP エンドポイントである）。
2. **入力検証**: zod 等のスキーマで server 側で行い、検証を通った明示のフィールドだけを後へ渡す。
3. **認可**: 更新・削除の前に、そのユーザーがそのリソースを操作してよいか（所有権・ロール）を確かめる。
4. **処理**: 複数のテーブルにまたがる書き込みはトランザクションでまとめる。変更に伴うメール・通知など外への送信は、action の中で直接行わず、同じトランザクションで送信待ちの表へ積み、別のワーカーが送る（直接送ると、変更は取り消されたのに送信だけが済む、またはその逆が起きる。追試状況: `要確認（未追試）`＝配布物の作成側は確かめていないので、使う版と構成で自分で確かめる）。積み方と送り方の決まりは、shirokuma-infra プラグインが在れば `designing-aws` skill の `reference/patterns/aws-resource-patterns.md`「送信待ちの表とワーカーで外へ送る」。
5. **再検証・リダイレクト**: 下の「再検証」で決めた範囲を消す。

## 再検証

変更ごとに、古い表示が残る範囲（route か tag か）を挙げ、`revalidatePath` / `revalidateTag` / `updateTag` のどれで消すかを決める。更新頻度の低い一覧は時間ベースの `revalidate` でもよい。
