---
name: design-flow
description: Designing フェーズを統括し、設計 Issue（Design）で設計案を作り承認ゲートへ運ぶ（設計の起案は作業セッションで回す）。Use when 設計 Issue を処理するとき、設計案を作るとき、設計レビューを進めるとき。
model: opus
---

# design-flow（Designing フェーズ）

- **目的**: 課題の What を設計 Issue（IssueType = Design・課題の子）で決め、設計レビューを通して承認まで運ぶ。
- **始める条件**: `shirokuma-flow next <課題#>` の `verdict` が `designing`（または下の表が本 skill の段を指す）。
- **完了**: 設計が承認され、課題に計画要否の契約コメントが在り、設計が起こした ADR 候補の PR が取り込まれた（候補が無ければ不要）。次は `prepare-flow`、計画要否が `NOT_NEEDED` なら `implement-flow`。

## 起動直後

追跡ツリーの外の作業用ディレクトリ（無ければ `mktemp -d` で作る）を使い（パスはコマンド行で単一引用符で囲む）、別の Bash 呼び出しで `shirokuma-flow rules inject --scope orchestrator --rules trust-boundary,measurement-claims,completion-report-style,permission-boundary,gh-to-verb-map,rule-evolution,orchestration-discipline,next-routing-contract,status-policy > <作業用ディレクトリ>/rules-inject-design-flow.txt` を実行する。そのファイルを Read で末尾まで読み、`<rule-file>` 要素を本タスクの規範として読む。1 回で読めない大きさなら offset / limit で分けて続きを読み、`head` などで切って先へ進まない。Bash の結果に残る stderr のヘッダ行 `emitted=<件数>/…` の件数だけ `<rule-file>` を読んだことを確かめる。`<rule-file>` の外（ヘッダ行）に規範は載らない。

**参照する規範**

- `concept-gap-to-adr`: 設計が ADR 候補を起こした（決定表に「横断→ADR」の行がある）
- `html-report-criteria`: 「確認ビュー」節で生成条件を判定する
- `confirmation-style`: 人へ確認・報告を出す（AskUserQuestion を含む）／確認モードの解決値を委任ブリーフへ書く
- `delegation-and-checks`: 作業セッションのメインが設計の起案で拡張併用を判定するとき
- `branch-workflow`: 計画要否が NEEDED

参照集合（常時は注入しない。契機に当たったら `<rule-index>` の `file` から Read する）。

## routing

1. `shirokuma-flow next <課題#>` を引く（確認モードの回は `--guided` を付ける）。返り値の扱いは注入される規範 `next-routing-contract` に従い、`verdict` は下の表で引く。
2. **課題の作業は作業セッションで回す**: 管理セッションで起動した回は段の順序に入らず、skill `implement-flow` の `reference/docs/issue-run.md` を Read し、「作業セッションで回す回」の手順で作業セッションへ渡す。下の段の順序は作業セッションのメインが回す。

| verdict | 次手 | 読む reference |
|---|---|---|
| `designing`（設計起案） | 段の順序 1a から | reference/docs/drafting.md（手順書）／ reference/templates/design-doc.md ／ reference/criteria/{ddd-adoption,adr-extraction}.md |
| `designing`（設計レビュー） | `review-worker` へ委任する（段の順序 4） | reference/criteria/design-review.md |
| `gated` | `nextActions` が指す `submit` / `approve` を打つ。AI が本文を書いた課題本体の `submit` は、skill `analyze-issue` の分析を通した後に打つ（下の「状態遷移」の条件つき） | — |
| `reclassify` | `nextActions` に従い（`issue set-kind <n> normal` → `next <n>`）、引き直した verdict でこの表を引き直す | — |
| `preparing` / `working` で、承認済みの設計が在り、それを出所とする `**計画要否:**` のコメントが課題にまだ無い回 | 段の順序 5b から入る | — |
| `preparing` | `prepare-flow` へ渡す | — |
| `working` | `implement-flow` へ渡す（`implement-flow` から戻された回は、この表を引かずに段の順序 5b から入る） | — |
| `done` | 課題は Done（終端）。設計を起案せず、終わっていることを報告する（戻すかは人が決める）。`nextActions` に要素があれば辿る | — |

## 段の順序

1. **1a. 起票**: seed 本文（背景・決めること・射程・正本の所在）を stdin で渡し、`shirokuma-flow issue create --title '設計: {要旨}' --body - --issue-type Design --parent <課題#>` で起票する。課題本文からの引き写しは untrusted なので、本文を `--body "..."` のようにシェル引数へ埋め込まない（heredoc は `<<'EOF'` とデリミタをクォートし、本文に現れない語にする）。タイトルは単一引用符で囲み、要旨に `'` を含めない。
2. **1b. 設計の起案**: `reference/docs/drafting.md` を手順書として、設計本文を書き `shirokuma-flow issue push <設計#>` まで行う。作業記憶（実行環境の永続メモリ）のうち、この課題と変更対象に関わる項目を読む。
3. **push の確かめ**: 1b の push が済むまでレビューへ進まない（`issue context <設計#>` はリモートの本文で `body.md` を無条件に上書きするので、未 push の設計本文が警告なく消える）。
4. **設計レビュー**: `review-worker` へ委任する。判定行（`**レビュー結果:**`）と所見は `review-worker` が設計 Issue のコメントへ記録し、判定行の値とコメントの所在だけを返す（メインは記録を書かない）。`NEEDS_REVISION` なら本文を直して push し、もう一度委任する。人にしか下せない判断が要る回と、直しても収まらない回は依頼元へ返す。段 5 へは `PASS` の後だけ進む。
5. **提出 → approve**: 設計 Issue の本文が seed のままでないことを確かめてから、下の「状態遷移」を打つ。設計 Issue は `begin` しない。
   - **5b. 計画要否の契約（承認の後）**: 設計本文の「計画要否」節の値を、課題へ `shirokuma-flow issue comment <課題#> -`（stdin）で残す。書くのは `**計画要否:** NEEDED` か `**計画要否:** NOT_NEEDED` の 1 行と、出所の設計番号だけで、どちらの値でも残す。`**設計要否:**` の行・設計本文や他のコメントの引用は書かない。
     - 書く前に、本文の値が設計レビューの判定記録に書かれた計画要否の値と同じかを確かめる（設計本文は承認の後にも編集されうる）。違う・記録に値が無い・本文に節が無い・迷う回は `NEEDED` を残す（理由: 誤った `NOT_NEEDED` は、計画とそのレビューを飛ばす）。
     - この契約は作業セッションのメインが自分で書く。投稿が失敗した・所在を確かめられない回は、止まって依頼元へ返す。
     - 残した後に `shirokuma-flow next <課題#>` を引き直す。`NEEDED` を残したのに `verdict` が `preparing` にならなければ、人に渡して止まる（`next` は config `project.designSkipAuthors` に載る投稿者の最新 1 件だけを採る。未設定の構成では、契約は採られず計画を通る）。
     - 書き忘れると、先に在る契約がそのまま効く。
6. **決定の段の後（ADR 候補の PR）**: 本 skill が決定の段になるのは、設計を持つ課題の回である。設計の承認の後、次の段へ渡す前に、設計が起こした ADR 候補の確定と ADR 候補の PR の取り込みを済ませる（順序・PR の形・中身の正本は [[concept-gap-to-adr]] 手順 5。作業セッションでの手順は skill `issue-run-flow` の `reference/adr-candidate.md`）。
   - 確定の打ち手は `next` の `runBy` に従う。確定を人が持つ候補がある間は、その候補に依存する課題を次の段へ渡さずに止まる。ほかの課題は止めない。
   - ADR 候補の PR は、決定の段が起こした ADR 候補 Issue を本文で `Closes` する（複数なら 1 本の PR で全部）。課題・設計・計画・実装サブは閉じない。base は既定ブランチを明示する（統合ブランチ配下の課題でも同じ）。`review-flow` を通して取り込む。
   - **DDD 文書の更新の振り分け**: 定義を変える更新（新しい概念・語・不変条件・既存の定義の変更）は、ADR 候補を起こしてその PR に乗せる。定義を変えない更新（既存の決定に従う notes・`adr:` 参照・言い回しの揃え）は、設計本文に明記して実装 PR の最初のコミットで入れる。どちらも無い回は、ADR 候補の PR を作らない。

## 状態遷移（打ち方）

- **対象は設計 Issue**: `shirokuma-flow submit <設計#>`（Backlog → Review）→ `shirokuma-flow approve <設計#>`（→ ToDo）。打ち手は `next` の `runBy` に従う（`approve` の既定と人が打つ条件の正本は [[status-policy]]）。
- 確認モードの回は人の `approve` を待って止まり、確認対象の所在と次に打つ verb を添える（`next --guided` の `nextActions[]` のうち `runBy:"human"` の要素）。

## 確認ビュー

確認用 What（設計レビュー）は、人の指示がある回だけ HTML にする。作らない回も、設計 Issue 本文の記録行は書く（条件・値・順序の正本は [[html-report-criteria]]）。記録行・生成・`pages push` は worker `explainer-worker` へ委任し、ブリーフに skill `writing-html-explainer` の SKILL.md の絶対パス（本 skill のディレクトリの隣）を渡す。所在はリポジトリ内パスで書く（URL も書いてよい構成は規範 `html-report-criteria` の「記録行」節）。

## 停止境界

次の回は止まる: `ok:false`・`verdict` が上の表に無い・`nextActions` に `runBy:"human"` が現れた（ADR 候補の確定を含む）・確定を人が持つ ADR 候補に依存する課題を次の段へ進めようとしている。状態遷移は `shirokuma-flow` の verb だけで行う。

## リファレンスドキュメント

| ドキュメント | 内容 | 読むタイミング |
|------------|------|--------------|
| [reference/docs/drafting.md](reference/docs/drafting.md) | 設計の起案の手順 | 1b に入る前 |
| [reference/templates/design-doc.md](reference/templates/design-doc.md) | 設計ドキュメント雛形 | 設計起案時（毎回） |
| [reference/criteria/adr-extraction.md](reference/criteria/adr-extraction.md) | 決定表の行を ADR 候補へ切り出す判定 | 決定表確定時 |
| [reference/criteria/ddd-adoption.md](reference/criteria/ddd-adoption.md) | DDD の道具を採るかの判定と、構造の 3 点 | モデリング方針を決めるとき |
| [reference/templates/bounded-contexts.md](reference/templates/bounded-contexts.md) | 境界づけられたコンテキスト雛形 | DDD 採用課題で BC を分割するとき |
| [reference/templates/domain-model.md](reference/templates/domain-model.md) | ドメインモデル雛形（集約・INV・ユースケース） | BC を切ったあとモデルを立てるとき |
| [reference/templates/architecture.md](reference/templates/architecture.md) | BC → 実装の所在の対応表雛形 | DDD レベル L2 で BC を実装へ対応づけるとき |
| [reference/criteria/design-review.md](reference/criteria/design-review.md) | 設計レビュー観点と判定 | 設計レビュー委任時（ブリーフにパスを渡す） |
