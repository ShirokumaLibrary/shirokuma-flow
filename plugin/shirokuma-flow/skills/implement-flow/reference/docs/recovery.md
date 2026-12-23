# 中断からの再開

- **目的**: 途中で切れた作業を、済んだ段を重ねず、未完の段を飛ばさずに続ける。
- **完了**: 再開する段が決まり、その段の手順書で続けている。

## 再開する段の決め方

1. `shirokuma-flow status <n>` を引く。既に `In progress` なら `begin` を打ち直さない。
2. 控えのファイルや手元の一覧ではなく、下の表の実状態で、最初の未完の段を決める（`orchestration-discipline` C2）。完了を実状態で確かめられない段は、未完として回し直す（品質ゲートの段は git や PR に残らないので、報告表の行と sha で見る）。
3. その段の手順書を読み直して続ける。

同じ段の回復が 2 回続けて失敗したら、現在の状態を依頼元へ返して止まる。

| 段 | 見るもの | 続け方 |
|---|---|---|
| 実装 | `git status`・`git diff`・プロジェクトのテストコマンド | 既存の変更を活かして `coding.md` から続ける |
| 品質ゲート | `.shirokuma/tmp/finalize-<課題#>.md` の `pending` 行・`headSha` が今の head か・`git log --oneline -3` | `finalize.md` で残りの段から通す（head が変わっていれば全段） |
| commit / push | `git status`・`git log --oneline origin/{branch}..HEAD` | skill `committing-and-opening-pr` の「コミット」節 |
| PR 作成 | `shirokuma-flow pr list --head {branch}` | 無ければ同 skill の「PR 作成」節。在れば作らない |
| レビュー以降 | PR の判定記録が今の head と合うか | `review-flow` の手順 1 から |

`shirokuma-flow lint areas` の終了コード `2` は「違反があった」ではなく「監査できなかった」。JSON 出力（`--format json`）の `skipReasonId` で原因を見てから打ち直す。

## 実装サブを In progress から再開する

`next <サブ>` が `working` / `sub_started` を返した回の入口。`<n>` はそのサブの番号。

1. `begin` は打たない。課題のブランチ（`shirokuma-flow branch name <n>`）があればそれへ切り替える。
2. 上のとおり再開する段を決めて続ける。
3. PR を伴わないサブ（SKILL.md「PR を伴わないサブの終端」）は、成果物（GitHub 上のアイテム）を見る。在れば同節で終端し、無ければ作成から続ける。在るか判定できなければ `done` せずに止まる。
