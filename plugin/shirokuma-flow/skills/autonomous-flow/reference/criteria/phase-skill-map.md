# phase → skill マッピングと段の担い手（単一正本）

`shirokuma-flow next` の返り値から起動する skill を引く表（表 1・表 2）と、段ごとの担い手の一覧（表 3）。フェーズを判定するのは `next` で、skill の側で判定し直さない。

## 表1: `next` 出力（`nextPhase`）→ skill マッピング

`next` が実際に返す値だけを載せる。

| `nextPhase` | `reason` | 起動 skill |
|---|---|---|
| `Designing` | `no_children` / `design_child_incomplete` | design-flow |
| `Preparing` | `design_approved_plan_missing` / `plan_child_incomplete` / `no_plan_child` / `design_not_needed_plan_needed` | prepare-flow |
| `Working` | `plan_child_approved` / `plan_child_active` / `no_sub_child` / `sub_child_present` / `design_skipped_not_needed` / `plan_skipped_not_needed` / `sub_ready` / `sub_started` | implement-flow |
| `null` | `triage_incomplete` | skill 起動しない・`submit`／`approve` を打って（打ち手は `next` の `runBy` に従う）再 `next`。`IssueType=ADR` の候補は打たず、番号を作業セッションへ渡す（確定は irreversible-operations.md §1 のゲートを通して作業セッションが行う）。`確認モード: guided` の明示がある回は人の `approve` を待つ |
| `null` | `awaiting_approval` | skill 起動しない・`approve` を打って（打ち手は `next` の `runBy` に従う）再 `next`。`IssueType=ADR` の候補は同上。`確認モード: guided` の明示がある回は人の `approve` を待つ |
| `null` | `sub_leaf` | skill 起動しない・`nextActions` に従う。sub は Done / Blocked の回だけ `leaf` になる。空なら何もしない（`done` を打たない） |
| `null` | `sub_design_needed`（verdict `reclassify`） | skill 起動しない・`nextActions` に従い `issue set-kind <n> normal` で課題（normal）へ切り替えてから `next <n>` を引き直す（EPIC / Research 直下の sub に信頼投稿者の `**設計要否:** NEEDED` がある回。ToDo / In progress のときだけ） |
| `null` | `*_select_child` | skill 起動しない・次に着手する子を選んで `next <子番号>` |
| `null` | `*_all_children_done` | skill 起動しない・継続型（epic/research）の全子完了。子課題を足すかを決め、足さない回は [irreversible-operations.md](irreversible-operations.md)「継続型の `done`」節の条件を確かめて `shirokuma-flow done <n>`（COMPLETED close・正常終了。打ち手は `next` の `runBy`）。満たさなければ打たずに人へ伝える／取りやめは人の `cancel`（NOT_PLANNED） |
| `null` | `issue_done`（verdict `done`） | skill 起動しない・課題（kind normal / design / plan）自身が Done（終端）。子の状態や設計要否・計画要否の契約によらず段を返さない。終わっていることを報告する（戻すかは人が決める）。`nextActions` に要素があれば規範 `next-routing-contract` 手順 3 のとおり辿る |
| `null` | `human_task`（verdict `human_task`） | skill 起動しない・対象は人への依頼。`nextActions` の 1 件に従う（`runBy:"human"` は人に出す。`issue human-task-close` は依頼の操作の効果か用済みの理由を確かめてから打つ） |
| `null` | `undetermined` | skill 起動しない・`shirokuma-flow status <n>` で状態確認して判断 |

## 表2: `next` 非経由の skill 起動トリガー

`next` が返さない `Requirements` と `Reviewing` は、次の時点で起動する。

| フェーズ | 起動 skill | 起動タイミング |
|---|---|---|
| Requirements | requirements-flow | orchestrator が要件未確定を検知した時・または人が明示指示した時（issue-flow の前後） |
| Reviewing | review-flow | implement-flow 手順6: PR 作成後、`submit <pr>`（Backlog→Review）前の AI レビューとして起動 |

## 表3: 段 → 担い手

課題の作業は作業セッションで回す（方式は 1 つ。管理セッションでの渡し方は `implement-flow` の `reference/docs/issue-run.md`「作業セッションで回す回」）。表が持つのは担い手の名と手順の正本の所在だけで、責務・条件・手順は所在の側が持つ。「作業セッション」は作業セッションのメイン、「管理セッション」は作業セッションへ渡す側のメイン。

| 段 | 担い手 | 手順の正本 |
|---|---|---|
| 課題本文（起票・仕上げ） | 管理セッション（seed の起票）・作業セッション（本文）。課題を作業セッションへ渡す前に管理セッションでトリアージする回は `requirements-worker`（本文） | `issue-flow`「課題本体の本文の書き手と、提出前の分析」「確認ビュー」／`implement-flow` の `reference/docs/issue-run.md`「作業セッションで回す回」・`issue-run-flow`「トリアージの段」 |
| 提出前の分析 | `review-worker` | `analyze-issue` |
| トリアージの遷移 | 作業セッション（管理セッションでトリアージする回は管理セッション） | `issue-flow`「状態遷移（打ち方）」 |
| 設計の起案 | 作業セッション | `design-flow`「段の順序」1b・`design-flow` の `reference/docs/drafting.md` |
| 設計レビュー | `review-worker` | `design-flow`「段の順序」4 |
| 計画要否の契約 | 作業セッション | `design-flow`「段の順序」5b／`issue-run-flow`「自分で打つもの・委任するもの」 |
| ADR 候補の起草 | 作業セッション | `issue-run-flow`「ADR 候補の段」 |
| ADR 候補の整合のレビュー | `review-worker` | `requirements-flow`「ADR の状態遷移（打ち方）」 |
| 計画の起案 | 作業セッション | `prepare-flow`「段の順序」1・`prepare-flow` の `reference/docs/drafting.md` |
| 計画レビュー | `review-worker` | `prepare-flow`「段の順序」2 |
| 統合ブランチの作成・取り込み・最終 PR | 作業セッション | `implement-flow` の `reference/docs/issue-run.md`「PR やブランチが 2 本以上になる課題」・`issue-run-flow` の `reference/integration-branch.md` |
| 実装 | 作業セッション | `implement-flow`「段の順序」3・`implement-flow` の `reference/docs/coding.md` |
| 品質ゲート | 作業セッション | `implement-flow`「段の順序」4・`implement-flow` の `reference/docs/finalize.md` |
| commit / PR 作成 | 作業セッション | `committing-and-opening-pr` |
| PR のレビュー（R1） | `security-review-worker`・`code-review-worker`・`asset-safety-review-worker`（判定器が要る回は `review-worker`） | `review-flow`「段の順序」 |
| R2 の是正 | 作業セッション | `review-flow` の `reference/docs/review-gate.md`「R1b / R2」 |
| 判定記録・記録行・状態遷移 | 作業セッション（作業セッションの外の課題選び・merge の後の遷移は管理セッション） | 規範 `orchestration-discipline` C16 ③ |
| 確認ビューの生成 | `explainer-worker` | 規範 `html-report-criteria` |
| 計画・親の本文の書き換え・調査記録の写し・自律進行の全停止の記録・継続型を `done` で閉じる前の確かめと記録 | `requirements-worker`（管理セッションが委任） | `managing-github-items`・`requirements-flow`・`autonomous-flow` の `reference/criteria/irreversible-operations.md`「停止記録」「継続型の `done`」 |
| merge | 管理セッション | 規範 `branch-workflow`「自律境界」 |

担い手や節の名前が所在の側と食い違ったら、所在の側に従う。

## 注記

- **`next` は ADR 候補の状態でフェーズを止めない**。`verdict` が次の段を示しても、決定の段が起こした候補の確定と ADR 候補の PR の取り込みを先に済ませる（[[concept-gap-to-adr]] 手順 5）。確定を人が持つ候補がある間に止めるのは、その候補に依存する課題の次の段だけで、ほかの課題は止めない。
- `*_select_child` / `*_all_children_done` の `*` には実際の kind が入る（`epic_select_child`・`research_all_children_done` など）。継続型の親に返る reason で、親自身はフェーズを持たない。
