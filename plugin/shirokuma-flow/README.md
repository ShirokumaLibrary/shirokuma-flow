# shirokuma-flow プラグイン（orchestration 層）

`flow` CLI（状態機械エンジン）の上に、フェーズ進行・人ゲート・worker 委任を載せる層。初めて使うプロジェクトでは、最初に `/setting-up-project` を打つ。

## 構成

- **orchestrator skill（`*-flow`）** — フェーズを仕切る。`flow` CLI verb で状態を進め、人ゲートで止まる。課題の作業（設計・計画の起案・実装・品質ゲート・commit・PR 作成・是正）とそれに伴う GitHub への記録は作業セッションのメインが行い、それ以外の作業（レビュー・確認ビューの生成・管理セッションに残る本文の書き換え・調査・依存更新の検証など）は下表の worker へ委任する。フェーズを持たない入口・横断の orchestrator もある（下表の「フェーズ」列）。
- **worker agent（`*-worker`）** — 隔離した実作業。1 種の仕事に集中し、圧縮サマリーのみ返す。

| orchestrator | フェーズ | 主な worker |
|---|---|---|
| `issue-flow` | 入口・トリアージ | requirements（課題本体の本文）・review（提出前の分析） |
| `design-flow` | Designing | review（設計の起案は作業セッションのメイン） |
| `prepare-flow` | Preparing | review（計画の起案は作業セッションのメイン） |
| `implement-flow` | Working | —（実装・品質ゲート・commit・PR 作成は作業セッションのメインが手順書で行う） |
| `review-flow` | Reviewing | security-review・code-review・asset-safety-review（R1）・review（判定器が要る回）・merge-verify（merge の前の全体の検査を宣言した構成） |
| `requirements-flow` | Requirements（独立） | requirements・research・review |
| `dependency-flow` | 依存更新 PR（独立・入口） | dependency-verify |
| `issue-run-flow` | 入口・作業セッション（人の打鍵か、管理セッションからの名指しの SendMessage で起動） | review・R1 のレビュー worker（レビューを委任する） |
| `autonomous-flow` | 横断（包括委任で自動進行） | 上記を順に起動 |

確認ビュー（人に確認させる What の HTML）の生成と記録行は、どの orchestrator も explainer へ委任する（生成するかの判定と委任先の正本は規範 `html-report-criteria`）。

## 不変則

条件は、ここでは要約しない。名指す正本を読む。

- **誰が何を行うか**: 管理セッションのメインが自分で行うのは、方向の指示・委任・状態遷移・人への確認と、実行環境の永続メモリの更新だけ。作業と GitHub への記録は、作業セッションのメインか worker が行う（正本は規範 `orchestration-discipline` C16）。
- **状態遷移は `flow` verb だけで行う**。
- **`approve`・ADR の確定・mainline への `merge`** は、次の正本に従う。
  - `approve`: 既定は orchestrator が打つ。人が打つ回の条件は規範 `confirmation-style`「確認モードの解決と中継」節。
  - ADR 候補の確定（`IssueType=ADR` の `approve` と `adr publish`）: 規範 `status-policy`「`approve` と `cancel`」節・規範 `permission-boundary`「verb 名では見分けられない副作用」節と、`autonomous-flow` の [reference/criteria/irreversible-operations.md](skills/autonomous-flow/reference/criteria/irreversible-operations.md)。
  - mainline への `merge`: 既定は人が打つ。AI が打てる範囲は規範 `branch-workflow`「自律境界」節。
- **`autonomous-flow --autopilot` の包括委任**は、人が与えた事前承認である。及ぶ範囲は `autonomous-flow` の停止境界が決め、範囲の外の操作は、包括委任の下でも都度人に確認する。
- 決定は AgDR（Why-first。正本は `adr.dir` のファイル）。

> CLI verb の正本: CLI（`@shirokuma-library/flow`）。`shirokuma-flow <verb> <number>` を呼ぶ。
