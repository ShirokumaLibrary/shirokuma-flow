# route 設計パターン

## route の構成

- レイアウトや認証の境界を共有する route は route group（`(group)`。URL には出ない）でまとめる。独立したページが少数ならフラットのままでよい。深い入れ子の route group は、効いているレイアウトを追えなくなるので避ける。
- 動的ルート（`[id]`）は、パラメータの検証を設計に含める。
- parallel route（`@slot`）と intercepting route（`(.)path`）は、独立したローディングや、共有できる URL を持つモーダルが要るときだけ使う（挙動を追いにくくなる）。

## proxy（Next.js 16 で `middleware` から改名）

- **置いてよいもの**: 未認証のリダイレクト・ロケールの検出・セキュリティヘッダ・ヘッダで決まるフィーチャーフラグ。順序は、セキュリティヘッダ → ロケール → 認証 → フラグ。
- **置かないもの**: 重いデータ取得（対象の全 route を止める）・ページ単位の認可（ページか、データを取る所で確かめる）・業務ロジック。
- **matcher**: 守る範囲を列挙するか、静的ファイルなどを除いて残り全部に当てる。server action は使われた route への POST として届くので、matcher から外した経路では action にも proxy が掛からない。proxy を認可の唯一の置き場にしない。
- **名前とランタイム**: Next.js 16 では `proxy.ts` と `proxy` 関数で、ランタイムは nodejs に固定。`middleware.ts` は非推奨で、Edge ランタイムを使い続ける回だけ残す。15 以前は `middleware.ts`。

## アノテーション方針（feature-map 連携）

`shirokuma-flow nextjs feature-map` は page ファイルだけを読み、画面↔部品は page の import から、画面↔action は page の `@usedActions` から、route はファイルの位置から導く（`@usedComponents`・`@route` は読まない）。どの単位を 1 画面とみなすかを、route 階層と一緒に決める。

## 認可を経路の一覧で一元管理する構成では route handler を選ぶ

認可を「経路（URL）の一覧」に集めて 1 か所で判定する構成（proxy や共通の判定が URL を見て許可する形）では、書き込みの口に server action ではなく route handler（`app/**/route.ts`）を選ぶ。

- **何を防ぐか**: server action は、それを呼ぶページの URL に対する POST として届き、どの action かは URL ではなくヘッダで決まる。経路の一覧は action を区別できないので、一覧の外に口ができる（ページの閲覧を許した相手が、そのページから呼べる action をすべて呼べる）。
- server action を使うなら、一覧での判定に頼らず action の中で認証・認可を確かめる。
- 追試状況: `要確認（未追試）`。Next.js 16.4 同梱のドキュメント「data-security」の server action の節と照合した（直接の POST で届くことを手元で再現してはいない）。
