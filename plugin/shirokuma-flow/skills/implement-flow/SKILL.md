---
name: implement-flow
description: Working フェーズを統括し、ToDo の Issue を実装して PR を作りレビュー人ゲートまで進める（課題の作業は作業セッションで回し、管理セッションは作業セッションを開いて渡す）。Use when Issue を実装するとき、PR を作るとき、Working フェーズを進めるとき。
model: opus
---

# implement-flow（Working フェーズ）

## 起動直後

追跡ツリーの外の作業用ディレクトリ（無ければ `mktemp -d` で作る）を使い（パスはコマンド行で単一引用符で囲む）、別の Bash 呼び出しで `shirokuma-flow rules inject --scope orchestrator --rules trust-boundary,measurement-claims,completion-report-style,permission-boundary,gh-to-verb-map,rule-evolution,orchestration-discipline,next-routing-contract,status-policy,branch-workflow > <作業用ディレクトリ>/rules-inject-implement-flow.txt` を実行する。そのファイルを Read で末尾まで読み、`<rule-file>` 要素を本タスクの規範として読む。1 回で読めない大きさなら offset / limit で分けて続きを読み、`head` などで切って先へ進まない。Bash の結果に残る stderr のヘッダ行 `emitted=<件数>/…` の件数だけ `<rule-file>` を読んだことを確かめる。`<rule-file>` の外（ヘッダ行）に規範は載らない。

**参照する規範**

- `commit-style`: commit する
- `github-writing-style`: Issue / PR の本文かコメントを書く
- `publication-hygiene`: 差分が配布物・外部へ公開するファイルに触れる
- `concept-gap-to-adr`: `next` が ADR 候補に関わる reason を返す／設計本文の決定表に「横断→ADR」の行がある
- `html-report-criteria`: 「確認ビュー（4d-3）」節で、人へ出す成果物（実装サマリー等）を返す
- `confirmation-style`: 人へ確認・報告を出す（AskUserQuestion を含む）／確認モードの解決値を委任ブリーフへ書く
- `delegation-and-checks`: 作業セッションのメインが実装の段で拡張併用を判定するとき
- `workflow-reconcile`: base が `epic/*` の PR を merge する
- `pages-preview-infra`: 差分が `.shirokuma/pages` の gitlink を動かす

参照集合（常時は注入しない。契機に当たったら `<rule-index>` の `file` から Read する）。

## このフェーズ

- **目的**: ToDo の Issue（計画を飛ばした課題は In progress）を実装し、PR を作って、レビューの判定まで運ぶ。
- **完了**: PR が 1 本あり、`review-flow` を起動した（コード差分を持たないサブは `done` で終端した）。

課題の作業は作業セッションで回す。入口は起動したセッションで分かれる。

- **管理セッション**（主リポで開いたセッション）: 課題の作業をせず、[reference/docs/issue-run.md](reference/docs/issue-run.md)「作業セッションで回す回」を渡す前に必ず Read して、作業セッションを開いて渡し、締めの報告を受けて merge へ進める。ファイルの編集・commit・PR 作成・本文の記録は行わない（[[orchestration-discipline]] C16）。
- **作業セッション**（skill `issue-run-flow` を起動したセッション）: 段の順と手順書は同 skill の `reference/procedure.md` が持つ。本ファイルは、そこから名指された節だけを読む。

段を誰が担うかの一覧は `autonomous-flow` の `reference/criteria/phase-skill-map.md` の表 3。状態遷移は `flow` CLI verb だけで行う（Projects v2 を読み書きできるトークンが要る）。

## routing

`shirokuma-flow next <n>` を引く（確認モードの回は `--guided` を付ける）。手順の正本は規範 `next-routing-contract`。

| verdict | 次手 |
|---|---|
| `working`（上から順に当てる） | ① `descendTo` がある → `nextActions` の `next <descendTo>` を打ち、降りた先の verdict でこの表を引き直す<br>② reason が `sub_started` → 管理セッションは作業セッションへ渡す。作業セッションは [reference/docs/recovery.md](reference/docs/recovery.md)「実装サブを In progress から再開する」から再開する（`begin` は打たない）<br>③ reason が `sub_ready` / `design_skipped_not_needed` / `plan_skipped_not_needed` / `no_sub_child` → 管理セッションは作業セッションへ渡す。作業セッションは下の「段の順序」へ入る<br>④ それ以外 → 停止して報告する |
| `gated` | `nextActions` が指す `submit` / `approve` を打つ。AI が本文を書いた課題本体の `submit` は、skill `analyze-issue` の分析を通した後に打つ。確認モードの回は人の `approve` を待って止まり、確認対象の所在と、確認後に打つ verb（`nextActions[].runBy:"human"` の要素）を添える |
| `designing` / `preparing` | 対応フェーズの skill へ渡す（本 skill は着手しない） |
| `select_child` / `all_children_done` / `leaf` / `reclassify` | `nextActions` に従う |
| `done` | 終わっていることを報告する（戻すかは人が決める）。`nextActions` に要素があれば規範 `next-routing-contract` 手順 3 のとおり辿る |

①②で降りた回は、以後の `<n>`（`status`・`begin`・`branch name`・`Closes`・`done`）をすべて降りた先のサブの番号にする。

`gated` が見るのは対象 Issue 自身の Status だけで、関連する ADR 候補が確定したかは見ない。それは「段の順序」1 の入口の確かめが持つ。

## 段の順序

1. **状態確認**: `shirokuma-flow status <n>` を引く。routing ③ で入った回に `ToDo` でなければ中断する。ただし reason が `plan_skipped_not_needed` で `In progress` の回は続ける（設計の承認で着手済みになっている）。
   - **入口の確かめ（決定の段の直後に計画レビューが無い回）**: 決定の段が計画の回（設計を経ない課題）と、決定の段が設計で計画を飛ばした回（reason が `plan_skipped_not_needed`）に行う。設計の後に計画がある回は計画レビューが確かめる。
     - 決定の段が起こした ADR 候補の確定と、確定後の追従・glossary・`domain/` の更新を入れた PR の既定ブランチへの取り込みを確かめる（順序の正本は [[concept-gap-to-adr]] 手順 5）。時点は `ToDo` の回は `begin` の前、`In progress` の回は実装の前。済んでいないものにこの作業が依存するなら、そこで止まり（`begin` もしない）、理由を報告する。他の課題は止めない。
     - 計画を飛ばした回は、設計本文の「計画要否」が `NOT_NEEDED` であることも確かめる。`NEEDED` の回と節が無い回は進まずに止まり、`design-flow` の「段の順序」5b へ回す（契約コメントは本 skill では書かない）。
   - **統合ブランチ配下のサブ**: ADR 候補の PR が既定ブランチへ入った後か、統合ブランチの遅れでサブの作業か検査が進まない回は、サブ PR を作る前に、統合ブランチへ既定ブランチを取り込む（手順は skill `issue-run-flow` の `reference/integration-branch.md`）。
   - **実装の途中で起こした ADR 候補**: 確定と PR の取り込みを、実装 PR のコードレビューより前に済ませる（手順は同 skill の `reference/adr-candidate.md`）。
2. **着手**: 許可遷移に `begin` がある回だけ `shirokuma-flow begin <n>` を打つ。`plan_skipped_not_needed` で着手済みの回は打たない（`begin` が付ける担当者〔config `project.assignee`〕が付かないので、要る導入先では人が付ける）。
3. **実装**: `reference/docs/coding.md`。計画を飛ばした課題では、設計本文の「受け入れ基準」節を満たすべき基準とする。mainline（config `project.defaultBranch ?? "main"`）の上では実装しない（PR による人ゲートを迂回するため）。
   - **並行実装時の作業ツリー分離**: 複数のサブは、サブごとに別の作業セッションで回す（並列の条件は規範 `orchestration-discipline` C14）。注記（分離ツリーで走る検査の射程）: `git worktree add` では submodule は展開されない。そのツリーでは submodule 配下を読む検査が黙って skip され、終了コードにも出ない（fail-open）ので、得た緑をそれらの検査まで含む緑と読まない。作業セッションのツリーは `shirokuma-flow pages expand` で展開する。作業セッションの外で用意した分離ツリーは下の「分離ツリーへの submodule の展開」。
4. **品質ゲート**: `reference/docs/finalize.md` と `reference/docs/quality-gate.md`。
5. **コミット & PR**: skill `committing-and-opening-pr`。
6. **レビューへ**: PR を作ったら、応答を終える前に、同じ応答の中で `review-flow` を PR 番号を引数に Skill として起動する（作業セッションでは、skill `issue-run-flow` の `reference/procedure.md` の表の「PR のレビュー」の段へ、そのまま続ける。ここで止まると判定記録の無い PR が残る。`submit` は判定に関わらず通るので、PR が `Review` に居ることは PASS を意味しない）。本 skill が解決した確認モードの値を 1 行で中継する。autopilot の明示は引き継がない（merge は不可逆で、起動時の包括委任だけでは打てない。`autonomous-flow` の `reference/criteria/irreversible-operations.md`「マージの安全装置」節）。
7. **merge の判定**（管理セッション）: 誰が打つかの正本は [[branch-workflow]]「自律境界」。既定は人ゲートで、config に事前授権の記録がある範囲でだけ AI が打ち、射程を読み取れない回は人ゲートへ倒す。手前に動作確認の段が挟まる（`review-flow` 5-1）。
   - **7a. reconcile --fix**: base が mainline の統合 PR が merge された直後に、`shirokuma-flow reconcile <親課題番号> --fix` を必ず打つ。base が `epic/*` のサブ PR の merge では打たない（[[workflow-reconcile]]）。
8. **クローズ提案**（7a の後だけ）: `shirokuma-flow closure-suggest <統合で閉じた Plan 等の子孫番号>` を打つ。`candidates` が空なら何も言わずに終わる。`whyNotAutoClosed` が `continuous`（EPIC / Research）の候補は、`shirokuma-flow next <番号>` を引いて `autonomous-flow` の `reference/criteria/irreversible-operations.md`「継続型の `done`」節に従う。ほかの候補は `whyNotAutoClosed`・残件・`recommendedAction` を要約して人へ閉じるかを提案し、包括委任の下でも自分では `done` / close しない（非完了で閉じた子を持つ親は、差し替えの子を作る余地を人の判断に残すため）。提案を HTML にする回は `explainer-worker` へモード「提案」と明示して委任する。

## 確認ビュー（4d-3）

**4d-3. 実装サマリー HTML 化判定**: 作るのは人の指示がある回だけで、変更の量やファイル数では決めない。発火条件・記録行の欄 id（`confirmation-view-record`）と値域・担い手の正本は [[html-report-criteria]]。

- 作らない回も含めて、記録行を PR 本文の BLUF に書く（この段では PR がまだ無いので、作業セッションのメインが PR を作るときの本文に書く）。
- 作る回は、確定した実装サマリーを入力に `explainer-worker` へ委任し（ブリーフに `人の指示: 確認ビューを作る` の 1 行と、skill `writing-html-explainer` の SKILL.md の絶対パスを書く）、返ったリポジトリ内パス（`.shirokuma/pages/<カテゴリ>/<スラッグ>/index.html`）を同じ BLUF に添える（URL も書いてよい構成は規範 `pages-preview-infra`）。

## PR を伴わないサブの終端（コード差分ゼロ）

成果物が GitHub 上のアイテムだけのサブ（ADR / 決定の起票・Issue 化・調査など）は、段 1〜2 と成果物の作成まで進めたら `shirokuma-flow done <サブ番号>` で終端する（段 3〜7 に乗らない）。

- `done` は親の Done カスケードを自分で発火するので、後に `reconcile --fix` を打たない。発火したか抑制されたかは `sideEffects` で確かめる。
- 統合ブランチの運用中は、統合 PR を先に立ててから `done` する。カスケードは「親に open な closing PR が残っているか」で抑制されるので、統合 PR が無いと、コードが統合ブランチ止まりのまま親が閉じうる。抑制されたカスケードは段 7a で再発火する。

## 分離ツリーへの submodule の展開（作業セッションの外で `git worktree add` した回）

検査用の隔離ツリーなどで、submodule 配下を読む検査の skip を閉じるときだけ行う。作業セッションのツリーには使わない（共有の checkout を対象にした git は実行環境が拒む。`pages expand` を使う）。

- ネットワーク取得をしない（`git submodule update` / `clone` / `fetch` を使わない）。展開は `git -C "<submodule の絶対パス>" worktree add --detach -- "<分離ツリーの絶対パス>/<submodule パス>" "<SHA>"` だけで行う。
- 差し込む値は先に確かめる。二重引用符は `$(…)` やバッククォートの展開を止めないので、引用で無害にできると読まない。満たさない値は載せず、その submodule を未展開として申告する。
  - `<SHA>`: 分離ツリーの `git -C "<分離ツリーの絶対パス>" ls-files -s -- "<submodule パス>"` から読んだ gitlink の値で、空でなく 16 進数字だけ。
  - `<分離ツリーの絶対パス>`: 自分が用意したツリーで、`shirokuma-flow gate vocab` の `isolatedTreeRootAllowlist` を満たす。
  - `<submodule パス>`: 同じ出力の `isolatedTreeSubmodulesAllowlist` を満たす。
- 人の作業ツリーで submodule が展開済みでない回・その SHA が無い（`add` が非 0）回は、展開せず未展開として申告する。
- 撤去は `git -C "<submodule の絶対パス>" worktree remove --force -- "<分離ツリーの絶対パス>/<submodule パス>"` を、親の分離ツリーより先に打つ（逆順だと登録が孤立する）。対象は自分が作ったものに限る。
- 展開した pages に出た変更は、そのツリーで作業する担い手が、そのツリーを cwd にして `shirokuma-flow pages push` で記録する。人の作業ツリーの pages の checkout は動かさない。

判定 JSON の `build` ブロック（`sourceMatch` / `dirty` / `degraded`・欠落した回の読み方を含む）の読み方は `shirokuma-flow gate limits --sub limits` の `H19` が正本（ここに写さない）。`stale` を名乗った回・`build` ブロックそのものが無い回は、その判定を現ソースの値として読まない。`stale` と `build.dirty: true` が同時に立つ回は、その判定を根拠に使わない。`build.dirty: null`（焼いていない）は、再現性の担保が無い側として `build.dirty: true` と同じに読む。

## 停止境界

`ok:false` の回・`verdict` が上の表に無い回・`nextActions` に `runBy:"human"` が現れた回・`quality.localVerifyCommand` が base 側と同一と確かめられない回・入口の確かめで止まる回・PR 作成後の merge。境界の定義は注入される規範の自律境界節が正本。締めの報告で人に出す項目は [[orchestration-discipline]] C13 に従う。

レビュー層 3 本（`security-review-worker` / `code-review-worker` / `asset-safety-review-worker`）は、PR 作成後の `review-flow` の R1 が委任する。本フェーズでは走らせない（同じ差分を 2 回精読しないため）。

## リファレンスドキュメント

| ドキュメント | 内容 | 読むタイミング |
|------------|------|--------------|
| [reference/docs/issue-run.md](reference/docs/issue-run.md) | 管理セッションの手順（作業セッションを開く・渡す・見守る・受け取る） | 管理セッションで起動した回の渡す前 |
| [reference/docs/coding.md](reference/docs/coding.md) | 実装の手順 | 段 3 の前・是正の巡の前 |
| [reference/docs/tdd.md](reference/docs/tdd.md) | TDD の刻み方・`@testdoc`・変異の申告表 | テストを足す・変える回 |
| [reference/docs/test-layers.md](reference/docs/test-layers.md) | テストの 3 層・導入先の宣言・統合の層の記録 | テストを足す・変える回、DB の決まりに触れる回 |
| [reference/docs/finalize.md](reference/docs/finalize.md) | 品質ゲートの各段 | 段 4 の前 |
| [reference/docs/quality-gate.md](reference/docs/quality-gate.md) | 報告表の自己検査と実装サマリーの記録行 | 段 4 の前 |
| [reference/docs/recovery.md](reference/docs/recovery.md) | 中断した段の見つけ方 | 中断からの再開時 |
