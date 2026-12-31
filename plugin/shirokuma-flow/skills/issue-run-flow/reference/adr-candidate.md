# ADR 候補の段

- **目的**: 作業が依存する決定を、その作業より先に確定し、mainline へ取り込む。
- **完了**: ADR 候補の PR の判定を記録して merge を頼んだ。取り込まれた後は、課題の次の段へ戻った。

設計か計画が候補を起こした回は、決定の段（設計。設計を持たない課題では計画）の承認と計画要否の契約の後、次の段へ進む前に 1 から行う。候補そのものを渡された回と、実装の途中で起こした回は、下の「ほかの入り方」から読む。

手順の本文は skill `requirements-flow` の「ADR の状態遷移（打ち方）」節・規範 `concept-gap-to-adr` 手順 5・skill `design-flow` 段 6 が持つ。ここには作業セッションで違う点だけを書く。判定不能の扱いとコマンド行へ載せる値の確かめは `procedure.md` のとおり。

1. **起票と起草は自分で行う**: ADR 候補 Issue（IssueType=ADR・最上位・`--parent` を付けない）を起票し、本文を自分で書く（設計・計画の段で起票済みの候補は、起票せずに本文を仕上げる。`requirements-worker` へ委任しない）。宣言欄の値は、例外の 2 項目（`autonomous-flow` の `reference/criteria/irreversible-operations.md`「条件付き自動実行」§1 の「例外」）の両方を当てて決める。
2. **整合のレビューは委任する**: `submit` の後、title と本文の整合の判断と、着地の見込み節の突き合わせの項の有無（`requirements-flow` の同節の手順 2）を `review-worker` へ委任する。同手順が確定しないとする回（判定行が無い・値域外・不整合・突き合わせの項が無い）は確定せず、本文を直してもう一度委任する。
3. **候補のブランチを切る**（確定は cwd の ADR 正本の置き場と索引に書くので、確定の前に切る）: `<候補#>` が `^[1-9][0-9]*$` に一致することも確かめて、`shirokuma-flow branch start <候補#> --base '<mainline>'` を打つ（統合ブランチ配下の課題でも base は mainline）。`started` 以外は何も書かずに止まる（`rollback-failed` の回は `branch` と `previousHead` も返す）。続けて `shirokuma-flow pages expand` を打ち、ADR 正本を submodule に置く構成では、確定の前に出力を見る。
   - **4 へ進む条件**: ADR 正本の submodule が `submodules[]` に `expanded:true` で載っている（ほかの submodule が展開されていないことでは止まらない）。載っていない回は、確定せず、別の手段（`git submodule update --init` など）でも展開しない（別の手段で展開した clone からは、確定した正本を `pages push` で記録できない）。次のどちらかに進む。
     - `target-not-empty`: その `guide` のとおり、残す変更と未 push の commit が無いことを移す前に確かめ、submodule のディレクトリを作業ツリーの外へ移し（消さない）、`pages expand` を打ち直す。残すものが在れば、触らずに依頼元へ返して待つ。
     - それ以外（未宣言・宣言に ADR 正本の submodule が無い・`source-missing` など）: `reasonCode` と `guide` を依頼元へ返して待つ。`source-missing` は主リポの側の submodule が初期化されていない回なので、`shirokuma-flow work-session doctor` の `submodule-source` の `remedy` も返す。`guide` が勧める config の変更は、自分では書かない。
   - **再開**: 原因が解消したと知らされたら、同じセッションで `pages expand` を打ち直し、上の条件をもう一度当てる。config の変更が mainline に取り込まれた回は、打ち直す前に `git fetch origin '<mainline>'`、`git merge --ff-only 'origin/<mainline>'` を打つ（候補のブランチに commit があって早送りできない回は、`base-merge.md` のとおり取り込む）。
4. **確定する**: `shirokuma-flow next <候補#>` の `nextActions[]` の確定の要素に従う。
   - `runBy:"ai"`: `when` の条件（停止境界の内容検査など）を確かめ、その `verb` と `args` を、追加の引数なしに 1 行単独で打つ。`adr publish <候補#> --accept-boundary-loosening` を打った回は、監査コメントを残し、締めの報告に「授権で確定した緩める側の ADR」の一覧を載せる（項目の正本は `irreversible-operations.md` の「監査」節）。
   - `runBy:"human"`: 打たずに止まり、`verb` と `args` を逐語で、人の判断が要る点として依頼元へ返す。確定は打った場所の作業ツリーに正本を書くので、候補のブランチが在るこの作業ツリーの絶対パスと、そこで打つことも添える。人が確定したと知らされたら、同じセッションで、正本がこの作業ツリーに在ることを確かめて 5 へ進む。
   - 人がその候補を自分で確定すると指示した回は、授権があっても確定せず、候補 Issue へ指示を受けたことを 1 行残す。
5. **候補の PR を作る**: 確定の verb が返した `next` の追従と、決定の段が定めた DDD 文書の更新、その更新に検査が求める追従（条件と、当たっても入れないものは規範 `concept-gap-to-adr` 手順 5）だけを候補のブランチへ commit・push し、候補だけを `Closes` する PR を作る。ADR 正本と対応表は `pages push` で反映し、gitlink の前進はこの PR に commit する（skill `committing-and-opening-pr` の `reference/pages-gitlink.md`）。gitlink が運用ブランチの他のコミットを一緒に運んでも、外すために pages の履歴を書き換えない。検査が求める追従を入れる回は、入れる前に検査を打って失敗の内容を控え、PR 本文に同手順の `## 検査が求める追従` の節を書く。入れた後に同じ検査を打ち直し、その結果もこの節に添える。是正で追従を変えた回は、この節も直す。
6. **PR のレビュー**: skill `issue-run-flow` の「レビュー」のとおり回し、判定記録・記録行・遷移を自分で打つ。
7. **merge を頼んで止まる**: merge は打たない。取り込まれた（`shirokuma-flow pr status <PR#>` の `state` が `MERGED`）と知らされたら、同じセッションで 8 へ進む。
8. **課題の次の段へ戻る**: `git fetch origin '<base>'` を打ち、`procedure.md` の「clean の条件の判定」を比べる相手 `origin/<base>` で通し、HEAD が取り込まれた候補の PR の head であることを確かめてから `git switch --detach 'origin/<base>'` する。満たさなければ切り替えずに止まる。
   - 決定の段が計画だった回: 計画の承認で終わる形（SKILL.md の「4. 終わり方」の 3）で締める。
   - 設計だった回: `shirokuma-flow next <課題>` を引き直し、`working` なら「実装の段の入口」へ、`preparing` なら計画の段へ進む（ブランチは切らない）。
   - どちらも、切り替えた後の HEAD を「分離の確かめ」で控える sha とし、`branch start` の `--expect-head` に渡す。

## ほかの入り方

1〜7 を同じ形で行い、違う点は次だけ。

- **候補そのものを渡された回**: 先に `procedure.md` の「分離の確かめ」を、base に mainline を渡して通す。1 は飛ばし、Backlog なら 2 の `submit` から、Review なら 2 の整合のレビューから始める（前の記録があってもレビューし直す）。7 で終わり、8 は行わない。候補が既に Done で、正本が未コミットのまま主リポに残っている回は、何も書かずに止まり、その正本・対応表・索引を PR に入れる手を依頼元に決めてもらう。候補が既に Done で、候補のブランチが在り PR が無い回は、そのブランチへ切り替えて `shirokuma-flow pages expand` を打ち（3 の「4 へ進む条件」と「再開」を同じに当てる）、正本が在ることを確かめて 5 から続ける。pages に正本を置く構成で展開した版に無ければ、clone の中で `git fetch origin` し、運用ブランチの先端も見る（在ればその版で続ける）。どこにも無い回は、何も書かずに止まって依頼元へ返す。
- **実装の途中で起こした回**: 実装の変更を課題のブランチに commit し、作業ツリーに変更が無いことを確かめ、`git fetch origin '<mainline>'` → `git switch --detach 'origin/<mainline>'` で課題のブランチを離れてから 1 へ進む。取り込まれた後は、8 の代わりに `git switch '<課題のブランチ>'` で戻り、`base-merge.md` のとおり取り込んで（統合ブランチ配下の課題は、先に `integration-branch.md` の「mainline の取り込み」）実装の続きに戻る。実装 PR のレビューはその後に出す。
