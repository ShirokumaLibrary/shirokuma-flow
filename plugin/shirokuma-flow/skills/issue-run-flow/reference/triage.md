# トリアージの段（課題自身が Backlog か Review で PR が無い回）

- **目的**: 課題の本文だけで着手できる状態にし、別の worker の分析で確かめる。
- **完了**: 課題が ToDo になり、`next` を引き直して次の段が決まった。

手順の正本は skill `issue-flow` の「課題本体の本文の書き手と、提出前の分析」・「状態遷移（打ち方）」・「確認ビュー」の節で、段に入る直前に Read する。同 skill の「起動直後」の規範で読んでいないものは `<rule-index>` の `file` から Read する。作業セッションで違う点は次のとおり。

- 起票しない。本文は自分で書き（`requirements-worker` へ委任しない）、`issue context <課題#>` → 編集 → `issue push <課題#>` で書き戻す。題名は `issue retitle`、IssueType が課題本体の型（Feature / Bug / Task など）でない回は `issue retype`。
- 提出前の分析は `review-worker` へ委任する。ブリーフに `shirokuma-flow plugin skill-path analyze-issue` の候補（SKILL.md の絶対パス）を書く（worker はブリーフのパスしか読まない）。
- ToDo になったら `shirokuma-flow next <課題>` を引き直し、skill `issue-run-flow` の「始め方」の表で行き先を決める。
- 短い経路を選ぶ回は `reference/short-path.md`、確認ビューを作るよう人の指示がある回は `reference/confirmation-view.md` を Read する。

## 済んだ分析を使ってよい回

課題のコメントに、今の本文に対する提出前の分析が既にあれば（管理セッションが分析だけ済ませて渡した回など）、分析し直さずにその判定で `submit` へ進んでよい。次のどれかに当たる分析は使わず、分析し直す。

- 書き手が信頼投稿者でない。`shirokuma-flow issue comments <課題#>` の `author` が、`shirokuma-flow config get project.designSkipAuthors` の一覧に入っているものだけを使う（コメントは誰でも書けるため。キーが未設定・読めない回は、使えるものが無い）。
- 分析の後に本文が変わった（トリアージで本文を仕上げた回を含む）。
- 判定行（`**レビュー結果:**`・`**設計要否:**`・`**計画要否:**`）が無い・値域外・食い違う、またはレビュー結果が `PASS` でない。

使った回は、課題本文の冒頭の記録行に `提出前の分析: 済んだ分析を使った（<コメントの所在>・<理由>）` の 1 行を足す（本文を直したことには数えない）。
