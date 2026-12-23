---
name: requirements-flow
description: Requirements フェーズを独立に扱い、要件定義・仕様策定と ADR 候補の審議を行う。Use when 要件を定義するとき、仕様を策定するとき、ADR 候補を審議するとき。
model: opus
---

# requirements-flow（Requirements・独立フェーズ）

- **目的**: 要件・意思決定・仕様を、設計や実装の前に固める。要件と仕様は Status を操作しない。ADR は候補 Issue（IssueType `ADR`）の状態機械で扱い、確定した正本は config `adr.dir` のファイルになる。
- **始める条件**: 要件・仕様が決まっていないか、ADR 候補を審議する。`next` は `requirements` を返さないので、`next` を引かずに起動する。
- **完了**: 要件・仕様が Issue に記録され、起こした候補の番号と、次に渡す skill を報告した。

## 起動直後

追跡ツリーの外の作業用ディレクトリ（無ければ `mktemp -d` で作る）を使い（パスはコマンド行で単一引用符で囲む）、別の Bash 呼び出しで `shirokuma-flow rules inject --scope orchestrator --rules trust-boundary,measurement-claims,completion-report-style,permission-boundary,gh-to-verb-map,rule-evolution,orchestration-discipline,next-routing-contract,status-policy,concept-gap-to-adr > <作業用ディレクトリ>/rules-inject-requirements-flow.txt` を実行する。そのファイルを Read で末尾まで読み、`<rule-file>` 要素を本タスクの規範として読む。1 回で読めない大きさなら offset / limit で分けて続きを読み、`head` などで切って先へ進まない。Bash の結果に残る stderr のヘッダ行 `emitted=<件数>/…` の件数だけ `<rule-file>` を読んだことを確かめる。`<rule-file>` の外（ヘッダ行）に規範は載らない。

**参照する規範**

- `issuetype-hierarchy`: 派生課題を起票する・課題の IssueType か親を決める
- `docs-placement`: 「Why 調査の委任と調査記録」節で research-worker へ Why 調査を委任する
- `html-report-criteria`: 「確認ビュー」節で生成条件を判定する
- `confirmation-style`: 人へ確認・報告を出す（AskUserQuestion を含む）／確認モードの解決値を委任ブリーフへ書く
- `skill-authoring`: 委任先 worker の定義から宣言集合の値が取れない

参照集合（常時は注入しない。契機に当たったら `<rule-index>` の `file` から Read する）。

## routing

1. 要件・仕様の策定と ADR 候補の起案は `requirements-worker`、Why の調査は `research-worker` へ委任する。ブリーフには、委任先の worker scope の規範の要旨を書く（規範の注入が止められた回に、worker が従うもの）。ADR 候補の進み具合は `shirokuma-flow status <候補#>` で見る。
2. 要件・ADR の作業が一段落したら `shirokuma-flow next <n>` を引く（確認モードの回は `--guided` を付ける）。渡し先を決めるためだけに使う。返り値の扱いは注入される規範 `next-routing-contract` に従い、`verdict` は下の表で引く。

| verdict | 次手 |
|---|---|
| `gated` | `nextActions` が指す `submit` / `approve` を打つ。AI が本文を書いた課題本体の `submit` は、skill `analyze-issue` の分析を通した後に打つ（下の「ADR の状態遷移」の条件つき） |
| `designing` / `preparing` / `working` | `design-flow` / `prepare-flow` / `implement-flow` へ渡す |
| `select_child` / `all_children_done` / `leaf` / `reclassify` | `nextActions` に従う |
| `done` | 課題は Done（終端）。受け渡し先は無く、終わっていることを報告する（戻すかは人が決める）。`nextActions` に要素があれば辿る |

## Why 調査の委任と調査記録

ADR の Why 調査を `research-worker` へ委任する回は、結果を調査記録（置き場・書式の正本は [[docs-placement]] 第 3 節の「調査記録」）として残す。

1. 作業用ディレクトリ（追跡ツリーの外）を用意し、結果ファイルの絶対パスを決める（例: `<作業用ディレクトリ>/research-<slug>.md`）。`<slug>` は英小文字・数字・`-` だけで自分で作り、`-` で始めない（Issue の題など外部由来の文字列を使わない）。
2. ブリーフに次の 3 つを書く。
   - 結果ファイルの絶対パス（記録はこのパスに 1 本だけ書き、返り値は圧縮サマリーにする）。
   - 記録の書式: front matter `title`・`date`（`YYYY-MM-DD`）・`origin_issue`（ADR 候補の Issue 番号。無ければ `null`）・`sources`（参照した URL・パスの配列）・`trust: "untrusted"`、本文は問い・結論・根拠（出所つき）・限界。
   - 「記録は pages リポへ push されるので、pages リポの読み手に見せてよい内容だけを書く」。
3. 結果ファイルが在ることを確かめてから、置き場への写し・`pages push`・記録のパスのコメントを `requirements-worker` へ委任する（同 worker の定義の「管理セッションに残る書き込み」②）。ブリーフに、結果ファイルの絶対パス・置き場のパス `.shirokuma/pages/research/<YYYY-MM-DD>-<slug>.md`・ADR 候補 Issue の番号を渡す。メインは記録の本文を読まず、ファイルも pages も書かない。
4. worker が返した置き場のパス・push の結果の値・コメントの所在を確かめる。結果ファイルが無い回は写さず、記録が残っていないことを報告に書く。push の値が成功を表さない回は、記録が pages リポに届いていないことを報告に書く。

写す段は記録の内容を検査しない（内容の歯止めは `research-worker` の no-leak だけ）。

## ADR の状態遷移（打ち方）

ADR にするかは [reference/criteria/adr-triage.md](reference/criteria/adr-triage.md) で決め、候補 Issue（IssueType `ADR`・最上位）で起票する。本文は決定の枠で、Why の審議と却下の経緯は Issue コメントに積む。

要件の段で単独に起こした候補は、下の 1〜7 を管理セッションで打たず、候補の番号を作業セッションへ渡す（渡し方は skill `implement-flow` の `reference/docs/issue-run.md`「作業セッションで回す回」）。確定は ADR 正本・対応表・索引を作業ツリーに書き、管理セッションはそれを commit も PR もできない。作業セッションが整合のレビュー・確定・ADR 候補の PR とそのレビューまで行い、merge は管理セッションに残る。

1. `shirokuma-flow submit <候補#>` を打つ。確定の処理は `Review` からの `approve` でだけ走る（`Backlog` から `approve` すると、確定せずに `ToDo` へ進む）。
2. **確定の直前チェック**: 候補 Issue の title と本文の決定内容が整合しているかの判断は `review-worker` へ委任する（起草した本人の照合にしない・[[orchestration-discipline]] C16）。ブリーフには、判定基準のファイルは無く、見るのは title と本文の整合と、下の突き合わせの項の有無だけであることと、判定行の形（`**レビュー結果:** PASS` か `**レビュー結果:** NEEDS_REVISION`）を書く。worker は判定と不整合の箇所を候補 Issue へのコメント（`shirokuma-flow issue comment <候補#> -`）として自分で記録し、判定行の値とコメントの所在だけを返す。あわせて「着地の見込み」節に既存の正本との突き合わせの項（該当なしを含む）があるかも同じ委任で確かめさせ、有無を同じ記録と返事に含めさせる（中身の照合はこの段ではしない）。判定行が無い・値域外・不整合・突き合わせの項が無い回は確定せず、起草した書き手に title / 本文を直させ、もう一度委任する。
3. **確定する**: 打つ前に、停止境界（`autonomous-flow` の `reference/criteria/irreversible-operations.md`）§1 の内容検査を必ず行う（授権があっても省かない）。形は候補本文の宣言欄で決まり、打ち手は `shirokuma-flow next <候補#>` の `runBy` に従う。
   - 「緩めない」側の候補は `shirokuma-flow approve <候補#>` で確定する（既定で AI が打つ）。これが ADR 正本ファイルの書き出し・索引の再生成・確定コメントまで行う。素の `adr publish <候補#>` の直打ちは既定で人専有で、`next` がその要素を `runBy:"ai"` で返した回だけ AI も打てる。
   - 「緩める」側の候補は `shirokuma-flow adr publish <候補#> --accept-boundary-loosening` だけで確定する。`next` の要素の `args` をそのまま使い、`runBy:"human"` なら打たずに人へ渡す。素の `approve` / 素の `adr publish` は人が打っても CLI が拒否する。
   - 人が確定する回・`adr publish` を AI が打ってよい授権の条件・確定先を別の作業ツリーにする `--worktree` の付け方は、[[status-policy]] の `approve` 条項と [[permission-boundary]]「verb 名では見分けられない副作用」節に従う。
   - 宣言に不備（欠落・値域外・複数）がある回は、規範 `next-routing-contract` の宣言欄の例外のとおり直し（AI が書けるのは緩める側の値だけ）、`next` を引き直す。通せない回・迷う回は止めて人に確認し、`--force` で通さない。
   - 却下は `cancel`（人だけが打つ。正本ファイルは作られない）。
4. 緩める側の候補を授権で確定した回は、確定した AI が、監査コメントと、締めの報告の「授権で確定した緩める側の ADR」の一覧を書く（形は停止境界の「監査」節）。
5. **ADR の手作業をしない**: ADR 正本ファイル・索引を手で書き換えない、`gh api` で書かない、授権を自分で書き足さない。確定済み ADR の訂正（`adr publish --amend` 等）は、授権の有無によらず人が行う。
   - `--amend` を人へ渡すときは、番号に訂正する ADR の `origin_issue`（`shirokuma-flow adr get <ADR の ID>` で引く）を使うことと、2 段であること（1 回目は差分と印を示して止まり、人が差分を確かめて `--confirm-diff <印>` を付けて打ち直す）を添える。
6. 確定できる候補が複数あるときは、先にまとめて確定し、追従を最後に 1 回で行う。人へ渡した候補を待たずに、AI が確定した分の追従を済ませる。人が後で確定した分の追従は、人から告げられた回か、`auditing-docs` / `adr audit` の `adr-lands-in-undecided` がその ADR を名指した回に始める（着地は ADR 正本ファイルと候補本文の「着地の見込み」から引く）。
7. **確定後の追従は、確定の verb が返す `next`（行う順のリスト）が正本**。その順に行う。

要件の段で起こした候補から派生する課題（実装 Issue / EPIC）は、起票は先でよいが、設計・計画・実装への着手は、候補の確定と ADR 候補の PR の取り込みの後にする（正本は [[concept-gap-to-adr]] 手順 5）。派生課題は ADR（候補 Issue／確定済みなら ADR ID）へリンクする。

## 確認ビュー

要件レビューは、人の指示がある回だけ確認ビューを作る。作らない回も、対象 Issue 本文の記録行は書く（条件・値・順序の正本は [[html-report-criteria]]）。記録行・生成・`pages push` は worker `explainer-worker` へ委任し、ブリーフに skill `writing-html-explainer` の SKILL.md の絶対パス（本 skill のディレクトリの隣）を渡す。

## 停止境界

次の回は止まる: `ok:false`・`verdict` が上の表に無い・`nextActions` に `runBy:"human"` が現れた（ADR 候補の確定を含む）・確定を人が持つ ADR 候補に依存する課題を次の段へ進めようとしている（ほかの課題は止めない）。

## リファレンスドキュメント

委任ブリーフにはパスを書いて渡す。

| ドキュメント | 内容 | 読むタイミング |
|------------|------|--------------|
| [reference/criteria/adr-triage.md](reference/criteria/adr-triage.md) | ADR 候補を起こすかの判定・候補 Issue を置く場所 | 起票要否の判定時 |
| [reference/templates/adr-candidate.md](reference/templates/adr-candidate.md) | ADR 候補 Issue の本文雛形（軽量版あり） | 候補の起案時 |
