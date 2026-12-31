# 実装完了前チェックリスト（coding-nextjs）

実装サマリーを書く前の自己検査。1〜5 は SKILL.md の実装規約 1〜5 と対応する。TDD の刻み方は、実装の段（コア `implement-flow`）の定めに従う。

## 1. server/client 境界（規約 1）

- [ ] `"use client"` は state / effect / event handler / ブラウザ API が要る最小の葉だけに付いている
- [ ] client コンポーネントからサーバ専用モジュール（DB クライアント・秘密を読む config）を import していない
- [ ] client へ渡す props はシリアライズ可能な値のみ（関数・DB ハンドル・秘密情報なし）

→ [../patterns/server-client-boundary.md](../patterns/server-client-boundary.md)

## 2. server action（規約 2）

- [ ] `"use server"` ファイルの値の export は action のみ（ヘルパー・定数・スキーマの同居 export なし。型だけの export〔`export type`〕は可）
- [ ] 各 action が 認証 → 入力検証 → 認可と処理 → revalidate / redirect の順
- [ ] 検証済みの明示フィールドだけをデータ操作に渡している（マスアサインメントなし）
- [ ] 更新・削除に所有権（または権限）チェックがある
- [ ] 失敗は構造化レスポンス＋エラーコードで返し、内部エラー詳細を client に返していない
- [ ] ミューテーション後に `revalidatePath` / `revalidateTag` / `updateTag` のどれかがある
- [ ] `redirect()` を try/catch で握りつぶしていない

→ [../patterns/server-action.md](../patterns/server-action.md)

## 3. データフェッチ（規約 3）

- [ ] データ取得は server component で行っている（client の `useEffect` フェッチに理由がある）
- [ ] 独立した複数の取得は `Promise.all` で並列化している
- [ ] ループ内のクエリ発行（N+1）がない

## 4. アノテーション（規約 4）

- [ ] 各 `page.tsx` に `@screen <Name>`（PascalCase）がある
- [ ] 各 `page.tsx` に、その画面（子の client component を含む）が呼ぶ server action を並べた `@usedActions` がある（server action のファイル・コンポーネントに書いた注釈は `nextjs feature-map` が拾わない）
- [ ] 視覚確認が要る画面には `@screenshot`（必要なら `-viewport` / `-auth` / `-waitFor`）がある

```bash
shirokuma-flow nextjs lint -p .          # @screen の欠落（warn）・PascalCase 違反（error）
shirokuma-flow nextjs feature-map -p .   # route ↔ 画面名 ↔ コンポーネント ↔ action の抽出結果を目視確認
shirokuma-flow nextjs routes -p .        # 追加した route が認識されているか
```

**前提（`nextjs` verb が在る条件）**: 拡張 `@shirokuma-library/nextjs` が CLI と同じ場所に入っているときだけ使える（プロジェクトの依存に在るだけでは読み込まれない）。`shirokuma-flow describe` の subcommands に `nextjs` が出るかで判定する。

- **無いとき①（推奨）**: `SHIROKUMA_CLI_EXTENSIONS=nextjs shirokuma-flow update` で入れる。利用者の環境の CLI も更新するので、人に確かめてから打つ。
- **無いとき②（足せない）**: プロジェクト自身の lint（`package.json` の `lint` script）と手動の grep で代える。打っていない `nextjs lint` を「error 0」と書かない。

## 5. 命名・構造（規約 5）

- [ ] ファイル名は kebab-case・コンポーネント/型は PascalCase・変数/関数は camelCase・定数は UPPER_SNAKE_CASE
- [ ] route group で整理し、app 間 import（route 配下モジュールの横取り）がない
- [ ] 共有モジュールは barrel export（明示再エクスポート・`export *` なし）
- [ ] 分割の目安を超えていない: server action 300 行 or 8 関数・コンポーネント 250 行（超えたら分割 → [../patterns/server-action.md](../patterns/server-action.md)）

## 6. ハイドレーション

- [ ] レンダー中に実行ごと/環境ごとに変わる値（`Date.now()`・`Math.random()`・`window` 参照・ロケール整形）を使っていない
- [ ] client 専用 ID を生成する UI 部品には mounted パターン等の対策がある

→ [../patterns/hydration.md](../patterns/hydration.md)

## 7. テスト

- [ ] テストを実装より先に書いた（red を確認してから実装した）
- [ ] server action: 正常系・未認証・検証エラー・（あれば）権限なし、の最低ケースが揃っている
- [ ] 各テストに `@testdoc`、`.skip` には `@skip-reason` がある

```bash
shirokuma-flow lint areas tests   # @testdoc / skip-reason 検査
shirokuma-flow lint coverage      # 実装ファイル ↔ テストファイルの対応
```

→ [../patterns/testing.md](../patterns/testing.md)

## 8. 最終確認

- [ ] プロジェクトの test / lint / 型チェック（package.json scripts）がすべて green
- [ ] `.next/` の無い作業ツリー（新しく作った作業ツリー・clone 直後）で型チェックするときは、`tsc` の前に `next typegen` を打った（`PageProps` などの経路の型は `next dev` / `next build` / `next typegen` が `.next/types` に作る。無いまま `tsc` を打つと、コードに誤りが無くても型エラーになる。追試状況: 実測（Next.js 16.4.2））
- [ ] `shirokuma-flow nextjs lint -p .` が error 0（拡張が無い環境では §4 の「無いとき②」に落とし、`skip(理由: 拡張未導入)` と記録する。実行していない検査を pass にしない）

## 9. 公開する応答と本番の観測（本番に出すアプリのとき）

- [ ] `next.config` に `poweredByHeader: false` がある。既定では応答に `X-Powered-By: Next.js` が付き、既知の脆弱性を持つ版を探す手がかりになる。追試状況: 実測（Next.js 16.4.2 の既定値が `true`）
- [ ] 未ログインで見える文言（ログイン・エラー・案内文）に、役割の名前・入れる条件・別の入口の案内が無い（在ると、攻撃者に狙う先の手がかりを与える）。その画面を使う人がログイン・登録・復旧をするのに要る案内（登録やパスワード再設定の入口など）は残すが、アカウントの有無で文言を変えない。文言を消しても認証・認可の確認の代わりにはならない
- [ ] 本番のサーバ側エラーを追える。ログは 1 行 1 件の JSON（時刻・要求の ID・経路・エラーの名前とスタック）で出し、サーバ側の source map を作って公開しない場所に置く。本番のエラーはクライアントには要約だけが返り、ビルド後のスタックはそのままではソースの行に戻らない。追試状況: `要確認（未追試）`（source map を作る設定の名前と、ログ基盤がスタックを戻せるかは、使う版とログ基盤で確かめる）
- [ ] CDN の後ろに置くアプリでは、クライアントの IP を CDN が上書きする専用のヘッダ 1 本だけから読み、`X-Forwarded-For` を読まない（クライアントが値を入れて送れるので、レート制限や監査ログの IP を偽れる）。CDN 側は、クライアントが送った同名のヘッダを捨てて上書きする設定にする。この読み方が安全なのは、オリジンへ CDN を経ずに届かない構成に限る（直接叩けると、専用のヘッダもクライアントが付けられる）。オリジンを CDN に絞るには、受け口（ALB ならセキュリティグループ）を CDN のオリジン向けの IP の範囲だけに開け、加えて CDN だけが付ける秘密のヘッダをオリジンの手前で確かめる（IP の範囲だけでは、同じ CDN を使う他者からも届く）。追試状況: `要確認（未追試）`（ヘッダの名前と上書きの設定は CDN ごとに違うので、使う CDN のドキュメントと本物の要求で確かめる）
