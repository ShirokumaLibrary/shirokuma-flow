---
name: writing-html-explainer
description: 確認用 What を HTML で可視化する解説ページを、pages submodule の共有テンプレートで生成する手順。基本は worker explainer-worker が SKILL.md を Read して使う。model が Skill ツールで起動してよいのは、作業セッション（skill issue-run-flow を起動したセッション）のメインが確認ビューを作る段で explainer-worker を使えない回だけ。それ以外のメイン（管理セッション・既定の方式）は起動せず explainer-worker へ委任する。Use when 作業セッションのメインが確認ビューを作る段で、Agent ツールが無い・explainer-worker が agent の一覧に無い・worker が起動しなかったか起動がエラーで返ったとき。
model: opus
---

# writing-html-explainer（確認用 HTML 解説の執筆）

- **目的**: 人に確認させる What（設計案・コンセプト・レビュー結果・計画・実装サマリー）を、HTML 1 枚に可視化する。Issue / PR の本文には概要を残し、図・案の比較・全決定の詳細は、生成した回はこの HTML が正本になる。
- **始める条件**: 生成の根拠がある（[[html-report-criteria]]「生成の発火（既定は生成しない）」）。読み手は worker `explainer-worker`。例外は、作業セッション（skill `issue-run-flow` を起動したセッション）のメインが `explainer-worker` を使えない回だけで、そのメインが読み手を兼ねる（使えない回の範囲と、worker の定義の「制約」節から当てる項目は skill `issue-run-flow` が持つ）。
- **完了**: `shirokuma-flow pages push` の返り値を確かめ、「返すもの」を返した。

この手順の中では、状態遷移と親リポの commit をしない（`pages push` が mainline の上で自分で行う gitlink の commit は除く。それ以外の gitlink は、PR を持つ作業セッションのメインが skill `committing-and-opening-pr` の手順で扱う）。

## 配置（pages submodule）

`.shirokuma/pages/{category}/{topic}/index.html` に置く。`{topic}` は kebab-case の短い slug か Issue 番号。索引を自動生成する構成では、その仕組みのカテゴリ一覧が正本で、下表はその部分集合でありうる（表に無いカテゴリを違反と判定しない）。

| category | 用途 | パス例 |
|----------|------|--------|
| `specs` | 恒久的な仕様・コンセプト | `.shirokuma/pages/specs/billing-rules/` |
| `issues` | Issue #N の確認用 What・設計レビュー | `.shirokuma/pages/issues/<番号>/` |
| `explainers` | Issue 補足の一時的な解説 | `.shirokuma/pages/explainers/{slug}/` |
| `manuals` | 組織内の運用マニュアルの入口ビュー（正本 md へのファイル単位のリンクだけ。置いてよいもの・前提は規範 `docs-placement`）。確認用の What ではないので、「HTML が正本」と執筆原則 1 の「読者に判断してほしい点」は当てない。記録行は、依頼を受けた Issue があるときだけ書く | `.shirokuma/pages/manuals/{slug}/` |
| `prs` | PR の補足 | `.shirokuma/pages/prs/{N}/` |
| `reviews` / `status` / `incidents` | レビュー・報告・ポストモーテム | `.shirokuma/pages/reviews/{slug}/` |

共有アセット（`style.css` / `theme.js` / `modern-normalize.css`）は pages ルート直下の `assets/` に 1 組だけ置き、各ページから絶対パス（`/assets/style.css?v=N`）で参照する。ページごとに複製しない。

### 初回（pages を一から作るとき・assets が未配置のとき）

同梱のアセットを pages ルート直下へコピーする（`{skill}` は本 SKILL.md が置かれているディレクトリ）:

```bash
mkdir -p .shirokuma/pages/assets
cp {skill}/assets/style.css {skill}/assets/theme.js {skill}/assets/modern-normalize.css .shirokuma/pages/assets/
```

`.shirokuma/pages/` が配信され `pages.baseUrl` から見えるかも確かめる。配信手段の用意は本 skill では行わない（[[pages-preview-infra]]）。

### 既存ページの移行（共有アセットが後から入った pages）

`<style>` ブロックや `style=` 属性を持つ既存ページは、共有アセットを置くと `lint areas docs` の `pages-no-inline-style`（error）に当たる。移行の手順は [reference/migrating-existing-pages.md](reference/migrating-existing-pages.md)。

## 手順

1. category / topic / タイトル / 親ページを、依頼と上の表から決める（親ページが分からなければ属性を省き、決めた値を返事に書く）。
2. 同梱テンプレートをコピーして置く:

   ```bash
   mkdir -p .shirokuma/pages/{category}/{topic}
   cp {skill}/reference/template.html .shirokuma/pages/{category}/{topic}/index.html
   ```

3. `{...}` のプレースホルダ（`<title>`・`<body data-parent-href=... data-parent-label=...>`・hero の各項目）を埋める。親ページが無ければ `data-parent-*` は属性ごと消す。共有アセットの `?v=N` は、その pages の `assets/` の現物（既存ページの値）に合わせる。Issue 確認ビューなら本文 hash を埋める（下の「骨格」）。
4. `<main>` を「執筆原則」と「守る作法」に従って書く。各 `<h2>` に `id` を付ける。
5. SVG を入れたら、ダーク対応を確かめる（`.shirokuma/pages/` を cwd にして実行）:
   ```bash
   for c in $(grep -oE '(fill|stroke)="#[0-9A-Fa-f]{3,6}"' {category}/{topic}/index.html \
               | grep -oE '#[0-9A-Fa-f]{3,6}' | sort -u); do
     grep -q "\[fill=\"$c\"\]\|\[stroke=\"$c\"\]" assets/style.css || echo "未対応: $c"
   done   # 何も出なければ全色がダークに追従
   ```
6. **表示確認**: 画面を見る手段がある回は、`pages.baseUrl`（`shirokuma-flow config get pages.baseUrl`）の下の `/{category}/{topic}/` で、ライト / ダークの切替・目次のスクロール・SVG がダークで読めるかを見る。無い回は、表示を確かめていないことを返事に 1 句書く。配信手段が既にあるなら、ローカルサーバを別に立てない（[[pages-preview-infra]]）。
7. 索引を持つ構成なら再生成する（手段はプロジェクト側が正本）。
8. `shirokuma-flow pages push` で submodule へ commit/push し、返り値の `pushed` / `pointerBump.done` を見る。`pushed` が false の回と、`pointerBump.reasonCode` が `branch-mismatch` 以外で `pointerBump.done` が false の回は、成功として返さず、その値を返す。`pointerBump.done` は作業ブランチの上では false になる（gitlink は PR が運ぶ）ので、その値と `pointerBump.reasonCode` を添えて返す（読み方は [[pages-preview-infra]] の「返り値の検分」節）。

## 骨格（`reference/template.html` が正本。以下は参考表示）

```html
<!DOCTYPE html>
<html lang="ja">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>ページタイトル</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Kosugi+Maru&family=M+PLUS+Rounded+1c:wght@500;700&family=M+PLUS+1+Code:wght@400;500;700&display=swap" rel="stylesheet">
<link rel="stylesheet" href="/assets/style.css?v=26">
</head>
<body data-parent-href="/specs/billing-rules/" data-parent-label="料金規則">
<main>
  <div class="hero"> ... </div>
  <h2 id="sec-1">1. 大項目</h2>
  ...
</main>
<script src="/assets/theme.js?v=5"></script>
</body>
</html>
```

- 書くのは `<main>` だけ。テーマトグル・目次・親ナビ・ドキュメントルート `/` へのリンクは `theme.js` が作る（`</main>` の直後で読み込み、`defer` を付けない）。
- **インラインスタイル禁止（lint error）**: `<style>` 要素と `style=` 属性を使わない。スタイルは `/assets/style.css` のテーマ変数（`--bg-soft`/`--ok`/`--warn`/`--accent` 等）とクラスだけで付ける。
- **Issue 確認ビューは本文 hash を埋め込む（drift lint）**: `.shirokuma/pages/issues/{N}/index.html` に `<!-- issue-body-sha256: <64桁hex> -->` を 1 行置く。値は、生成時に参照した元 Issue 本文のキャッシュ（`issue context` が作る `body.md`）の sha256（`shasum -a 256 .shirokuma/github/<owner>/<repo>/issues/{N}/body.md`）。`pages-issue-drift` が今の本文とのずれを warning で知らせる（行か、Issue 本文のキャッシュが無いと、何も出ずに検査から外れる）。再同期は同じ手順で書き直す。

## 執筆原則（内容の作法）

1. hero 直後に要点の `.summary-card` を置く。中身は「これで何が変わる / 何が言いたいか」と「読者に判断してほしい点」の 2 つで、ここだけ読めば判断に入れる状態にする。
2. 並列の項目は箇条書き（`<ul>` / `<ol>` / timeline / table）にし、理由や因果は短い段落で書く。1 文に 1 つの主張を書く。
3. 限界・不確実性・却下した代替案は、専用の固定枠で残す。`<details>` に入れず、末尾に流さない。
4. 判断が重い確定ステージでは、承認の手前に能動的問い（「あなたの見立て / 一文言い換え」など）を 1 つだけ置く。軽微ステージ（PR / 実装サマリー等）では置かない。

可読性の定量基準と認知的関与の基準は [[html-readability]]、どのステージで認知的関与を必須にするかは [[html-report-criteria]]。3・4 の部品は [reference/snippets.md](reference/snippets.md)。

## 守る作法

外すと表示が壊れる。書いた後と SVG を足した後に照らす。

1. head に Google Fonts の link を置く（Kosugi Maru / M PLUS Rounded 1c / M PLUS 1 Code）。
2. `.toc-grid` と `<aside>` を手書きしない（目次は `theme.js` が `<main>` 直下の `<h2>` から作る）。
3. timeline は `ol.timeline > li > span.t-tag` 構造。`.tl-item` 等は無効。
4. SVG は下の推奨カラーペアの色だけを使い、`<text>` には `fill` を指定する（無いとダークで消える）。新しい色を使うなら、`style.css` の `[data-theme="dark"] .diagram svg [fill="..."]` に暗色ペアを足す。
5. 純白 `#fff` / 純黒 `#000`・CSS ライブラリ・JS の動的レンダリングを使わない。

## 部品の早見

コピー用の HTML は [reference/snippets.md](reference/snippets.md)。

| シーン | 部品 |
|--------|------|
| ページ冒頭の主張 | `.hero`（`.eyebrow` + `h1` + `.lead` + `.tag`） |
| まとめ・重要事項 | `.summary-card`（`.warn` / `.ok` / 無印）+ `.label` |
| 限界・不確実性・却下代替案（畳まない固定枠） | `.summary-card.warn` / `blockquote.warn` |
| 承認前の能動的問い | `.summary-card` + `.tag question` |
| 選択肢の横並び比較 | `.card-grid` > `.card` |
| 状態・分類ラベル | `<span class="tag">`（意味色: `.ok` 緑 / `.warn` 警告色 / `.question` 紫。役割色: `.orch` = orchestrator〔青〕/ `.worker` = worker〔緑〕/ `.gate` = 人ゲート〔警告色〕。優先度色: `.priority-high` 赤 / `.priority-medium` 警告色 / `.priority-low` 無彩色。無彩色: `.status`） |
| 順序付き手順 | `ol.timeline > li > .t-tag` |
| 一覧データ | `<table>` |
| 全体図・関係図 | SVG（推奨カラーペア） |
| ファイル情報フッター | `.meta` |

- クラス名の正本は共有シート `.shirokuma/pages/assets/style.css`。使う前に `grep -nE '\.tag(\.|,|\s*\{)' .shirokuma/pages/assets/style.css` で在ることを確かめる。存在しない派生を書いても HTML は valid で、`lint areas docs` の `pages-unknown-class-variant` も一部しか捕まえない（通ったことを、クラスが在る証拠にしない）。
- 意味色と役割色は同じ色に見えるものがある（`.ok` と `.worker`、`.warn` と `.gate` と `.priority-medium`）。色だけで読者に区別させない。

SVG 推奨カラーペア（ダーク対応済み）:

| 用途 | fill | stroke | text |
|------|------|--------|------|
| process（青） | `#dde5ef` | `#4d7299` | `#2c4d75` |
| ok（緑） | `#dde5d0` | `#788C5D` | `#4f5f3d` |
| upstream（紫） | `#e6dde9` | `#856ea3` | `#4b3680` |
| warn / gate（黄褐） | `#f0e3c0` | `#b08838` | `#6e5417` |
| danger（赤褐） | `#ecd6cd` | `#a85040` | `#6e2f25` |
| neutral | `#F0EEE6` | `#D1CFC5` | `#3D3D3A` |

## ユースケース: closure-suggest 候補の人向け提示

`closure-suggest` が出す候補 JSON（`candidates[]`＝auto-close されなかった祖先）を、人がどの祖先をどう閉じるかを判断できる形に並べる。`candidates: []` の回は、HTML を生成せず索引にも足さない。閉じる操作はこの skill では行わない。

**モード**: 既定は「提案」。「実行済み」として書けるのは、起動元が実行済みと明示し、かつ実際に閉じた祖先の番号を渡してきた回だけ。未指定・曖昧・番号が無い回は提案として書く（人の判断待ちのものを「済んだこと」と見せない）。`.summary-card` の「読者に判断してほしい点」に、その回のモードを明示する。

- **提案の回**: 閉じるか維持するかの最終判断と実行は、人が既存 verb（`done` / `cancel` / `duplicate`）で行うと書く。継続型（EPIC / Research）の候補は、AI が完了条件を確かめて `done` で閉じ、確かめられない回だけ人が決めると書く。
- **実行済みの回**: どの祖先をどの `recommendedAction` で閉じたか・親カスケードの波及先・差し戻すコマンド（`shirokuma-flow issue reopen <n> --to "<status>"`）を書く。読者に求めるのは事後確認で、未実行であるかのように書かない。

祖先ごとに 1 行（`<table>`）か 1 カード（`.card-grid`）で、次を示す:

- 番号（`ancestor`）。何の祖先か（EPIC / Plan / Research）は候補 JSON に無いので、要るなら Issue を引いて補う。
- `whyNotAutoClosed`: `continuous` = 継続型 / `has-cancelled-child` = NOT_PLANNED で閉じた子を持つ / `has-duplicate-child` = DUPLICATE で閉じた子を持つ。
- 残件（`remaining` の `cancelledChildren`・`duplicateChildren`・`continuousChildren`。空配列は省いてよい）。
- `recommendedAction`: `keep`（維持。タグは無印）/ `done`（完了として閉じる。タグは `.ok`）の 2 値。
- 閉じる場合に人が使う verb（`done`＝完了・`cancel`＝キャンセル・`duplicate`＝重複として集約。どれを使うかは人が決める）。維持なら何もしない。

起点の祖先が Issue なら `.shirokuma/pages/issues/{番号}/`、横断の棚卸しなら `explainers` / `status` などに置く。

## 破棄（古い確認ビューの削除）

消してよいのは、自分が生成した確認ビューの 1 ディレクトリだけ。ワイルドカードと `-f` を使わず、pages の外を指さない。先にブロック A で参照元を洗い、その出力を読んでからブロック B を打つ（参照元が残ったまま消すとリンク切れになる）。各ブロックは、それぞれ 1 回の呼び出しで丸ごと打つ（シェル変数は呼び出しをまたいで残らず、`n` が空のままだと issues 配下全体が対象になりうる）。先頭の検査の行を省かない。

ブロック A（参照元を出す・読むだけ）:

```bash
root="$(git rev-parse --show-superproject-working-tree)"; [ -n "$root" ] || root="$(git rev-parse --show-toplevel)"
cd "$root"                                 # 親リポのルートへ出る（pages submodule の中から打った回も）
[ -d .shirokuma/pages ] || { echo "cwd が親リポのルートでない: $PWD"; exit 1; }
n='{番号}'                                 # 消す確認ビューの Issue 番号に置き換える
case "$n" in ''|*[!0-9]*) echo "番号が空か数字でない: '$n'（プレースホルダ未置換）"; exit 1 ;; esac
grep -rn "/issues/$n/" .shirokuma/pages    # 消える URL の参照元
```

ブロック B（消す）:

```bash
root="$(git rev-parse --show-superproject-working-tree)"; [ -n "$root" ] || root="$(git rev-parse --show-toplevel)"
cd "$root"
[ -d .shirokuma/pages ] || { echo "cwd が親リポのルートでない: $PWD"; exit 1; }
n='{番号}'                                 # ブロック A と同じ番号
case "$n" in ''|*[!0-9]*) echo "番号が空か数字でない: '$n'（プレースホルダ未置換）"; exit 1 ;; esac
if [ -d ".shirokuma/pages/issues/$n" ]; then rm -r ".shirokuma/pages/issues/$n"
else echo "対象が無い: .shirokuma/pages/issues/$n（cwd 誤り）"; fi
shirokuma-flow lint areas docs             # 参照切れ・親ナビ・孤児を表面化
```

索引を持つ構成なら再生成し、`shirokuma-flow pages push` で送る（返り値の確かめは手順 8 と同じ）。本文とずれた確認ビューの棚卸しは、`lint areas docs` の `pages-issue-drift` で見る。

## アセット更新（部品追加・スタイル変更時のみ）

`.shirokuma/pages/assets/style.css` か `theme.js` を変えたら、全ページ HTML（索引を生成する仕組みがあればその中も）の `?v=N` を同じ値で +1 する。確認:

```bash
grep -rnE 'style\.css\?v=|theme\.js\?v=' .shirokuma/pages
```

`modern-normalize.css` は `style.css` 冒頭の `@import "...?v=K"` だけ +1 する。

pages の `assets/` を変えても、本 skill に同梱の `assets/` は変わらない。次に「初回」で作る pages には同梱側の版が入る。

## 返すもの

書いた場所（リポジトリ内パス `.shirokuma/pages/{category}/{topic}/index.html`・記録行を書いた Issue / PR の番号）・`pages push` の結果の値・止まった回の理由の一言だけ。公開 URL と、Issue / PR に貼る Markdown リンクは返さない。
