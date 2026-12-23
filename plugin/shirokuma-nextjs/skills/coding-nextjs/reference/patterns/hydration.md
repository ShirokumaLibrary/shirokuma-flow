# hydration 不一致の対策パターン

SSR の HTML と client の初回レンダーを一致させるための、実装時の決まり。

## 発生源と対策

| 発生源 | 対策 |
|---|---|
| 時刻・乱数・ロケール整形（`Date.now()`・`Math.random()`・`toLocaleString()`） | server component で値を確定し、確定した文字列を props で渡す |
| 自前で作る連番・ランダムの ID | React の `useId()` を使う |
| `window` / `localStorage` / `navigator` の参照と、それに依るテーマ・ログイン状態の分岐 | `useEffect` で取得して state に入れ、初回レンダーは両者に共通のフォールバックを描く。`typeof window` の分岐も初回の不一致になる |
| client 専用の ID を振る UI ライブラリ（ヘッドレス UI 系のドロップダウン・ダイアログ等） | 下の mounted パターン |

## mounted パターン（client でしか正しく描けない UI）

`useEffect` で `mounted` を true にし、それまではプレースホルダーを描く。プレースホルダーは次を満たす。

1. 見た目を本物と一致させる（レイアウトシフトを起こさない）
2. `disabled` にして、マウント前の操作を防ぐ
3. スクリーンリーダー向けのテキスト（`sr-only` 等）を保つ

## suppressHydrationWarning は最終手段

不一致が仕様上避けられない単一の要素（`<html>` のテーマ属性・`<time>` の相対時刻）に限る。子孫には効かないので、ツリーごとの握りつぶしに使わない。
