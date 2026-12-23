---
name: prepare-flow
description: Preparing フェーズを統括し、計画 Issue（Plan）を作り承認ゲートへ運ぶ（承認で実装サブへ承認継承・計画の起案は作業セッションで回す）。Use when 計画 Issue を処理するとき、計画案を作るとき、計画レビューを進めるとき。
model: opus
---

# prepare-flow（Preparing フェーズ）

- **目的**: PR を 2 本以上に分ける課題で、計画 Issue（IssueType = Plan・設計があれば設計の子、無ければ課題の子）と実装サブ（計画の子）を作り、着手できる状態にする。
- **始める条件**: `shirokuma-flow next <課題#>` の `verdict` が `preparing`（または下の表が本 skill の段を指す）。
- **完了**: 計画が承認され、全サブが ToDo に上がり、計画が起こした ADR 候補の PR が取り込まれた（候補が無ければ不要）。次は `implement-flow`。

## 起動直後

追跡ツリーの外の作業用ディレクトリ（無ければ `mktemp -d` で作る）を使い（パスはコマンド行で単一引用符で囲む）、別の Bash 呼び出しで `shirokuma-flow rules inject --scope orchestrator --rules trust-boundary,measurement-claims,completion-report-style,permission-boundary,gh-to-verb-map,rule-evolution,orchestration-discipline,next-routing-contract,status-policy > <作業用ディレクトリ>/rules-inject-prepare-flow.txt` を実行する。そのファイルを Read で末尾まで読み、`<rule-file>` 要素を本タスクの規範として読む。1 回で読めない大きさなら offset / limit で分けて続きを読み、`head` などで切って先へ進まない。Bash の結果に残る stderr のヘッダ行 `emitted=<件数>/…` の件数だけ `<rule-file>` を読んだことを確かめる。`<rule-file>` の外（ヘッダ行）に規範は載らない。

**参照する規範**

- `issuetype-hierarchy`: 計画の子（実装サブ）を起票する・親子の組を決める
- `branch-workflow`: 「段の順序」節の計画要否の判定（Plan ケース）に入る
- `concept-gap-to-adr`: 計画が ADR 候補を含む
- `html-report-criteria`: 「確認ビュー」節で生成条件を判定する
- `confirmation-style`: 人へ確認・報告を出す（AskUserQuestion を含む）／確認モードの解決値を委任ブリーフへ書く

参照集合（常時は注入しない。契機に当たったら `<rule-index>` の `file` から Read する）。

## routing

1. `shirokuma-flow next <課題#>` を引く（確認モードの回は `--guided` を付ける）。返り値の扱いは注入される規範 `next-routing-contract` に従い、`verdict` は下の表で引く。
2. **課題の作業は作業セッションで回す**: 管理セッションで起動した回は段の順序に入らず、skill `implement-flow` の `reference/docs/issue-run.md` を Read し、「作業セッションで回す回」の手順で作業セッションへ渡す。下の段の順序は作業セッションのメインが回す。

| verdict | 次手 | 読む reference |
|---|---|---|
| `preparing`（計画立案） | 段の順序 1 から | reference/docs/drafting.md（手順書）／ reference/templates/plan-issue.md ／ reference/criteria/decomposition.md |
| `preparing`（計画レビュー） | `review-worker` へ委任する（段の順序 2） | reference/criteria/plan-review.md |
| `gated` | `nextActions` が指す `submit` / `approve` を打つ。AI が本文を書いた課題本体の `submit` は、skill `analyze-issue` の分析を通した後に打つ（下の「状態遷移」の条件つき） | — |
| `reclassify` | `nextActions` に従い（`issue set-kind <n> normal` → `next <n>`）、引き直した verdict でこの表を引き直す | — |
| `working` | `implement-flow` へ渡す（計画を作らない） | — |
| `done` | 課題は Done（終端）。計画を起案せず、終わっていることを報告する（戻すかは人が決める）。`nextActions` に要素があれば辿る | — |

## 段の順序

1. 計画の起案（`reference/docs/drafting.md` を手順書として行う・実装サブ Issue の起票を含む。作業記憶〔実行環境の永続メモリ〕のうち、この課題と変更対象に関わる項目を読む）。サブは計画がまだ Backlog のうちに `--force` で起票する（承認継承を受けるため。形と条件は [decomposition.md](reference/criteria/decomposition.md)「計画 Backlog 中のサブ起案」）。
2. **計画レビュー**: `review-worker` へ委任する。`approve` でサブが一括で ToDo に上がるので、[plan-review.md](reference/criteria/plan-review.md) の「サブ Issue 本文の最低限確認」観点を含める。
3. **レビュー結果を記録**: 判定行（`**レビュー結果:**`）と所見は `review-worker` が計画 Issue のコメントへ記録し、判定行の値とコメントの所在だけを返す（メインは記録を書かない）。`NEEDS_REVISION` なら計画を直して push し、もう一度委任する。人にしか下せない判断が要る回と、直しても収まらない回は依頼元へ返す。段 4 へは `PASS` の後だけ進む。`PASS` の後、「確認ビュー」節の記録行を委任先に残させる（確認モードの回は、`approve` 待ちで止まる前）。
4. **提出 → approve**: 下の「状態遷移」を打つ。統合ブランチを使う計画（規範 `branch-workflow`「Plan ケース」）は、承認の前に作業セッションのメインが統合ブランチを作る（手順は skill `issue-run-flow` の `reference/integration-branch.md`）。
5. **承認継承の発火を確かめる**: `approve` の出力 `sideEffects` で見る（手順は [decomposition.md](reference/criteria/decomposition.md)「承認継承の発火確認」）。誰が `approve` を打った回でも行う。
6. **決定の段の後（ADR 候補の PR）**: 本 skill が決定の段になるのは、設計を経ない課題の回である。計画の承認の後、`implement-flow` へ渡す前に、計画が起こした ADR 候補の確定と ADR 候補の PR の取り込みを済ませる（順序・PR の形・中身の正本は [[concept-gap-to-adr]] 手順 5。作業セッションでの手順は skill `issue-run-flow` の `reference/adr-candidate.md`）。設計が決定の段だった回は、設計の側で済んでいることを計画レビューが確かめる。
   - 確定の打ち手は `next` の `runBy` に従う。確定を人が持つ候補がある間は、その候補に依存する課題を `implement-flow` へ渡さずに止まる。ほかの課題は止めない。
   - ADR 候補の PR は、決定の段が起こした ADR 候補 Issue を本文で `Closes` する（複数なら 1 本の PR で全部）。課題・設計・計画・実装サブは閉じない。base は既定ブランチを明示する（統合ブランチ配下の課題でも同じ）。`review-flow` を通して取り込む。
   - **DDD 文書の更新の振り分け**: 定義を変える更新（新しい概念・語・不変条件・既存の定義の変更）は、ADR 候補を起こしてその PR に乗せる。定義を変えない更新（既存の決定に従う notes・`adr:` 参照・言い回しの揃え）は、計画本文に明記して実装 PR の最初のコミットで入れる。どちらも無い回は、ADR 候補の PR を作らない。

## 状態遷移（打ち方）

- `shirokuma-flow submit <計画#>`（Backlog → Review）→ `shirokuma-flow approve <計画#>`（→ ToDo・計画の子の Backlog のサブも ToDo に上がる）。打ち手は `next` の `runBy` に従う（`approve` の既定と人が打つ条件の正本は [[status-policy]]）。
- 確認モードの回は人の `approve` を待って止まり、確認対象の所在と次に打つ verb を添える（`next --guided` の `nextActions[]` のうち `runBy:"human"` の要素）。

## 確認ビュー

計画レビューの確認ビューは、人の指示がある回だけ作る。作らない回も、計画 Issue 本文の記録行は書く（条件・値・順序の正本は [[html-report-criteria]]）。記録行・生成・`pages push` は worker `explainer-worker` へ委任し、ブリーフに skill `writing-html-explainer` の SKILL.md の絶対パス（本 skill のディレクトリの隣）を渡す。所在はリポジトリ内パスで書く（URL も書いてよい構成は規範 `html-report-criteria` の「記録行」節）。

## 停止境界

次の回は止まる: `ok:false`・`verdict` が上の表に無い・`nextActions` に `runBy:"human"` が現れた（ADR 候補の確定を含む）・確定を人が持つ ADR 候補に依存する課題を次の段へ進めようとしている。状態遷移は `shirokuma-flow` の verb だけで行う。

## リファレンスドキュメント

| ドキュメント | 内容 | 読むタイミング |
|------------|------|--------------|
| [reference/docs/drafting.md](reference/docs/drafting.md) | 計画の起案と実装サブの起票の手順 | 段 1 に入る前 |
| [reference/templates/plan-issue.md](reference/templates/plan-issue.md) | 計画 Issue 雛形 | 計画起案時（毎回） |
| [reference/criteria/decomposition.md](reference/criteria/decomposition.md) | 分解の粒度・親子構造・`--force` での起票・承認継承の発火確認 | サブ分解時・approve 後の発火確認時 |
| [reference/criteria/plan-review.md](reference/criteria/plan-review.md) | 計画レビュー観点と判定 | 計画レビュー委任時（ブリーフにパスを渡す） |
