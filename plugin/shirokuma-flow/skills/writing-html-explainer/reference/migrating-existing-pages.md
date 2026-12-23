# 既存ページを共有アセットへ移行する

共有アセットを使わず自己完結で書かれた確認ビュー（`<style>` ブロックと `style=` 属性を持つもの）を、共有アセットへ移す手順。共有アセットを置いたプロジェクトでは、移行が終わるまで `lint areas docs` が `pages-no-inline-style` で赤になる。一時的に検査から外す仕組みは無いので、枚数が多くても、ページごとに完了判定を通しながら完走する。

## 適用前提（外れたら手作業へ落とす）

手順 2 は、本文が `<div class="wrap">` 1 枚に包まれ、`</body>` の直前にその閉じ `</div>` が来るページにだけ当てる。1 枚ずつ骨格を確かめ、違う形のページは手作業で `<main>` 化する（違う形に当てると DOM が壊れ、lint は緑のままのことがある）。

## 手順

1. `<style>…</style>` を共有シートの `<link>` へ置換する。読み込みは pages ルート直下の絶対パス（`/assets/modern-normalize.css?v=N` → `/assets/style.css?v=N`）で、`?v=N` はその pages に置かれている `assets/` の現物に合わせる。骨格の正本は `template.html`（このファイルと同じディレクトリ）。
2. `<div class="wrap">` を `<main>` へ、`</body>` 直前の最後の `</div>` を `</main>` へ（適用前提を満たすページのみ）。
3. `</main>` の直後へ `theme.js` の `<script>` を追加する（`defer` を付けない。位置と `?v=N` の値は `template.html` に揃える）。
4. 色を持つ `style=` 属性を、共有シートのクラスへ写す。`border` で色を持つものは `.summary-card.warn`、`color` を持つものは `.tag.ok` のように、意味の合う既存クラスへ寄せる（新しいクラスを増やす前に `grep -nE '\.tag(\.|,|\s*\{)' .shirokuma/pages/assets/style.css` でシートを引く）。
5. 残りが色を含まないことを下の検査で確かめてから、`style=` 属性を落とす。

## 色が残っていないことの検査（手順 5 で落とす前に必ず打つ）

確かめずに落とすと、色の指定が黙って消える。

```bash
# 0 件であることを確認してから落とす（.shirokuma/pages/ を cwd にして実行）
grep -nEi "style=['\"][^'\"]*(color|background|border|shadow|outline|fill|stroke|#[0-9A-Fa-f]{3}|rgba?\(|hsla?\(|var\(--)" '{category}/{topic}/index.html'
```

- `{category}` / `{topic}` は、値が英数と `-` `_` `/` だけであることを確かめてから、引用符の内側へ差し込む。引用符は外さない。
- 0 件のとき `grep` は exit 1 を返す（これが成功）。
- 色の語を含まない書き方と、属性値を改行で折り返した形は拾わない。落とす差分も 1 枚ずつ目で見る。

## `issue-body-sha256` の行を消さない

`.shirokuma/pages/issues/{N}/index.html` の `<!-- issue-body-sha256: <64 桁 hex> -->` を、`<style>` ブロックや冒頭のコメントごと消さない。消すと `pages-issue-drift` が何も出さずにそのページを検査しなくなる。移行後に、この行が残っていることを 1 枚ずつ確かめる。

## 完了判定

移行した各ページについて、`shirokuma-flow lint areas docs` の `pages-no-inline-style` が 0 件で、`issue-body-sha256` を持っていたページではその行が残っている。
