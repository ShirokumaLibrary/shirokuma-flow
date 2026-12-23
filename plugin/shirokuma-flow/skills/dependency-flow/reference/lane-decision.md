# レーン判定（dependency-flow）

依存更新 PR を軽量レーン／課題化レーンのどちらに落とすかを決める手続き。迷ったら課題化する（誤って課題化しても、増えるのは追従 Issue 1 件だけ）。

## 依存更新 PR の識別（config が正本）

`pr list --state open` の返り値の `head`（ブランチ名）と `author`（login）を、config の値と照らす。

| 信号 | 引き方 |
|---|---|
| head ブランチの接頭辞 | `shirokuma-flow config get dependency.botBranchPrefixes` |
| author の login | `shirokuma-flow config get dependency.botAuthors` |

- 値は JSON 配列の文字列で返る。同じキーの中の要素どうしは OR（接頭辞は前方一致）、2 つの信号は AND で結ぶ。片方だけの一致では依存更新 PR と見なさない（接頭辞だけだと人が手で切った同名ブランチを、author だけだと同じ bot の別用途の PR を拾う）。
- author は API が返す login をそのまま照らす。`null` や空文字は一致と見なさない。
- キーが未宣言（`config get` が非 0）なら分類せず、宣言が無いことを報告して人に渡す。
- 照合値に当たらない PR には何もしない（open のまま残す）。取りこぼしは黙って起きるので、発見のたびに `total` / `count` / `truncated` を報告に載せる。

## 差分の取り方

- 差分は 2 段で取る。1 段目 `shirokuma-flow pr diff <PR#> --name-only` で、母集団・判定リスト・`status` の行を当てる（課題化ならここで決まる）。通った PR だけ、2 段目に patch 込みの `shirokuma-flow pr diff <PR#>` を取り、規模（major / minor / patch）と推移的更新を読む。
- 2 段目の一覧にも判定リストと `status` を当て直し、1 段目と食い違えば課題化する。
- `files_truncated`（一覧の切り詰め）と `patch_omitted`（patch 本文の省略）は両段で毎回読む。真なら読み切れていないので課題化する（切り詰められても正常に返る）。
- 規模は差分の実測から読む。PR タイトル・本文・bot が貼ったリリースノートは判定の根拠にしない。

## 決定表

上から順に当て、最初に当たった行のレーンを採る。

| 観測 | レーン |
|---|---|
| `pr diff` の `changed_files` が 0（母集団が空＝観測が成立していない） | **課題化** |
| `ci <PR#>` の `allowed` が false かつ `not_run` が false（落ちた・実行中・一部だけ走った・実行の有無を読めない、のいずれも含む） | **課題化** |
| 判定リスト（下記）に載っていないファイルが含まれる、または `status` が `modified` 以外のファイルが含まれる | **課題化** |
| マニフェスト差分の中に major が 1 件でもある | **課題化** |
| マニフェスト差分が読み切れない（semver 範囲記法・エコシステム表記が判定不能、`files_truncated` / `patch_omitted` が真） | **課題化** |
| 上のいずれにも当たらない（全件 patch / minor ∧ CI が緑か走っていないか ∧ 差分がマニフェスト／ロックのみ） | **軽量** |

- **判定リスト**は config が正本: `shirokuma-flow config get dependency.manifestFiles`（マニフェスト）と `shirokuma-flow config get dependency.lockFiles`（ロックファイル）。載っている形だけを許可し、エントリがファイル名だけならファイル名で、パスを含むならパスで照らす。未宣言ならレーンを確定せず人に渡す（リストを推測で広げると、検証の実走で許す範囲も広がる）。リストの外のファイル（設定・スクリプト・ソース）を含む PR を軽量に乗せると、PR 側で指定された文字列を手元で実行する経路が開く。
- **`status` はリテラルで照らす**。軽量に乗せてよいのは `modified` だけで、`added` / `removed` / `renamed` / `copied` / `changed` / `unchanged` と未知の値は課題化する。
- **CI は `ci <PR#>` の判定をそのまま使う**。check-run を自前で解釈して緑と読み替えない。

## CI が走っていない PR

次はどれも「緑」ではなく未検証である。`allowed` だけを読むと見分けられない。

- `no_ci`: check-run が 1 件も無い（`allowed: true` で返る）
- `not_run`: check-run の全件が、1 ステップも実行せずに failure（`allowed: false` で返る）
- `skipped`: check-run の全件が `SKIPPED`（`allowed: true` で返る）
- verdict が `success` で、`pr checks` の `skipped_checks` が空でない: skip された workflow の範囲が未検証

未検証であることだけを理由に、この表で課題化しない（CI をどの base で回すかはプロジェクトの設定で、証跡は軽量レーンの中で作る）。止めるのは軽量レーンの側で、次の 3 つのどれかを満たせない回は課題化へ回す。

1. 検証を実走し、`軽量レーン可否` が `可`（V3 が赤い回・`未実施`・`不能` は、証跡が在っても満たさない）。
2. 証跡が実走の出力である（worker が結果ファイルへ書いた V3 / V4 の判定。「実走した」という申告は証跡にならない）。
3. 証跡を PR へコメントで残せた。

## group PR（複数依存を同梱した PR）

- 同梱物のうち最も重いものがレーンを決める（patch 20 件と major 1 件なら課題化）。分けるかどうかは処分の問題として、人の確定に渡す。
- group PR は、除外された依存を抜いて作り直されることがある。作り直された PR の本文に元の判断は残らないので、判断の根拠は追従 Issue の「再挑戦条件」節に置く。
