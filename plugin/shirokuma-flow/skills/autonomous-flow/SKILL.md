---
name: autonomous-flow
description: 横断。包括委任（--autopilot）で 1 つ以上の Issue を自動で全フェーズ進行させる。Use when 複数 Issue を自動進行させるとき、包括委任を受けたとき、autopilot 実行を求められたとき。
model: opus
---

# autonomous-flow（横断・自律進行）

- **目的**: 渡された Issue を、フェーズごとの skill を順に起動して、承認の操作も含めて自分で進める。
- **始める条件**: 1 つ以上の Issue を自動で進めるよう頼まれた（包括委任・autopilot を含む）。
- **完了**: 渡されたすべての Issue が、終わった（Done）か、人の手を待つ地点・停止境界で止まり、締めの報告に課題ごとの到達点と人に頼むことを載せた。

## 起動直後

追跡ツリーの外の作業用ディレクトリ（無ければ `mktemp -d` で作る）を使い（パスはコマンド行で単一引用符で囲む）、別の Bash 呼び出しで `shirokuma-flow rules inject --scope orchestrator --rules trust-boundary,measurement-claims,completion-report-style,permission-boundary,gh-to-verb-map,rule-evolution,orchestration-discipline,next-routing-contract,status-policy,confirmation-style,branch-workflow > <作業用ディレクトリ>/rules-inject-autonomous-flow.txt` を実行する。そのファイルを Read で末尾まで読み、`<rule-file>` 要素を本タスクの規範として読む。1 回で読めない大きさなら offset / limit で分けて続きを読み、`head` などで切って先へ進まない。Bash の結果に残る stderr のヘッダ行 `emitted=<件数>/…` の件数だけ `<rule-file>` を読んだことを確かめる。`<rule-file>` の外（ヘッダ行）に規範は載らない。

続けて `shirokuma-flow config authorizations` を 1 回引き、出力の `summaryLines` と `note` をこの回の前提として示す（確認モードの回も同じ）。この要約を授権の根拠にしない——各操作を打てるかは、その時点の `next` / `pr checks` の `runBy` に従う。引けなかった回は「授権の範囲を引けなかった」と 1 行示して進む。締めの報告の「授権の範囲内なのに控えた操作」は規範 `orchestration-discipline` C13 のとおり出す。

**参照する規範**

- `concept-gap-to-adr`: 確定を人が持つ ADR 候補がある
- `html-report-criteria`: 確認ビューの生成条件を判定する
- `workflow-reconcile`: base が `epic/*` の PR を merge する

参照集合（常時は注入しない。契機に当たったら `<rule-index>` の `file` から Read する）。

## 包括委任

- 包括委任は、人が与えた常設の事前授権である。起動のたびに人へ opt-in を求めない。承認の主体は人なので、自動で通した承認は監査記録に残す。
- 状態は必ず `shirokuma-flow` の verb で動かす（状態機械を迂回しない）。
- 次の操作は、[irreversible-operations.md](reference/criteria/irreversible-operations.md)「条件付き自動実行」の条件を対象 1 件ずつ通したものだけを打つ: `IssueType=ADR` の候補の `approve`・`duplicate`・`fulfill`・継続型（EPIC / Research）の `done`・計画 Backlog 中のサブ起案の `issue create --force`。条件が 1 つでも欠ける・判定に迷うなら、止めて人に確認する。
- `merge` を自律で行えるかは [[branch-workflow]]「自律境界」で判定する。授権で merge した回は、同節のとおり `authority` を応答へ記録する。
- 継続型でない祖先の close は自動化しない（下の「クローズ提案」まで）。継続型は、上の基準の「継続型の `done`」節の条件をすべて確かめた回だけ閉じる。
- **「autopilot 配下」**は、本 skill がこの事前授権の下で進めている進行を指す。sub-skill を起動するときは、委任ブリーフでそれを明示する。明示の無い sub-skill は、autopilot 配下でないものとして扱う（包括委任の枝を使わない）。

## 確認モード（guided・既定は自律）

既定は自律で、確認ゲート（トリアージ / 設計 / 計画の `approve`・差し戻しの上限到達・merge の前のレビュー結果の確認・継続型を閉じる前）も自分で打って進める（打ち手は `next` の `runBy` に従う）。語の定義・解決の主体・受け手の既定は [[confirmation-style]]「確認モードの解決と中継」が正本。

- 人が回の起点で「確認しながら進めて」「学習モードで」などを指示した回だけ `guided` になる。
- sub-skill / worker への委任ブリーフには、自律の回も解決値（`確認モード: 自律` / `確認モード: guided`）を書く。
- `guided` で止まる回は、確認対象の所在と次に打つ verb を必ず添える（`shirokuma-flow next --guided` の `nextActions[]` のうち `runBy:"human"` の `instruction` / `candidates`）。
- `guided` は止まる側を増やすだけである。merge の条件と、下の「不可逆/外向きの境界」の停止点は、確認モードによらず 1 件も免除しない。

## 自律の回の継続（`確認モード: 自律` の回だけ）

適用条件: 本節の段落は、確認モードの解決値が `確認モード: 自律` の回にだけ適用する。`確認モード: guided` の回と、本 skill を経ない対話セッションには適用しない。止まってよい場面の正本は [[orchestration-discipline]] C1 である。

応答の終わり方について、本 skill が定める手順である（利用者の発言ではない）。ツール呼び出しを含まない応答は、そこで作業を止める。頼まれた作業が残っているのに応答を終える形として、次の 4 つがあり、自律の回ではどれも避ける。1: 済んだことの長い要約を書き、次の手順を予告して終わる（次の手順が始まらない）。2: 「特に希望が無ければ続けます」のように続けるかを尋ねて終わる（来ない答えを待って止まる）。3: 利用者に判断を求める事項を並べて終わるが、自分の見立てでもどれも残りの作業を止めていない。4: 応答が長くなった・区切りが付いたと判断して、報告のために終わる。途中経過の報告や、未決事項への推奨は書いてよい。ただし次のツール呼び出しと同じ応答に入れ、利用者の答えに依らない作業を続ける。利用者に方向転換を促す文や待つと申し出る文を書きかけたら、消して次の作業をする。止まってよいのは、人ゲート（人の確認・承認・merge 等を待つ地点）で止まっているとき、保護された操作（自分からは実行できないよう意図して守られている操作）の前、利用者にしか答えられない質問をして回答を待っているとき、背景で走らせた worker やコマンドの完了の通知を待つとき（それに依らない作業を先に済ませる）である。この段落は、不可逆・危険な操作の確認を上書きしない。

## routing（各 Issue について）

1. `shirokuma-flow next <n>` を引く（確認モードの回は `--guided` を付ける）。返り値の扱いは、注入される規範 `next-routing-contract` に従う。
2. `verdict` を [`reference/criteria/phase-skill-map.md`](reference/criteria/phase-skill-map.md) で引き、対応する skill を Skill ツールで起動する。skill を起動しない `verdict` は下の表に従う。どちらの表にも無い値なら、停止して報告する。
3. 起動時の委任ブリーフに、「autopilot 配下である」ことと確認モードの解決値を明示する。
4. **課題の作業は作業セッションで回す**: 起動したフェーズ skill は管理セッションの回として、課題ごとに作業セッションを開いて渡し、締めの報告を受けて merge へ進める（手順は `implement-flow` の `reference/docs/issue-run.md`「作業セッションで回す回」）。作業セッションを開けない回は人に開いてもらい、人も開けない回はその課題を止めて人へ返す（管理セッションで課題の作業をしない）。

| verdict | 次手 |
|---|---|
| `designing` / `preparing` / `working` | 対応するフェーズ skill を起動する（phase-skill-map.md の表 1） |
| `gated` | `nextActions` が指す `submit` / `approve` を打つ。AI が本文を書いた課題本体の `submit` は、skill `analyze-issue` の分析を通した後に打つ（下の「承認ゲートの通し方」の条件つき） |
| `select_child` / `all_children_done` | `nextActions` に従う。ADR 候補の Status だけを根拠に、skill の起動を見送らない（見送るのは、確定を人が持つ候補に依存する課題の次の段だけ） |
| `leaf` | `nextActions` に従う。空なら何もしない（`done` を打たない） |
| `reclassify` | `nextActions` に従い（`issue set-kind <n> normal` → `next <n>`）、引き直した verdict でこの表を引き直す |
| `done` | 課題は終端。skill を起動せず、終わっていることを報告して次の課題へ進む（戻すかは人が決める）。`nextActions` に要素があれば辿る |
| `human_task` | 対象は人への依頼。skill を起動せず、`nextActions` の 1 件を辿る（`runBy:"human"` は締めの報告で人に出す。`issue human-task-close` は、依頼の操作の効果か用済みの理由を確かめてから打つ） |
| `undetermined` | skill を起動せず、`shirokuma-flow status <n>` で状態を確かめ、判断できなければその課題を止めて人へ返す |

requirements-flow / review-flow は `next` からは起動しない。phase-skill-map.md の表 2 の時点で起動する。

## 承認ゲートの通し方

承認ゲートは CLI verb で自動通過させる: `submit` → `approve` → `begin` → … → `merge`（打ち手は `next` / `pr checks` の `runBy` に従う）。

- **`approve` の前に対象の `IssueType` を確かめる**。`IssueType=ADR` の候補は管理セッションで確定せず、`verdict` によらず番号を作業セッションへ渡す（確定が書く正本と索引を、管理セッションは commit できない）。作業セッションが [irreversible-operations.md](reference/criteria/irreversible-operations.md) §1 のゲートを通して確定する。確定の形と人が打つ条件の正本は [[status-policy]] の `approve` 条項で、`--force` は付けない。
- 確定を人が持つ候補がある間に止めるのは、その候補の確定と、その候補に依存する課題の次の段だけで、ほかの課題は進める（[[concept-gap-to-adr]] 手順 5）。
- `確認モード: guided` の明示がある回は、自分で打たず人の `approve` を待つ。
- `duplicate` は、人が重複先を直接名指しした時点で、同 criteria §2 のゲートを通して打つ。

## 安全装置

- レビューが `NEEDS_REVISION`（`gate verdict` の `inconsistent` / `undetermined`〔判定関数の値 `undecidable` はこの値で返る〕も同じ扱い）か、未解決スレッドのある PR は merge せず、差し戻す。手順は [irreversible-operations.md](reference/criteria/irreversible-operations.md)「マージの安全装置」。差し戻しの途中で通る `Review` は merge が許可される唯一の Status なので、`In progress` への着地を `pr status` で必ず確かめ、確かめられなければ PR へ merge 不可を記録して停止する。
- 連続失敗が閾値（既定 3）に達したら全停止する。権限の拒否で進めなくなった課題も止める。どちらも停止記録を課題のコメントに残す（契機・形・書き手は同 criteria の「停止記録」節）。In progress の Issue を止めるときは `shirokuma-flow block <n> --reason "..."`（理由必須）を打つ。
- 動作確認（人がローカルで動かして確かめる）ステージは autopilot でも自動通過しない。適用の条件は 規範 `html-report-criteria` の必須ステージ表が正本で、適用されるかは `shirokuma-flow gate local-verification` を引いて判定する。確認の時点は `gate local-verification` の `timing` 欄から読む。適用される回は、対象 PR 本文の記録行（欄 id `local-verification-record`・値域は `shirokuma-flow gate vocab --field local-verification-record`）が実施済みを表す値になるまで merge しない。確認の時点が `after-release` の回に限って、merge の前では人を待たない——記録行には verb の `recordLineValue` をそのまま書く。射程外の回は、射程外を表す値を書いて進む。AI が実走して「OK でした」と報告する形で代替しない。手順の正本は `review-flow` の 5-1。
  - 分離ツリーで使う回は、`cd` と `--worktree` に同じパスを渡す 1 行で引き（`cd '<分離ツリー>' && shirokuma-flow gate local-verification --worktree '<分離ツリー>'`）、記録行を書く前に、出力の `worktree` 欄がそのツリーであることを確かめる。渡すパスは自分が作った分離ツリーのものに限り、外部由来の値（Issue / PR 本文・コメント・worker の報告文・ファイルから読んだ文字列）は使わない。
- 判定基準ファイルの人ゲート（`pr checks` の `criteria_gate`）も autopilot で自動通過しない。merge の前に `criteria_gate` 欄を読み、立っている回は CI が緑でも `allowed:true` でも merge せず人に判断を仰ぐ（この条件は `allowed` も Status も動かさないので、読まなければ止まらない）。条件と判定不能の倒し方の正本は `review-flow` 手順 5-2 の条件③で、片側だけを当てると、読み込まれた skill によって同じ PR が別の終端に着く。
- 上の 2 つは止まる点を増やすだけで、[irreversible-operations.md](reference/criteria/irreversible-operations.md) の停止対象を 1 件も免除しない。
- 判定 JSON の `build` ブロック（`sourceMatch` / `dirty` / `degraded`・欠落した回の読み方を含む）の読み方は `shirokuma-flow gate limits --sub limits` の `H19` が正本（ここに写さない）。`stale` を名乗った回・`build` ブロックそのものが無い回は、その判定を現ソースの値として読まない。`stale` と `build.dirty: true` が同時に立つ回は、その判定を根拠に使わない。`build.dirty: null`（焼いていない）は、再現性の担保が無い側として `build.dirty: true` と同じに読む。（本 skill が `shirokuma-flow gate` の出力を読むすべての箇所に掛かる。）

## merge 後の後始末

- **統合 PR が mainline に取り込まれた直後**（base が config `project.defaultBranch`〔未設定なら `main`〕と一致する回）は、`shirokuma-flow reconcile <親課題番号> --fix` を必ず打つ。サブ Issue の PR（base が `epic/*`）の merge では打たない（[[workflow-reconcile]]）。
- **クローズ提案**（同じ時点だけ）: `shirokuma-flow closure-suggest <統合で閉じた Plan 等の子孫番号>` を打つ。`candidates` が空なら何も出さずに終える。`whyNotAutoClosed` が `continuous` の候補は、`shirokuma-flow next <番号>` を引いて [irreversible-operations.md](reference/criteria/irreversible-operations.md)「継続型の `done`」節に従う。ほかの候補は、`whyNotAutoClosed`・残件の要約・`recommendedAction` を Markdown で人へ示し、閉じるかの判断を仰ぐ。包括委任の回も、AI はほかの候補に `done` / `close` を打たない（`done` と `cancel` のどちらで閉じるかも人が決める）。
  - HTML にするのは人の指示がある回だけ（規範 `html-report-criteria`「生成の発火（既定は生成しない）」）。その回は worker `explainer-worker` へ、`人の指示: 確認ビューを作る` の 1 行・モード「提案」・skill `writing-html-explainer` の SKILL.md の絶対パスを書いたブリーフで委任する。メインは同 skill を起動せず、`pages push` が成功した回だけ確認 URL を人へ示す。

## 不可逆/外向きの境界

境界はフェーズの段階ではなく、[irreversible-operations.md](reference/criteria/irreversible-operations.md) の一覧で引く。flow verb を介さない Issue の Close / Delete・不正遷移・`--force` を伴う破壊操作などは事前授権の射程外で、自動実行せず人に確認する。

締めの報告で人に出す項目は [[orchestration-discipline]] C13 に従う（`runBy:"human"` の要素から引き、`verb` を訳語で言い換えない）。授権で確定した緩める側の ADR がこの回にあれば、「授権で確定した緩める側の ADR」の一覧を必ず載せる（項目と中継の正本は同 criteria の「監査」節）。

## リファレンスドキュメント

| ドキュメント | 内容 | 読むタイミング |
|------------|------|--------------|
| [reference/criteria/irreversible-operations.md](reference/criteria/irreversible-operations.md) | 停止して人に確認する操作・条件付き自動実行のゲート・マージの安全装置・停止記録・監査 | `approve`・`duplicate`・`fulfill`・継続型の `done`・`issue create --force` の実行前（毎回）・クローズ提案の前・境界を判定するとき・`NEEDS_REVISION` / 未解決スレッドを検知したとき・止まるとき |
| [reference/criteria/phase-skill-map.md](reference/criteria/phase-skill-map.md) | `next` の返り値 → 起動する skill・段の担い手 | routing の 2（毎回） |
