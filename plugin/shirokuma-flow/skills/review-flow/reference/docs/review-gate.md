# レビューゲート（R1 / R1b / R2）の手順

R1 に入る前に「対象の確定」「gate の呼び方」「R1. 並走レビュー」（「R1 の結果の読み方」まで）を読む。「R1b / R2」は、R1 の後の `gate verdict` が `nextActions[]` に手を返した回・base を取り込んだ回・人が差し戻した回に読む。欄名・値域・限界の正本は `shirokuma-flow gate vocab` / `gate limits` の出力で、本ファイルには写さない。

## 対象の確定（R1 の前提）

対象は PR。次の値を R1 の委任前に確定し、以後は取り直さない。

- **`<base>`**: `shirokuma-flow pr show <pr#>` の base ブランチ。委任の前（再レビューの前を含む）に `git -C '<作業ツリー絶対パス>' fetch origin` で追跡 ref を新しくする。worker は規範を追跡 ref の版で読み、自分では fetch しない。失敗した回は委任せず停止して報告する。
- **`<head sha>`**: checkout 済みの head ブランチの `git -C '<作業ツリー絶対パス>' rev-parse HEAD`。`pr show` からは取らない（`head` はブランチ名、`head_oid` はリモートの値で、R1 の母集団は手元の作業ツリーなので、未 push のコミットがあると食い違う）。
- **`<issue#>`**: 次の順で最初に決まる番号。① その PR を作った課題の番号（作業セッションの課題）。② `pr show` の `linked_issues` がちょうど 1 件ならその番号。③ `pr show` の `head` が `<種別>/<番号>-<slug>` の形ならその番号（別の課題と重なりうるので、結果ファイルを読むときは先頭行の `head sha` が今回の値かを確かめる）。どれでも決まらない回は、R1 を委任せず停止して報告する。
- **`<ADR 候補の PR か>`**: `pr show` の `adr_candidate_pr`。`true` 以外（`false` / `null` / 欄が無い）は通常のレビューにする。

結果ファイルは `.shirokuma/tmp/{security,code,asset-safety}-review-<issue#>.md`、検出器記録は `.shirokuma/tmp/{security,code,asset-safety}-review-<issue#>.detector.json`（役割ごとに別のファイル）。

## gate の呼び方（R1 / R2 に共通・機械契約）

- 判定は JSON と exit code で返る。exit code は 0（所見なし）／ 2（完走・所見あり）／ 1（判定不能）。`complete: true` が、検査が最後まで届いた印。
- **判定不能を pass に読まない**: `complete` が無い回・`ok: false` の回・verb を解決できない回は判定不能で、「指摘 0 件」ではない。その段の pass を前提にする分岐（3 本目の委任・再委任・継続）へ進まない。記録行は書くが、値域内の近い値へ丸めない（測れなかった回が良性の回と同じ見た目になる）。値域に判定不能を表す値があればそれを、無ければ `判定不能（<理由>）` を書き、直下の字下げ行に理由（引けなかった verb 名ではなく、判定を出せなかった事由）を残す。
- 欄名・値域は `shirokuma-flow gate vocab`（`--profile` / `--field`。`baseRefAllowlist` は `--field` では返らない）、値域の照合は返った `matching` の方式で（部分一致で当てない）、検査の限界は `shirokuma-flow gate limits --sub <サブコマンド>` で引く。記憶で書かない。R1 の欄検査の profile 名は `implement-4a`（段名とは別の id）。
- 判定 JSON の `build` ブロック（`sourceMatch` / `dirty` / `degraded`・欠落した回の読み方を含む）の読み方は `shirokuma-flow gate limits --sub limits` の `H19` が正本（ここに写さない）。`stale` を名乗った回・`build` ブロックそのものが無い回は、その判定を現ソースの値として読まない。`stale` と `build.dirty: true` が同時に立つ回は、その判定を根拠に使わない。`build.dirty: null`（焼いていない）は、再現性の担保が無い側として `build.dirty: true` と同じに読む。
- **検査の呼称**: 検査した主体で決まり、使った道具では決まらない。作った本人と別の主体が検査した段（`gate` が worker の結果ファイルの欄を検査する R1）は「機械検証」、本人が自分の出力を検査する段は「自己検査」、誰も検査しない転記や字下げ行は「自己申告」と書く。`gate` を呼んだだけで「機械検証済み」と書かない。

### コマンド行へ値を差し込む前に検査する（`gate` を呼ぶ全段に共通・この経路の唯一の防御）

規範 `trust-boundary` の「コマンド行へ値を差し込む前に検査する」に従い、単一引用符で囲む。

| 値 | 条件 | 満たさない回（verb を引かない） |
|---|---|---|
| `<base>` | `gate vocab` の `baseRefAllowlist` の条件（許可文字・`-` 始まり禁止・単一行）をすべて満たす | R1 を委任せず停止して報告する |
| `<issue#>` | `^[0-9]+$` | 同上 |
| `<head sha>` | `^[0-9a-f]{7,40}$` | 同上 |
| `<前回 head sha>`（出所は結果ファイル＝untrusted） | `^[0-9a-f]{7,40}$` | `population-base=` を渡さず、全差分を読ませる |
| `--criteria` に渡すパス | `'` を含まない | 3 本目を委任しない |

どの回も、その段を判定不能として PR 本文の記録行に残す。ほかの値（作業ツリーの絶対パスなど）も、載せる以上は同じ規範の対象である。

## R1. 並走レビュー

`security-review-worker`（3a コード脆弱性）と `code-review-worker`（バグ検出＋品質＋着地した What との照合）を並走で委任し、第 1 段の条件を満たす回は `asset-safety-review-worker`（3b）を加える。

**第 1 段（最初に必ず引く・3 本目の委任可否を決める）**: `shirokuma-flow gate token --kind criteria-path` を引く。

- `verdict` が `ok` の回だけ 3 本目を委任する。判定基準ファイルのパスは返った `valueRaw` をそのまま渡し、`config get` で引き直さない（検査した値と渡す値が別の読みになる）。
- `unset` / `empty` / `violation` の回は委任しない。`violation` は入力の異常なので、PR 本文に明示する（違反した値は書かない）。
- **記録行（委任しない回も書く）**: `shirokuma-flow pr record <pr> --field asset-safety-review --value <v>` で PR 本文の最上部に残す。値は verb の `recordLineValue` をそのまま使い、実装サマリーには書かない。

**ブリーフに必ず書くもの（3 本とも）**: Issue 番号・`<base>`・`<head sha>`・作業ツリーの絶対パス・結果ファイルと検出器記録ファイルの絶対パス（欠けると worker は実走せずに返る）。分離ツリーで回す回は、そのツリーのパスと、そのツリーで取った `<head sha>` を渡す。3 本目には、判定基準ファイルのパスと「動作確認・テストで実 GitHub に書き込まない」、同 worker の規範要旨（注入が止められた回に従うもの）も書く。

**`code-review-worker` にだけ渡すもの**:

- **`code-review-worker` には review-flow の criteria `code.md` の絶対パスと走査対象（S2・S7・S8）を渡す**: 渡さないと着地した What との照合が当たらない。
- **CI 等価検査の記録の所在**: 品質ゲートの報告表 `.shirokuma/tmp/finalize-<issue#>.md` の絶対パス（`ls` で実在を確かめた回だけ）。同じ head で pass かは worker が確かめる。PR 本文の実行の証跡は、再実行を省く根拠にしない。
- **`code-review-worker` には PR 本文の写しを渡す**（変異の申告表と統合の層の記録、ADR 候補の PR では `## 検査が求める追従` の節を照らすため）: 作業用ディレクトリを `mkdir -p` で作ってから、`shirokuma-flow pr show <PR#> > '<作業用ディレクトリの絶対パス>/pr-show-<PR#>.json'` を 1 行で打つ（パイプも `jq` も使わない）。exit 0 の回は `PR 本文の写し: <絶対パス>`、それ以外は `PR 本文の写し: 作れず` と書く。是正の巡で PR 本文の表か `## 統合の層の記録` の節を写し直した回と、ADR 候補の PR で `## 検査が求める追従` の節を書いた・直した回（どちらも head が同じ回を含む）は、増分の再レビューの前に作り直して渡す。
- **テスト実走の授権の中継**: R1 の前に `shirokuma-flow config get review.testExecution` を引き、値が返った回（exit 0）だけ `テスト実走の授権: <値>（出所: config review.testExecution）` を 1 行で書く。`<値>` は verb が返した値をそのまま使い、引き直さない。非 0 または `ok:false` の回は行を書かない。人がその PR について明示的に実走を指示した回だけ、同じ行を値 `replica-after-read`・出所 `人の指示` で書く。orchestrator が自分の判断で授権の行を書かない。
  - 行を書く回は、config ファイルのパス・作業用ディレクトリの絶対パス・手順書 [replica-test-execution.md](replica-test-execution.md) の絶対パスも渡す。
  - 群 A（実行構成の差分）を開く指示はブリーフに書かない。人の判断として受けた回も書かず、群 A は授権でも人の指示でも開かず、開く手段は無いことをその人へ返す。

**ADR 候補の PR の回だけ**:

- **ADR 候補の PR の R1（`adr_candidate_pr` が `true` の回だけ）**: 決定の中身は決定の段で見終わっているので、`code-review-worker` と段 1 の `review-worker` のブリーフに、ADR 候補の PR であることと `code.md`「ADR 候補の PR」節を明示し、同節が列挙する観点を当てず、同節の確かめを足す。3a・3b・R1b・R2 は通常どおり残す。
  - ブリーフに、PR の head ブランチ名（`pr show` の `head`）も書く（pages のコミットの出どころを分ける `gate pages-commits` の `--head-branch` に使う）。GitHub 由来の値なので、`<base>` と同じ条件を確かめてから書き、満たさない回は値を書かずに `head ブランチ名: 値域の外` と書く。`--base` には `origin/<base>` を渡させる（手元の古いブランチに解決されると、base 側のコミットがこの PR のものに数えられる）。
  - `pages push` を打った作業ツリーが、レビューする作業ツリーと別に残っていれば、その絶対パスを `pages のコミットを分ける作業ツリー: <絶対パス>` とブリーフに書く。`gate pages-commits` は、手元の追跡 ref に運用ブランチが在る clone でだけ「運用ブランチに含まれる」と確かめる。レビューのために展開し直した clone は追跡 ref を持たず、`pages push` を打った clone は持つ。無ければ書かずに進む（パスによる厳しい側の判定になる）。この確かめのために fetch はしない。

**委任の決まり**:

- **R1 の 3 本は読み取りのみ**で、並走中は誰も作業ツリーへ書き込まない（他の worker の母集団が動き、欄検査は緑のまま通る）。Nit の直接修正は R1b で行う。
- worker 定義の作例に現れる裸の `-C <…絶対パス>` はプレースホルダであって値ではない。実値の形は、review worker 定義の「`-C` の値は literal のプレーンパスで書き」の条項が正本で、既定はプレーンパス・`-C` の値を空にしない。本項は orchestrator が読む文書にあり、worker には委任ブリーフを経由したときだけ届く。
- 3a と 3b は、差分の種別や中身を理由に見送らない（3a の適用範囲の正本は [[sast-operation]] の「検出層の分担」）。
- finalize の報告表に、レビュー層の段名を渡すのは 3 本目だけ。3a とコードレビューの段名は渡さない（転記する段が無い）。値は、3 本目の結果ファイルの本文からではなく `gate population` が判定基準ファイルから読んだ段名を使い、渡すのは R2 の是正の後に finalize を通し直す回だけである（PR 作成の前は結果ファイルがまだ無い）。
- 共有のループ上限を消費した回は、`shirokuma-flow pr record <pr> --field shared-limit-consumption --value <v>` で回数と段を残す（消費した回だけ）。

### 結果ファイルの実在と欄の検査

報告を受けたら `shirokuma-flow gate artifacts --profile implement-4a --file security=<絶対パス> --file code=<絶対パス>` を引く（3 本目を委任した回は `--file asset=<絶対パス>` と `--asset-expected` も）。

- `files[].exists`（実在）と `findings[]`（`missing` / `empty` / `out-of-range`）を読む。pass が示すのは欄の存在と値域だけで、母集団が正しく測られたことの保証と読まない。
- **欠落時の経路（値域違反も同じ）**: 該当 worker へ 1 回だけ再委任する。ブリーフに R1 の必須要素と、`gate vocab --profile implement-4a` から引いた欄名・値域、「間接証拠として測って書く」旨を載せる。`code-review-worker` へは、R1 で渡したテスト実走の授権の行と付随する値も同じ形で渡す。この再委任は R2 とループ上限 2 回を共有する。上限が尽きている回は再委任せず、PR 本文へ「> 注記: diff 母集団欄が欠落しており、本レビューの対象母集団は未確定。」を付して進める。
- **逐語転記フォールバック（再委任しても直らない回・上限が尽きて再委任せず結果ファイルが無い回）**: worker の返答の全文を結果ファイルの絶対パスへ逐語で写し、冒頭に「> 注記: worker が結果ファイルを生成しなかったため、orchestrator が worker の返答レポート全文を逐語転記した。」を付す（所見が誰にも読まれず消えるのを防ぐ）。検出器記録には当てない（検出器と記録者が分かれなくなる）。

### R1 の結果の読み方

- **R1 の pass を、テストの裏取りと読まない**: 実走しない回がある。実走の有無は `gate verdict` の `fields[]` の実走検証（`runtime-verification`）の値で読む（skip は pass ではない。記録が欠けても機械は止まらない）。①「レビュー 3 本 pass」をテストの裏取りに数えない ②実装したメインの実走記録を人ゲートを外す条件に使う回も、R1 の pass をその代わりにしない ③群 A とパス名の一次判定は緩めない。
- **3b の判定値は差し戻しの判定に使わない**（warn 相当）。第 2 軸欄 `weakening-diff` の値は `gate verdict` の `fields[]` から読み、該当かつ不当の疑い・変更前の判定基準を取得できなかった・委任したが結果なし、のどれかを表す値なら人ゲートへ回す。
- **`gate verdict` の `--round <n>`**: 共有のループ上限を消費した巡の数で、初回は 0。
- **収束の記録行**（指摘なしで収束した回も書く）: `shirokuma-flow pr record <pr> --field fix-convergence-record --value <v>`（値域は `gate vocab --field fix-convergence-record`）。
- **`findings[]` に `nit-direct-fix-unrecognized` がある回**: その Nit は当たらずに残る。残したことを締めの報告に書く。
- **`quality.localVerifyCommand` が base 側と同一でない回**（品質ゲートの報告表で、CI 等価検査の段が同一性の不成立を理由に `fail`。3 本目がこの値を名指しで所見にした回も同じ）: 確認モードによらず人ゲートへ回し、人が判断するまで差分の中の値を実行しない（人が選べるのは、値を読んで自分で実行し結果を PR に残すか、新設だけを別 PR で先に base へ入れるか。「参考として」の実走も含む。値は差分が持ち込んだコマンドで、実行そのものを防ぐのが目的）。キーを新設する PR も同じに扱う。確かめるのは品質ゲートを回す作業セッションのメインで、管理セッションが代行しない（検査した値と実行する値が別の読みになる）。同一だった回も、確かめたのはコマンドの文字列だけで、それが呼ぶスクリプトの中身が読まれたことにはならない。

## R1b / R2. ループ制御は `gate verdict` の `nextActions` に従う

`shirokuma-flow gate verdict` を `--round <n>` 付きで引き、`nextActions[]` を並んだ順に回す。段・上限（2 回）・次の worker・増分の base は verb が決める。記録の無い役割の再委任も 1 巡に数え、その直後の 1 回にだけ `--redelegated` を付ける。

| 手 | 行うこと |
|---|---|
| `judgment`・`runBy:"ai"`（`作業セッションのメインが手順書 … を読んで`） | PR を持つ作業セッションのメインが、名指された手順書を読んで自分で行う（是正は `implement-flow` の `reference/docs/coding.md`、品質ゲートは同 `finalize.md`、commit は skill `committing-and-opening-pr`）。`key=value` はその段で自分が使う値。手順書が止まって返すとする部分は人へ戻す。同じ作業ツリーに 2 主体が書かないよう、worker へ委任しない |
| `judgment`・`runBy:"ai"`（`<worker> へ委任する（ブリーフ: key=value …）`） | 名指された worker へ委任し、`key=value` をブリーフへそのまま載せる（下の「委任の手のブリーフ」） |
| `judgment`・`runBy:"human"` | 止まり、`instruction` と `why` を人へ渡す |

再レビューの 3 本は、是正 → 品質ゲート → commit → push を終えてから並走で委任し、R1 と同じ `gate artifacts` に通して、`--round` を 1 増やして `gate verdict` を引き直す。結果ファイルは巡ごとに追記させる。

**委任の手のブリーフ**:

- どちらで回す回も、base・今回の head の完全 sha（push の後の `rev-parse HEAD`）・作業ツリー・結果ファイル・検出器記録ファイルの絶対パスを載せる（`stage=R1b` を除く）。`入力不足: <入力名>` が返ったら、足して委任し直す。
- `resume=true`: R1 の agent ID へ `SendMessage` で再開する。再開できない回は R1 と同じブリーフ（テスト実走の授権の行と付随する値を含む）で新規委任する。どちらで回したかを結果ファイルに 1 行残させる。
- `population-base=<sha>`: `gate population --base '<sha>' --incremental '<PR の base>'` の母集団にさせる（3b は `gate layers` にも同じ 2 つ）。
- `carry-important=verbatim`: 前巡の Important（場所・要旨）を逐語で渡し、解決したかを書かせる。指摘箇所は増分の外でも確かめさせる。
- `nit-candidates=merge`: コードレビュー結果ファイルの Nit 候補も同じブリーフで渡す。
- `stage=R1b`: 同じ `code-review-worker` の続きとして Nit を当てさせる（新規委任しない）。

### 当たった回だけ読む項

- **R1b の反映**: 作業セッションのメインが `finalize.md` で品質ゲートを通し、報告表がすべて `pass` / `skip(理由)` の回だけ commit して push する。`fail` があれば commit せず、当てた Nit を戻す。再レビューは起こさない。プラグインのソースなど、R1b の対象外の編集が混じった回は R1 へ戻す。それ以外の 3b の対象ファイル（規範のファイルなど）へ当てた Nit は、3b の判定を受けていない。段 1 で `review-worker` を委任する回は、報告表の所在を所見のコメントに残させる。
- **判定記録の 2 つの sha が違う回**（R1b で push した・R1 の後に別の push があった）: `pr record-verdict` に `--worktree '<自分の作業ツリーの絶対パス>'` と `--nit-files '<パス>' …`（`nit-direct-fix` が列挙した対象ファイル）を渡す。各パスは、リポ相対・英数字と `.` `_` `/` `-` `[` `]` `(` `)` だけ・`-` と `/` で始めない・`..` の区切りと空の区間を含まないことを確かめ、単一引用符で囲む。1 つでも満たさなければ両方とも渡さない。verb は、2 つの sha の間に merge が無く、差分のファイルが対象に収まる回だけ PR の head を記録し、それ以外は `merge` が人の手になる。見るのはファイルの集合だけなので、同じファイルの中に Nit 以外の変更が無いことは自分で確かめる。
- **ループ上限で打ち切る回**（`when` が `round=` で始まる手）: 収束の記録行を書き、段 1・段 2 まで進めて `NEEDS_REVISION` を記録する（手前で終えない。merge を止めるのはこの記録である）。`guided` は、現状の指摘と `.shirokuma/tmp/code-review-<issue#>.md` の絶対パスを示して人の判断を待つ（受け入れて進めるなら段 1 から、修正を続けるなら作業セッションの是正から）。自律の回は、未収束・merge 不可を報告してこの進行を終える。
- **人が起点の入口**（段 3 の停止で人が差し戻した回）: 判定が PASS でも、人の指摘を Important と同じに扱い、逐語で PR を持つ作業セッションへ返して同じ連鎖を回す。この巡は上限に数えない。
- **3b 第 2 軸の人ゲート**（`when` が `weakening-diff=` で始まる手）: 修正推奨・ループ回数・確認モードによらず止まる。人が判断してから是正を続ける（先に進めると、次の巡は増分しか見ないのでこのゲートが消える）。
- **base を取り込んだ後の増分再レビュー**（PASS の記録が head の移動で失効し、`pr checks` が本 skill の起動を案内した回を含む）: 3 本のブリーフに `population-base=<前回 head sha>` を渡す。母集団は worker に `--incremental` で取らせ、メインが git で組み立てて写さない。衝突なしで自動 merge された行どうしの意味の干渉は、この母集団では見えない（`shirokuma-flow gate limits --sub population` の P7）。
