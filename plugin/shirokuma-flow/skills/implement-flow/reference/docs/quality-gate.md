# 品質ゲートの自己検査と実装サマリー

品質ゲートの各段（`finalize.md`）を通す本人が、続けて行う手順。

- **目的**: 報告表がそろったことを自分で確かめ、PR 本文とレビューが読む実装サマリーを確定する。
- **完了**: 報告表が完全で、実装サマリーの記録行が `gate summary` を通り、確認ビューの要否が決まった。

レビュー層 3 本は PR 作成後の `review-flow` が委任する。この段では委任しない。

## gate の呼び方（4c / 4d に共通）

- 判定は JSON と exit code で返る。exit code は 0（所見なし）／ 2（完走・所見あり）／ 1（判定不能）。`complete: true` が、検査が最後まで届いた印。
- **判定不能を pass に読まない**: `complete` が無い回・`ok: false` の回・verb を解決できない回は判定不能で、「指摘 0 件」ではない。その段の pass を前提にする分岐へ進まない。記録行は書くが、値域内の近い値へ丸めない（測れなかった回が良性の回と同じ見た目になる）。値域に判定不能を表す値があればそれを、無ければ `判定不能（<理由>）` を書き、直下の字下げ行に理由を残す。
- 欄名・値域は `shirokuma-flow gate vocab`（`--profile` / `--field`）、検査の限界は `shirokuma-flow gate limits --sub <サブコマンド>` で引く。記憶で書かない。
- 判定 JSON の `build` ブロック（`sourceMatch` / `dirty` / `degraded`・欠落した回の読み方を含む）の読み方は `shirokuma-flow gate limits --sub limits` の `H19` が正本（ここに写さない）。`stale` を名乗った回・`build` ブロックそのものが無い回は、その判定を現ソースの値として読まない。`stale` と `build.dirty: true` が同時に立つ回は、その判定を根拠に使わない。`build.dirty: null`（焼いていない）は、再現性の担保が無い側として `build.dirty: true` と同じに読む。

- **検査の呼称**: 検査した主体で決まり、使った道具では決まらない。作った本人と別の主体が検査した段（R1）は「機械検証」、本人が自分の出力を検査する段（4c・4d-2）は「自己検査」、誰も検査しない転記や字下げ行は「自己申告」と書く。`gate` を呼んだだけで「機械検証済み」と書かない。

### コマンド行へ値を差し込む前に検査する（`gate` を呼ぶ全段に共通・この経路の唯一の防御）

規範 `trust-boundary` の「コマンド行へ値を差し込む前に検査する」に従い、単一引用符で囲む。

| 値 | 条件 | 満たさない回（verb を引かない） |
|---|---|---|
| `--base` | `gate vocab` の `baseRefAllowlist` の条件（許可文字・`-` 始まり禁止・単一行）をすべて満たす | 4d-1 の記録行に判定不能を表す値を書く |
| パスに埋め込む `<issue#>` | `^[0-9]+$` | 4d-2 を行わず、パスが不正であることを表す値を書く |
| `--criteria` に渡すパス | `'` を含まない | `--criteria` を渡さずに引き、その段を判定不能として残す |

ほかの値（作業ツリーの絶対パスなど）も、載せる以上は同じ規範の対象である。

## 4c. finalize

`finalize.md` の全段を通した後、報告表を自分で検査する。

- **完全か**: `pending` 残り・`wait(理由)` 残り・SHA の欠落・名指した段名の行の不在のどれかがあれば不完全（定義は `orchestration-discipline` C6。`skip(理由)` は完了扱い）。残工程だけを通し直して完了まで運ぶ。`wait(理由)` の打ち直しは 1 回までで、なお残れば是正をせず、止まった理由を依頼元へ返す。
- **入力異常の検知**: `shirokuma-flow gate finalize --report '<報告表の絶対パス>'` を引く。この段では `--criteria` を渡さない。`anomaly.count` が 1 以上なら、`gate vocab --field finalize-input-anomaly` の接頭辞で始まる 1 行を実装サマリーに残す（件数とトークンだけを書き、段名の値は書かない）。止めずに先へ進む。
- **配布物 AI 安全性の記録行**（毎回書く）: `gate vocab --field asset-safety-record-line` の接頭辞で始まる 1 行を実装サマリーに残す。値は `row.verdict` から決める。
  - `not-run`（`criteria-unset`）で、3 本目のレビューを委任していない回（この段はいつもこれ）: 未委任を表す値。
  - `not-run`（`criteria-unset`）だが、委任したのに `--criteria` の値が上の検査に落ちた回: 判定不能として書く。verb の出力は前の行と同じなので、自分の状況で見分ける（未委任へ丸めない）。`stage-name-ambiguous`・`ok: false`・verb 未解決も判定不能。
  - `row-ok`: pass。`row-pending`: 不完全の経路へ。`row-badname`・`stage-name-unset`・`criteria-unreadable`: 検査未実施を表す値。
  - `row-absent`・`row-blank`: その段だけを、verb が判定基準ファイルから読んだ段名で 1 回通し直し、回復したかで値を選ぶ。なお欠けていれば、残して先へ進む。
  - レビュー worker が返す `**報告段名:**` は照合用の副本で、検査の入力にしない。照合の結果は直下の字下げ行（`  - 副本照合: 一致 / 不一致 / 欠落`）へ書く。

`row` の分岐は、`review-flow` の R1 の後に報告表を読み直す回にも使う。

## 4d. 実装サマリーの確定と HTML 化判定

- **4d-1. 記録行を書く**: 正本は、作業ツリーの `.shirokuma/tmp/impl-summary-<issue#>.md`（絶対パスで扱い、別のパスへ読み替えない。ディレクトリが無ければ作る）。`gate vocab --profile implement-4d-2` が返す `name`（接頭辞）と `placeholder` を並べて作り、値を次で埋める。
  - 接頭辞は装飾も含めて逐語で、行頭から書く。1 行には値だけを書き、詳細は直下の字下げ行へ書く。
  - **通したレーン**（`lane`）: 標準レーン。短い経路を選んだ回は短い経路の値、通した段を確定できない回は判定不能の値。
  - **変異の申告**（`mutation-claims-record`）: `shirokuma-flow gate mutation-claims --file '<実装サマリーの絶対パス>' --worktree '<作業ツリーの絶対パス>' --base '<base>'` を引く。`ok` は記入済み、`not-applicable` は対象なし、失敗値は不備、`ok: false`・verb 未解決は判定不能、短い経路の回は対象外（verb を引かない）を表す値を書く。失敗値の回は `failures[]` に従って表（`tdd.md` の「テストの変異の申告表」）を直し、1 回だけ引き直す。なお失敗なら要点を字下げ行に書いて先へ進む。是正の巡でも引く。
    - `no-test-files`（表の行を差分のテストと 1 件も突き合わせていない）の回は、`failures[].reason` が `not-in-diff` の行と、`in-diff-unrecognized` のうちテストでないファイル（製品のコードなど）を指す行だけを直すか消す（行が残らなければ節ごと消す）。ほかの行は CLI が突き合わせられないだけなので、失敗を消すために消さない。そうした行だけが残る回は、不備ではなく判定不能を表す値を書き、理由とファイルを字下げ行に書く。
  - **配布物変更の反映遅延**（`asset-change-delay`）: `shirokuma-flow gate asset-delay --worktree '<作業ツリーの絶対パス>' --base '<base>'` を引き、判定どおりの値を書く（主観で上書きしない）。`bad-base`・`base-unresolved` は判定不能の値にし、`unchanged` と読まない。PR 本文の注記を書くかは、この行だけで決まる。
- **4d-2. 記録行の検査**: `shirokuma-flow gate summary --file '<実装サマリーの絶対パス>'` を引き、`gate vocab --field record-line-check` の接頭辞で始まる 1 行を残す。
  - `rows[].verdict` が `no-row`・`blank`・`out-of-range` の行は、書き直して 1 回だけ引き直す。なお欠けていれば、その事実を記録行に残して先へ進む。
  - `clash`・`fileMissing` は書き直しでは直らないので引き直さず、それぞれを表す値を書く。
- **4d-3. HTML 化判定**: 確認ビューを作るよう人の指示がある回だけ、SKILL.md の「確認ビュー（4d-3）」節を読んで作る。無い回は、規範 `html-report-criteria` の確認ビューの記録行（欄 id `confirmation-view-record`・未生成を表す値）を、PR を作るときの本文に書く。
