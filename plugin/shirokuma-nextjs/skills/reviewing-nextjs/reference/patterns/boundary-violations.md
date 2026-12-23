# server/client 境界違反: 検出 → 修正方針

criteria NH1 / NS1 / NS4 の検出方法と直す向き。

| 項目 | 検出 | 修正方針 |
|---|---|---|
| 1. 秘密 / サーバ専用モジュールの client 漏れ（NH1） | 差分の `"use client"` ファイルの import 先を辿り、DB クライアント・ORM・秘密を読む config・セッション秘密が連鎖に入っていないかを見る。`NEXT_PUBLIC_` の環境変数に秘密値が入っていないかも見る | データアクセスを server 側へ移し、client へはシリアライズ可能な結果だけを渡す。サーバ専用モジュールに `server-only` を import させ、再発をビルドエラーにする |
| 2. client のみの認可（NH1） | ボタンを隠す・リダイレクトするだけで、対応する server action・データ取得側に認可が無い | server 側に認証・認可を足す。client の出し分けは UX として残してよい |
| 3. 不要な `"use client"`（NS1） | state / effect / event handler / ブラウザ API を使っていない。または親コンテナに付いていて、インタラクティブなのは子の一部だけ | ディレクティブを外すか、境界を葉まで下げ、静的な部分は children / props で合成する |
| 4. client での不適切なデータフェッチ（NS1） | `useEffect` ＋ `fetch` で初期表示のデータを取っている（ユーザー操作が起点でない） | server component で取り props で渡す。操作起点の追加取得だけ client に残す |
| 5. 逐次 await / N+1（NS1） | 互いに依存しない `await` が縦に並ぶ。ループの中でクエリ・action を 1 件ずつ発行している | 独立した取得は `Promise.all`、ループ内クエリは一括取得（IN 句・バルク API）にする |
| 6. revalidate 漏れ（NS1・実害があれば High） | 新しいミューテーション action に `revalidatePath` / `revalidateTag` / `updateTag` のどれも無い。既存の page の `revalidate` 値と突き合わせ、更新が反映されない経路を特定する | 成功後に、影響する route / tag を無効化する |
| 7. app 間 import・構造違反（NS4） | `@/app/(other)/...` のように、route 配下のモジュールを別 route から import している。`(group)` が URL を変えると誤解した構成 | 共有するものは `components/` / `lib/` へ移す |
| 8. 非同期 params の同期アクセス（NS4） | page / layout / `generateMetadata` の `params` / `searchParams` を await せずに読んでいる。型が `Promise<...>` でない | 型を `Promise<{...}>` にし、使う前に await する |
