# server/client 境界パターン

SKILL.md 規約 1・3・5 の詳細。

## 境界

- page / layout / セクションは server のまま、インタラクティブな末端（フォーム・トグル・メニュー）だけを client にする。`"use client"` のファイルから import されるモジュールはすべて client バンドルに入るので、そのファイルの import を最小に保つ。
- 境界を越えて渡してよいのは、シリアライズ可能な props と server action の参照だけ。**秘密情報（API キー・接続文字列・セッション秘密）は渡さない**（props は client に届き、漏れる）。
- サーバ専用モジュール（DB クライアント・秘密を読む config）を client から import しない。`server-only` を import しておくと、誤った import がビルドエラーになる。
- `NEXT_PUBLIC_` の付いた環境変数は client に出る。公開してよい値だけに付ける（付かないものは client では `undefined`）。

## データフェッチ

- server component で直接取る。client の `useEffect` フェッチは、ユーザー操作に応じた追加取得などの理由がある場合だけにする。
- 互いに依存しない取得は `Promise.all` で並列にし、A の結果で B を引くときだけ逐次にする。
- 遅い取得は `<Suspense>` で区切る。route 単位のフォールバックは `loading.tsx` / `error.tsx`。
- `params` / `searchParams` は Promise。型も Promise で書き、`generateMetadata` でも使う前に await する（Next.js 16 で同期アクセスは無くなった）。
- ミューテーションの後は `revalidatePath` / `revalidateTag` を呼ぶ（漏れると古い表示が残る）。Next.js 16 の `revalidateTag` は第 2 引数（`cacheLife` のプロファイル。推奨は `"max"`）が要り、引数 1 つの形は非推奨。server action の中で自分の書き込みをすぐ読ませたいときは `updateTag` を使う。静的化したい page の `export const revalidate = <秒>` は更新頻度で選ぶ。

## 構造（規約 5）

- URL に出さない区分は route group（`(group)`）で整理する。
- barrel export は明示の再エクスポートにする（`export *` は名前の衝突を起こす）。
- app 間 import をしない。共有するものは `components/` / `lib/` へ移す。
