# GitHub リポジトリ設定の期待値（正本）

flow が前提にする GitHub リポジトリ設定の期待値と、判定の読み方。診断 ⑧ と、人の作業の Issue（`../templates/setup-tasks.md` 節 F）で使う。ON/OFF と必須/推奨は、下の表の値で読む（節 F には同じ表が入っている）。

## 取得（読み取りだけ）

```
gh api repos/{owner}/{repo} --jq '{default_branch,allow_merge_commit,allow_squash_merge,allow_rebase_merge,delete_branch_on_merge}'
```

機械で判定できるので、`unknown` にせず充足か不足を出す。設定を変えるのは人が UI で行う。

## 期待値表

<!-- FROZEN-BEGIN: 期待値表 -->

| API フィールド | UI ラベル（Settings → General → Pull Requests） | 期待値 | 必須/推奨 | 不充足で壊れるもの |
|---|---|---|---|---|
| `allow_merge_commit` | Allow merge commits | `true` | **必須** | `merge` verb が動かない（未観測・仕様からの推論）。flow の merge は `mergePullRequest` を `mergeMethod` 未指定で発行するため GitHub 既定の MERGE（merge commit）が使われる |
| `allow_squash_merge` | Allow squash merging | `false` | 推奨 | 統合ブランチの取り込みで mainline に別 SHA が載り、統合元が未マージ扱いのまま残る（次のリリース PR が毎回全履歴 diff になる） |
| `allow_rebase_merge` | Allow rebase merging | `false` | 推奨 | 同上（別 SHA が載る） |
| `delete_branch_on_merge` | Automatically delete head branches | `false` | 推奨 | mainline を head とする PR で GitHub 側が head を消しうる（flow 側の head 削除ガードは GitHub の自動削除を止められない） |
| `default_branch` | Settings → General → Default branch | config `project.defaultBranch` と一致 | 推奨 | GitHub が closing 参照を作らず（closing keyword の関連付けは default_branch 宛 PR にしか作られない）、PR 本文フォールバックに全依存する |

※ 表の UI ラベルは `default_branch` 行だけ別セクション（Settings → General → Default branch）。他の 4 行は Pull Requests セクションにある。

> ⚠️ 取り違え注意: `Allow merge commits`（必須で ON）と `Allow rebase merging`（推奨で OFF）は UI 上で隣り合う。片方を OFF にするつもりで取り違えると merge commit だけが無効になり `merge` verb が止まる。上の表を一行ずつ突き合わせて、3 つのチェックボックスの ON/OFF をすべて確認する（「どれを OFF にするか」だけを見て操作しない）。必須は `allow_merge_commit` の 1 項目だけで、残りは推奨——表の「必須/推奨」列を見て、推奨を必須と読み替えない（squash / rebase 運用のプロジェクトを排除しないため）。

<!-- FROZEN-END -->

## 判定

- 必須（`allow_merge_commit`）の不充足は不足。人の作業の Issue に含め、セットアップ完了としない。
- 推奨の不充足は警告。項目と、壊れるもの（右端の列）を添えて報告する。完了は妨げない。
- 推奨の不充足を承知で進める判断は、Issue か完了報告に残す。

## ブランチ保護（可否を判定し、選べなければ判断を記録する）

```
gh api repos/{owner}/{repo}/branches/{mainline}/protection
```

`{mainline}` は config `project.defaultBranch`。未設定の回は、診断 ① で決めてから測る（既定の名前で測らない）。403 をすべて「失敗」と、404 をすべて「未設定」と読まず、次の 5 通りに分ける。

| 応答 | 読み方 | 次手 |
|---|---|---|
| 200（保護あり） | 保護が設定されている | 内容をそのまま報告する（flow は保護ルールの中身に期待値を持たない） |
| 404 かつ本文が `Branch not found` 以外 | 保護は設定できるが未設定 | 保護を設定するか否かを人に決めてもらう（設定は人の UI 作業） |
| 404 かつ本文が `Branch not found` | 判定不能（mainline 未作成）。ブランチ自体が無いので、保護の可否は測れていない | ⑦（mainline ブランチ）の作成後に測り直す。「保護は設定できる」と読まない |
| 403 かつ本文が `Upgrade to GitHub Pro or make this repository public` | この環境では選べない（private ＋無償プラン）。失敗ではない | 下記 3 択を人に提示し、選んだ結果を記録させる |
| それ以外のエラー（上記以外の 403・401・5xx 等） | 判定不能（その他）（トークン権限・障害の可能性） | 充足とも不足とも読まず「判定不能（その他）」と報告する。括弧まで含めて書く（`判定不能` だけだと「mainline 未作成」と区別できない） |

応答の区分（200 / 404 / 403-Pro / 判定不能（その他））と API の原文メッセージは、節 F の作業 3 へ転記する（人は Issue だけを見て選ぶ）。「判定不能（mainline 未作成）」の回は作業 3 を外して起票し、close の後に測り直す。

3 択（`Upgrade to GitHub Pro...` の場合に人へ出す）:

- (a) GitHub Pro へ上げてブランチ保護を使う
- (b) リポジトリを public 化してブランチ保護を使う — ⚠️ 不可逆（全コミット履歴と `.shirokuma/` 配下の内部記録が公開され、非公開へ戻しても一度公開された内容は取り消せない）。AI は実行しない（人が判断・操作する）
- (c) 機構による強制を諦め、規律＋ hook 層で担保する

どれを選んだかを Issue に残す（理由: 記録が無いと、気づいていないのか許容したのかを後で区別できない）。AI は判定と 3 択の提示までで、(a)(b)(c) のどれも自分で実行しない。
