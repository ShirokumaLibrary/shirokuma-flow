# 統合ブランチの段

統合ブランチ（`epic/<親番号>-<slug>`）を使う計画（規範 `branch-workflow`「Plan ケース」の系統 1）と EPIC で、統合ブランチそのものへ書く回の手順。配下の課題を普通に回すだけの回（base が統合ブランチの PR を作る回）は読まなくてよい。

- **目的**: 統合ブランチを作る・既定ブランチへ追従させる・既定ブランチへ入れる PR を作る。
- **完了**: 名指された操作が 1 つ済み、課題のブランチか元の HEAD へ戻った（最終 PR の回は PR のレビューの段へ進んだ）。

統合ブランチへ push してよいのは、下の作成・取り込みと、最終 PR の前に pages の gitlink だけを進める commit 1 つだけで、どれも force なし。履歴を書き換えない。統合ブランチ名は、コマンド行へ載せる前に `^epic/[A-Za-z0-9._/-]+$` に合い、`..` を含まず、単一行であることを確かめる（合わなければ何もせず止まる）。

## 作成（計画）

親の課題の作業セッションが、計画の承認の前に 1 回行う。

1. 名前を `epic/<親番号>-<slug>` とする。`<slug>` は `shirokuma-flow branch name <計画#>` の slug、`<親番号>` は実装サブの直属の親である計画の番号（祖先の課題や EPIC の番号ではない）。
2. `git ls-remote --heads origin '<統合ブランチ>'` が何も返さないことを確かめる。既にあれば作らずに 4 へ。
3. `git fetch origin '<base>'` → `git switch --detach 'origin/<base>'` → `git push origin 'HEAD:refs/heads/<統合ブランチ>'` の順に打ち、元の HEAD へ戻る。
4. 計画本文の「Integration ブランチ」節（無ければ足す）に名前を書く。

## 作成（EPIC）

最初に始まった子の作業セッションが、分離の確かめの中で 1 回行う。

1. EPIC の本文の「Integration ブランチ」節の名前について、番号がその EPIC の番号であることを確かめる。
2. 分離の確かめを、base に mainline を渡して通す。
3. `origin/<mainline>` の先端から `git push origin 'HEAD:refs/heads/<統合ブランチ>'` を打つ。並行して始まった子が先に作っていて拒まれた回は、作り直さず `git fetch origin '<統合ブランチ>'` → `git switch --detach 'origin/<統合ブランチ>'` で移る。
4. base を統合ブランチにして、分離の確かめを打ち直す。

## mainline の取り込み

ADR 候補の PR が mainline に入った後か、統合ブランチの遅れでサブの作業か検査が進まない回に、配下の課題の作業セッションがサブ PR を作る前に行う（規範 `branch-workflow`「統合」）。

`git fetch origin '<統合ブランチ>' '<mainline>'` → `git switch --detach 'origin/<統合ブランチ>'` → `git merge --no-edit 'origin/<mainline>'` → `git push origin 'HEAD:refs/heads/<統合ブランチ>'` の順に打ち、課題のブランチへ戻る。

衝突したら `git merge --abort` で取り消し、解かずに止まる。統合ブランチへは直接 push するので、解いた結果を別の主体が見る段が無いため（`base-merge.md` の 3 区分はここに当てない）。解く手は、「最終 PR」節の mainline との衝突を直すサブと同じで、依頼元に起票してもらう。

## 最終 PR

子が全部 Done で統合ブランチが残った親（計画か EPIC）について、管理セッションが名指した作業セッションが行う。統合ブランチが origin に無い・子に Done でないものがある（`shirokuma-flow issue show <親#>` の `children`）回は、何もせず止まる。ただし、残っているのが PR を伴わないサブだけの回は進む（そのサブの `done` は最終 PR が在ることを前提にする。最終 PR を立てたら、締めの報告でそのサブの番号を挙げて管理セッションに `done` を頼み、merge はその後にしてもらう）。

1. `git fetch origin '<統合ブランチ>'` → `git switch --detach 'origin/<統合ブランチ>'` で先端へ移る。gitlink を進める次の 2 のほかに commit は作らない。
2. pages submodule を持つ構成で、統合ブランチの gitlink が子の push した pages の版より古ければ、gitlink だけを進める commit を 1 つ作る。古くなければ飛ばす。`git diff --name-only 'origin/<統合ブランチ>...origin/<mainline>'`（先に mainline も `git fetch origin` する）に pages submodule のパスが出る回は、mainline の側でも gitlink が進んでいて、ここで進めると最終 PR が衝突する。進めずに止まり、mainline を取り込むサブの起票を依頼元に頼む。
   1. `shirokuma-flow pages expand` の後、clone の中で `git fetch origin` し、運用ブランチ（`shirokuma-flow config get pages.branch`・未設定なら `main`）の先端が、今の gitlink と、子の PR 本文にある pages の sha をすべて祖先に持つことを確かめ、その先端へ `git switch --detach` で移る。持たない回は何もせず止まる。
   2. pages submodule のパスだけを `git add` でステージし、`git diff --cached --name-only` の出力がそのパスの 1 行だけであることを確かめ、detached HEAD のまま `git commit` で commit する（`shirokuma-flow git commit-push` は detached HEAD を拒む）。ほかのパスが出たら commit せずに止まる。続けて `procedure.md` の品質ゲートの段の検査を回し、落ちたら直さず、push せずに止まる。
   3. push の直前に `git diff --name-only 'origin/<統合ブランチ>' HEAD` も同じ 1 行だけであることを確かめ、`git push origin 'HEAD:refs/heads/<統合ブランチ>'` を打つ。拒まれた回（先端が動いた）は force せず、1 からやり直す。
3. skill `committing-and-opening-pr` の「PR 作成」節で、head を統合ブランチ・base を mainline にした PR を作る。既に open な最終 PR があれば作らない。本文の `Closes` は規範 `branch-workflow` の「Closes の書き方（統合ブランチを使う回）」に従う。
4. 閉じる参照を `closes-set.md` の「統合ブランチの最終 PR」のとおり確かめ、PR のレビューの段へ進む。

是正が要る回（`NEEDS_REVISION`・mainline との衝突）は、統合ブランチへ直接直さず、直す内容を締めの報告に書いて止まる。依頼元が親の下に是正のサブを起票し、そのサブ PR が統合ブランチへ入ってから、最終 PR をもう一度名指して渡す。mainline との衝突を直すサブでは、サブの課題のブランチへ `origin/<mainline>` を取り込み、`base-merge.md` の区分で解く（解いた結果はサブ PR のレビューが見る）。
