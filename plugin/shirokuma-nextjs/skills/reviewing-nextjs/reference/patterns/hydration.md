# hydration 不一致: 検出 → 修正方針

criteria NS2 の検出手順。指摘では、下の表の直し方を名指す。

## 差分で見る兆候

| 兆候 | 指摘する直し方 |
|------|------|
| レンダー経路の `Date.now()`・`new Date()` の整形・`Math.random()`・`toLocaleString()` / `Intl.*` | server component で値を確定し、文字列を props で渡す |
| 初回レンダーでの `window` / `localStorage` / `navigator` 参照（`typeof window` の分岐を含む） | `useEffect` で取得して state に入れ、初回は共通のフォールバックを描く |
| client 専用 ID を生成する UI 部品（ヘッドレス UI のドロップダウン・ダイアログ等）を SSR のツリーに直置き | mounted パターン（マウント前は、見た目を合わせた `disabled` のプレースホルダーを描く） |
| 自前の連番 / ランダム ID | React の `useId()` |
| `suppressHydrationWarning` の新規追加 | 仕様上避けられない単一要素（`<html>` のテーマ属性・`<time>`）以外は不可。ツリーごとの適用は指摘する |

## 深刻度の目安

- 実際に hydration エラーが出る（再現手順あり）→ High。
- 兆候はあるが今はエラーにならない（たまたま一致する値）→ Medium。
- `suppressHydrationWarning` の妥当な単一要素への適用 → 指摘しない。
