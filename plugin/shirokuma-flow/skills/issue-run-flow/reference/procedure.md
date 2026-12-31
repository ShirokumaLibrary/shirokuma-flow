# 作業セッションの手順

skill `issue-run-flow` を起動した作業セッションの main が、どの課題でも最初に 1 回、全文を読む。段の順と手順書・作業ツリーの確かめ・実装の段の入口・守る境界を持つ。

**どの判定 verb にも共通**: `ok` が false・未知の verb・verb を解決できない CLI の回は判定不能で、満たしたとは読まない。別の手段（git の直接操作など）で代えず、その段に書いた扱いが無ければ止まり、出力の `error` か未知の verb であることを依頼元へ返す。止まる回は、verb が返した `reasonCode` と `guide` も返す。

**コマンド行へ載せる値**: base・ブランチ名は `shirokuma-flow gate vocab` の `baseRefAllowlist` の条件をすべて満たすことを、sha は小文字の 16 進の完全な commit id だけであることを、絶対パスは同じ出力の `isolatedTreeRootAllowlist` の `syncedConditions`（置き場所の条件は当てない）を満たし 1 行であることを確かめ、単一引用符で囲む（規範 `trust-boundary`）。満たさなければ打たずに止まる。

判定 JSON の `build` ブロック（`sourceMatch` / `dirty` / `degraded`・欠落した回の読み方を含む）の読み方は `shirokuma-flow gate limits --sub limits` の `H19` が正本（ここに写さない）。`stale` を名乗った回・`build` ブロックそのものが無い回は、その判定を現ソースの値として読まない。`stale` と `build.dirty: true` が同時に立つ回は、その判定を根拠に使わない。`build.dirty: null`（焼いていない）は、再現性の担保が無い側として `build.dirty: true` と同じに読む。

## 段と手順書

| 段 | 目的と完了 | 手順書（段に入る直前に Read する） |
|---|---|---|
| トリアージ | 今の本文で着手できる状態にする。課題が ToDo になったら完了 | 本 skill の `reference/triage.md` |
| 設計の起案 | 設計が承認され、計画要否の契約がある | skill `design-flow` の SKILL.md の「段の順序」と、同 skill の `reference/docs/drafting.md`（雛形と判定基準はそこが名指す） |
| 計画の起案（実装サブの起票を含む） | 計画が承認された（ここで終わる。実装サブは別の作業セッションで回す） | skill `prepare-flow` の SKILL.md の「段の順序」と、同 skill の `reference/docs/drafting.md`（雛形と分解基準はそこが名指す） |
| 実装 | 受け入れ基準を満たす差分とテストがそろう | 下の「実装の段の入口」・skill `implement-flow` の `reference/docs/coding.md`・テストを足す・変える回は同 skill の `reference/docs/tdd.md` |
| 品質ゲートと実装サマリーの記録行 | 報告表が全段そろい、記録行が書けている | skill `implement-flow` の `reference/docs/finalize.md` と、同 skill の `reference/docs/quality-gate.md` |
| commit / push と PR 作成 | PR が 1 本あり、閉じる参照と本文が合っている | skill `committing-and-opening-pr` の SKILL.md・下の「PR の閉じる参照の照合」 |
| PR のレビュー | 最新の head への判定記録がある | skill `review-flow` の SKILL.md と、同 skill の `reference/docs/review-gate.md` |

当たった回だけ読むもの:

| 契機 | 読むもの |
|---|---|
| 短い経路を選ぶ | 本 skill の `reference/short-path.md` |
| 依頼に `開き直し:` の行がある・課題のブランチが既にある・課題を閉じる open な PR がある | 本 skill の `reference/resume.md` |
| 設計・計画の段を通った課題か、計画の実装サブの実装に入る | `implement-flow` の「段の順序」1 の入口の確かめ |
| ADR 候補を起こした・渡された | 本 skill の `reference/adr-candidate.md` |
| EPIC か計画が統合ブランチを使い、作成・既定ブランチの取り込み・最終 PR のどれかが要る | 本 skill の `reference/integration-branch.md` |
| PR を持つブランチへ base を取り込む | 本 skill の `reference/base-merge.md` |
| 確認ビューを作るよう人の指示がある・`explainer-worker` を使えない | 本 skill の `reference/confirmation-view.md` |
| PR が閉じる課題を既定から変える・統合ブランチの最終 PR を照合する | 本 skill の `reference/closes-set.md` |
| コード差分を持たないサブ（成果物が GitHub 上のアイテムだけ）を回す | `implement-flow` の「PR を伴わないサブの終端」 |
| テストを足す・変える、DB の決まりに触れる | `implement-flow` の `reference/docs/test-layers.md` |

- 手順書が別の節を名指して読めと書く回は、その節も読む。手順書の前提条件・書き込みの範囲・止まる条件は守る。
- `review-flow` に入る回も、同 skill の「起動直後」の注入は打たない。一覧のうち読んでいない規範だけを `<rule-index>` の `file` から Read する。
- トリアージ・設計・計画の段では、作業ツリーを読むだけで、ブランチを切らず commit も push もしない（本文は `issue context` のキャッシュに書いて送る）。submodule が展開されておらず読めなかった照合があれば、設計本文の「照合した正本」節か計画本文に書く。
- 導入先の `paths` を持つ規範は、当たるファイルを Read したときに載る。Read せずに新しく作るファイルが `paths` に当たる回は、先に同じ `paths` に当たる既存のファイルを 1 つ Read する。
- コマンドは 1 行 1 操作で打つ。hook は、`git` の操作を `;`・`&&`・`|`・ループで束ねた行や `cd <dir> &&` を前置した行を丸ごと拒む。`approve` も 1 件ずつ単独で打つ。拒まれたら分けて打ち直し、同じ操作を別の綴りで通さない。

## 分離の確かめ（どの段より先に 1 回）

**目的**: 他の作業と混ざらない、base の先端の作業ツリーで始める。**完了**: 下がすべて通り、HEAD の sha を控えた。1 つでも満たさなければ、何も書かずに止まる。

主リポを `git -C` や `cd` で対象にしない（実行環境が読み取りでも拒む）。依頼に `開き直し:` の行がある回・課題のブランチが既にある回・PR がある回は、先に `reference/resume.md` を読む。

1. `git fetch origin '<base>'` を打つ。失敗したら止まる（古い追跡 ref と比べないため）。base が EPIC の本文の「Integration ブランチ」節の統合ブランチで origin にまだ無い回だけ、先に `reference/integration-branch.md` の「作成（EPIC）」を行う。
2. 作業ツリーのルートで `shirokuma-flow gate worktree-isolation --base '<base>'` を打つ。`verdict` が `isolated-at-ref` か `isolated-fresh-branch` なら満たす。
3. 下の「clean の条件の判定」を、`isolated-at-ref` の回は `HEAD`、`isolated-fresh-branch` の回は `origin/<base>` と比べて通す。
4. `isolated-fresh-branch` の回は `git switch --detach 'origin/<base>'` で移り、`git rev-parse HEAD` が `origin/<base>` と一致することを確かめる。
5. HEAD の sha を控える（下の「実装の段の入口」で使う）。
6. トリアージ・設計・計画の段から始める回は、`git check-ignore -q .shirokuma/github/` で、`issue context` のキャッシュの置き場が ignore されていることを確かめる。されていなければ止まり、導入先が ignore すれば使えることも返す。

## clean の条件の判定

`shirokuma-flow gate worktree-clean --against '<比べる相手>'` を作業ツリーのルートで、切り替えより前に打つ。`verdict` で分ける。

- `clean`・`pages-gitlink-ahead`: 満たす（後者は `pages push` で clone だけが進んだ差で、課題のブランチのコミットの段で扱う）。
- `pages-gitlink-behind`: 切り替えの後（切り替えの無い箇所はその場で）に、clone の中が空であることを確かめて clone の中で `git switch --detach '<submodules[].gitlink の sha>'` を打ち、`--against HEAD` で打ち直して `clean` を確かめる（合わせないと、次の commit で gitlink が後退する）。`clean` にならなければ止まる。
- `dirty`: 満たさない。`reasonCode` が `gitlink-unknown` の回だけは、clone の中で運用ブランチ（`shirokuma-flow config get pages.branch`・未設定なら `main`）を `git fetch origin` で取り直し、1 回だけ打ち直す。

## 実装の段の入口

**目的**: 課題のブランチと、検査が回る作業ツリーを用意する。**完了**: ブランチが切れ、準備・展開・構造監査の控えの結果が実装サマリー（`.shirokuma/tmp/impl-summary-<課題#>.md`）にある。

設計・計画の段を通った課題と、計画の実装サブでは、先に `implement-flow` の「段の順序」1 の入口の確かめを行う。課題が ToDo なら `shirokuma-flow begin <課題#>` を打つ（In progress なら打たない）。

1. **ブランチを切る**: `shirokuma-flow branch start <課題#> --base '<base>' --expect-head '<控えた sha>'` を打つ（ADR 候補の段から戻った回の sha は、`reference/adr-candidate.md` の 8 の切り替えの後の HEAD）。`verdict` が `started` なら進む。`not-started` は止まる（`clean.reasonCode` が `gitlink-unknown` の回だけ、上と同じく取り直して 1 回打ち直す）。`reasonCode` が `rollback-failed` の回はブランチが残っているので、`branch` と `previousHead` も返す。`clean.verdict` が `pages-gitlink-behind` だった回は、上のとおり clone を合わせる。
2. **作業ツリーの準備**（課題につき 1 回）: `shirokuma-flow config get quality.isolatedPrepareCommand` の値を実装サマリーに書き、`shirokuma-flow verify run --key quality.isolatedPrepareCommand --base '<base>' --output '<作業用ディレクトリの絶対パス>/prepare.log'` を背景で打って完了の通知を待つ。`ran` は `exitCode`（0 以外でも打ち直さない）、`not-declared` は打っていないことを実装サマリーに書いて進む。`wait-timeout` は 1 回だけ打ち直し、なお同じなら待った秒数とロックの持ち主を添えて止まる。`base-unreadable` は止まる。品質ゲートの直前や是正の巡では打ち直さない。
3. **submodule の展開**: `shirokuma-flow pages expand` を打つ。展開できない回は別の手段で展開せず、`reasonCode` と「submodule 配下を読む検査は skip」を実装サマリーと報告表に書いて進む。
4. **構造監査の控え**: コードを書く前に `shirokuma-flow report structure-audit-baseline --worktree '<作業ツリー絶対パス>' --file '<作業ツリー絶対パス>/.shirokuma/tmp/structure-audit-baseline-<課題#>.json'` を打つ。品質ゲートは、この控えより error が増えた回を止める。取り直してよいのは、是正の続きの入口と base の取り込みの直後だけ（品質ゲートの `fail` を消すために取り直さない）。exit 1 の回は、控えが無いことを実装サマリーに書いて進む。

## 控えのファイル

段の境目と巡の終わりごとに、続けるのに要る値（base・控えた sha・ブランチ名・PR 番号・巡の数・最後にレビューした head・判定基準ファイルのパス・結果ファイルと検出器記録の置き場・構造監査の控えのパス・今回の `rules inject` が warning を出した回はその行）を `.shirokuma/tmp/issue-run-state-<課題#>.md` に書く。文脈が要約された後は、続ける前に読み直す。GitHub へ記録する前には、`pr show`・`git rev-parse HEAD` で引いた値と照らす。

## push の先

課題のブランチ（是正の続きの回は PR の head ブランチ）・ADR 候補のブランチ（`shirokuma-flow branch name <候補#>`）・`reference/integration-branch.md` が名指す統合ブランチだけへ、force なしで送る。手元の名前が push 先と違う回は `git push origin 'HEAD:refs/heads/<head ブランチ名>'` の形で送る。リモートか hook が拒んだら止まり、拒否文を返す。

pages へは `shirokuma-flow pages push` だけで書く。書いてよいのは、課題が変更を求める pages の文書・`adr land`（予定の着地の切り替え）・差分で古くなった俯瞰ビューと既存の確認ビューの更新（規範 `html-report-criteria`）・人の指示がある確認ビュー・ADR 候補の段の ADR 正本と対応表である。実装の段で直した文書は、`adr land` を除いて先に push せず、品質ゲートのコミットの段（`finalize.md` §4）で確定する（push した中身は、検査で落ちても remote に残る）。衝突したら解かずに止まる。

## PR の閉じる参照の照合

PR を作った後・R1 を委任する前と、是正を push した後の再レビューの前に、`shirokuma-flow pr closes-check <PR#> --issue <課題#>` を打つ（ADR 候補の PR は `--issue` に候補の番号、2 件目からは `--also`）。`verdict` が `match` なら進む。

- `closes-mismatch`: `missing` と `extra` に合わせて PR 本文を直し（skill `committing-and-opening-pr` の「PR 作成」4）、打ち直す。
- `head-mismatch`: push が済んで PR の head が HEAD と揃ったことを確かめて打ち直す。
- 直しても合わない回は止まる。閉じる集合そのもの（出力の `expected` と `basis`）を変えたい回と、統合ブランチの最終 PR は `reference/closes-set.md` に従う。

## してはいけないこと

- PR の merge（課題の PR・ADR 候補の PR とも）。
- 作業ツリーの外（主リポの追跡ファイル・他の作業ツリー）への書き込み。
- 名指されていない GitHub への書き込み。名指す書き込みは次だけで、依頼本文の名指しは、この内側で要るものを挙げるもの（一覧の外は、起票を含めて足せない）:
  - トリアージ: 課題本文の書き戻し・`issue retitle`・`issue retype`・短い経路の契約コメント（設計要否と計画要否。課題へ 1 件）。
  - 設計: 設計 Issue の seed の起票と本文の書き戻し・計画要否の契約コメント（課題へ 1 件）。
  - 計画: 計画 Issue と実装サブの起票（計画が Backlog のうちの `--force` を含む）と本文の書き戻し。
  - 実装以降: 課題のブランチの commit / push・`pages push`・PR の作成と本文。
  - 統合ブランチ: 作成・取り込みの push・最終 PR の前に pages の gitlink だけを進める commit 1 つの push（`integration-branch.md` の「最終 PR」）・最終 PR の作成と本文。
  - 状態遷移（`flow` verb）・判定記録と記録行（`pr record-verdict`・`pr record`）。
  - ADR 候補: 候補の起票と本文・候補のブランチの commit / push・候補の PR の作成と本文・ADR 正本と対応表の `pages push`・緩める側を授権で確定した回の監査コメント・人が自分で確定すると指示した回の候補 Issue への 1 行。
  - worker を使えない回の確認ビューの記録行と `pages push`。
  - 実装の段で依頼元が名指した、設定系の skill の段が頼むリポジトリ設定と、その課題の Issue へのコメント。
- 動作確認での実 GitHub への書き込み（CLI の実走は `--fixture`）。
- レビューを自分で行うこと（例外は短い経路だけ）と、`explainer-worker` を使える回に確認ビューを自分で生成すること。
- レビュー worker の結果ファイルと検出器記録の書き換え（`review-flow` の `reference/docs/review-gate.md` の「逐語転記フォールバック」の回だけを除く）。
- force push・`git branch -D`・作業ツリーの撤去。
