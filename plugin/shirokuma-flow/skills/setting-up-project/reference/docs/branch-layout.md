# ブランチ構成と mainline への merge の授権

初期セットアップで、ブランチ構成と mainline への merge の授権の要否を人に問い、config・GitHub の既定ブランチ・手元の `origin/HEAD`・主リポの作業ツリーのブランチ・リモートのブランチを、セットアップの PR の取り込みまでに揃える手順。導入済みのプロジェクトで構成を移す順序も持つ。読み手は本 skill を打ったセッションのメインで、SKILL.md の手順 1 の ① が mainline 未確定を返した回と、導入済みの点検で人が構成を移すと決めた回に Read する。

各段の見出しの【】が、その段を行う主体である。

## 語

- **構成 1**: mainline だけを持つ。日常の統合先とリリースの取り込み先が同じブランチ。
- **構成 2**: mainline（日常の統合先）と上流ブランチ（規範 `branch-workflow` の release intake の取り込み先）の 2 段。mainline への merge を AI に授権しても、上流ブランチへの取り込みは人ゲートに残る。
- **セットアップのセッション**: 初期セットアップで、人が `claude -w` で開いて本 skill を打ったセッション。

## どのセッションで行うか

初期セットアップ（mainline の config に `project.number` が無く、管理セッションで `issue create` が通らない回）は、SKILL.md の「誰が何を行うか」の代わりの経路の条件（課題を立てられない回）に当たる。本 skill の手順 1〜8 は、セットアップのセッションが丸ごと行い、人への問いもそのセッションのメインが行う（「人への問いは管理セッションのメインが行う」は課題を立てられる回の分担で、代わりの経路ではそのセッションのメインが問う）。AI が自分でこの経路を選ぶことはしない。

管理セッションで本 skill を打った回は、診断表の ① の対処欄に「人がセットアップのセッションを開いて本 skill を打つ」と書くだけで、構成と授権は問わない。例外は空リポ（下の 0）だけ。

`project.number` は在るが `project.defaultBranch` が無い回は、代わりの経路に当たらない（課題を立てられる）。下の「導入済みのプロジェクトで構成を移す順序」で `changing-config` を回す。GitHub の既定ブランチが CLI の既定の mainline 名と違うと `work-session open` が `mainline-mismatch` で止まり作業セッションを開けないので、その回は `work-session doctor` の結果を止まる理由として人へ返し、skill `implement-flow` の `reference/docs/issue-run.md` の「使えない回は人が作業セッションを開く」に従う（そこでも止まれば理由を人へ返す）。

## 初期セットアップの順序

### 0. 空リポの前段【管理セッションのメインと人】

空リポは `git ls-remote --heads origin` が 0 件であることで見分ける（`project.defaultBranch` が未設定の間は ⑦ が `unknown` を返すので、⑦ の値では見分けない）。`claude -w` はコミットの無いリポで作業ツリーを作れないので、セットアップのセッションより前に次をこの順で行う。

1. 管理セッションのメインが、下の 1 の問い 1（構成）と問い 2（mainline の名前）を同じ形で問う。
2. ⑦ の空リポの行のコマンドに、選ばれた名前を埋めて人に示す。
3. 人が手元の clone で `!` を付けて打つ（保護ブランチになるブランチの初回の作成は人の操作にする）。
4. 人がセットアップのセッションを開き、本 skill を打つ。そのセッションの 1 の問い 2 は、origin の唯一のブランチを候補にした確かめになる。

### 1. 問い（手順 1 の診断の後）【セットアップのセッションのメイン】

AskUserQuestion で、次をこの順に問う。

1. **構成**: 構成 1 と構成 2 を同じ重さで並べ、構成 2 に推奨の表示を付ける（授権を置いても上流ブランチへの取り込みは人に残るため）。
2. **mainline の名前**: 名前の候補は CLI と実物から引き、本 skill の側から具体名を持ち込まない。既定は `shirokuma-flow config keys project.defaultBranch` の `unset` から引く。空リポで 0 を済ませた回は origin のブランチを候補にする。
3. **上流ブランチの名前（構成 2 だけ）**: 既存の履歴がある回は、今の GitHub の `default_branch`（`gh api repos/{owner}/{repo} --jq .default_branch`）を候補にする。mainline と同じ名前が選ばれたら、別の名前を問い直す。
4. **mainline への merge の授権の要否**: 置く・置かないを中立に並べ、どちらにも推奨を付けない。答えが無い・曖昧な回は「置かない」として進める。問うことは、点検の段の「授権キーは AI から勧めない」の外にある（勧めるのではなく、人の選択を受けて後の依頼の形を示すだけ）。授権キーを書くのは、人の依頼で起動した `changing-config` だけである（下の 6）。

名前は人の回答と git の ref 名に由来する外部の値なので、英数字と `.` `_` `/` `-` だけでできていて、`-` と `/` で始まらず、`..` を含まない 1 行の値だけを使い、外れた値は使わずに問い直す。人に示すコマンドでは、名前を含む引数を単一引用符で囲む。状況確認モード（不足ゼロで終わる経路）では問いも書き込みもせず、未確定であることを診断表に残す。

### 2. ブランチと GitHub 側の作業（手順 3〜4）【人】

ブランチと GitHub 側の作業は、手順 3 の人の作業 Issue に雛形の節 F を入れて頼み、手順 4 で人が済ませて Issue を close するのを待つ（その場の案内と二重にしない）。

先に `git ls-remote --heads origin '<mainline>'`（構成 2 は上流ブランチも）と今の GitHub の `default_branch` を読み取りで引き、origin にまだ無いブランチだけを作る作業として節 F に入れる（`project.defaultBranch` が未設定の間は ⑦ が `unknown` を返すので、⑦ の値では無いことを確かめない）。既に在るブランチへは push しない（拒否されるか、既存のブランチが動く）。節 F に入れる作業:

- mainline が無い回: 今の既定ブランチの先端から mainline を作る push（⑦ の既存履歴の行のコマンド）。
- 構成 2 で上流ブランチが無い回: 上流ブランチを作る push。作る元は、今の既定ブランチがあればその先端、空リポ（0 で mainline だけを作った回）なら mainline の先端。上流ブランチに今の既定ブランチの名前が選ばれた回は、今の既定ブランチをそのまま上流ブランチとして残し、作業は要らない。
- 今の `default_branch` が mainline でない回: GitHub の `default_branch` を mainline にする（UI）。
- 手元の `origin/HEAD` が mainline を指していない回（`git symbolic-ref --short refs/remotes/origin/HEAD` が `origin/<mainline>` を返さない回。空リポで 0 を済ませた回は `origin/HEAD` がまだ無いのでここに当たる）: `git remote set-head origin --auto`。上の切り替えをした回は、切り替えの後に打つ。

mainline も上流ブランチも在り、`default_branch` と手元の `origin/HEAD` が既に mainline の回（構成 1 で今の既定ブランチの名前を選んだ回など）は、この段の作業は無く、節 F を入れる理由にならない。

push と `git remote` は人が `!` を付けて打つ。close を受けたら、`git ls-remote --heads origin '<mainline>'`（構成 2 は上流ブランチも）が返ることと、`default_branch` が mainline であることを読み取りで確かめる。

### 3. 書く段（手順 5〜8）【セットアップのセッションのメイン】

2 の確かめの後に、`git fetch origin` で `origin/<mainline>` を取ってから、書く段のブランチを `origin/<mainline>` から切る（mainline の作成より前に作業ブランチを切らない。理由は ⑦ の表の下の段落）。`shirokuma-flow config set project.defaultBranch '<mainline>'` を打つ（既定の名前を選んだ回も書く）。手順 5〜8 の書き込みと同じ 1 本のセットアップの PR に入れ、base は mainline を明示する。PR 本文の BLUF の `代わりの経路: <理由>` は SKILL.md の条件の文言のまま書く。この PR は授権の射程のキーを変えるので、merge は人が行う。

### 4. 主リポの作業ツリーを mainline へ【人】

PR が取り込まれたら、人が主リポの作業ツリーで `! git switch <mainline>` と `! git pull` を打つ。`work-session open` は主リポの作業ツリーの config の `project.defaultBranch` を `origin/HEAD` と比べるので、作業ツリーが前の既定ブランチのままだと `mainline-mismatch` で止まる。

### 5. 揃ったことの確かめ【どちらのセッションでも・読み取り】

`shirokuma-flow project doctor` の `mainline`・`origin-head`・`repository-settings`（`default_branch`）と、`shirokuma-flow work-session doctor` を読む。`missing` / `unknown` があれば返った `remedy` を人に示す。最初の作業セッションは、ここが揃ってから開く。

### 6. 授権（1 の問い 4 で置くと答えた回）【人と管理セッションのメイン】

セットアップのセッションは授権キーを書かない。締めの報告に、5 の後に人が管理セッションで述べる依頼の形（例: 「`project.mainlineMergeAuthorizedFor` を `ai` にして」）を示す。管理セッションのメインは、その会話で人が直接述べた依頼を受けて `changing-config` を起動する。1 の問い 4 の答えは依頼に数えない（別の会話の答えだから）。

## 導入済みのプロジェクトで構成を移す順序

点検の段では何も書かない。人が構成を移すと決めた回に、この順序を示す。

1. `changing-config` で `project.defaultBranch` を新しい名前へ変える PR を前の mainline 宛てに出し、人が取り込む。取り込む前に、その PR を作った作業セッションを含めて、開いている作業セッションをすべて閉じる（取り込んだ後は 2 の終わりまで、作業セッションの読む mainline と GitHub の既定ブランチが食い違う）。
2. 間を空けずに、人が新しい mainline を前の mainline の先端から `!` で作り、GitHub の `default_branch` を切り替え、`! git remote set-head origin --auto` を打ち、主リポの作業ツリーで `! git switch <新しい mainline>` と `! git pull` を打つ。1 から 2 の終わりまでの間は `work-session open` が止まるので、作業セッションを新しく開かない。
3. `shirokuma-flow project doctor` と `shirokuma-flow work-session doctor` で揃ったことを確かめる。
4. 授権を置くなら、人が管理セッションで依頼し、`changing-config` を新しい mainline 宛てに回す（授権は mainline の config から読まれるので、移した後に置く）。

## 倒れる向き

この手順を守らせる機械段は無い（fail-open）。揃っていないことは 5 の doctor と、`work-session open` の `mainline-mismatch` / `config-unreadable` で目に見える形で止まる。授権の問いへの答えが曖昧な回は、授権を置かない側に倒す。
