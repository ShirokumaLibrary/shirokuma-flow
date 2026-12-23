# 人間作業 Issue 雛形（GitHub 初期セットアップ）

> AI 向け: `<!-- INCLUDE-IF: ... -->` が指す診断で不足だった節だけをコピーして Issue の本文に組み、`{org}` / `{repo}` / `{flow-account}` を実値に置換する（節 H を含める回は `{marketplace-repo}` / `{marketplace}` も。決め方は節 H）。採用した節の完了条件を、末尾の「## 完了条件」に集める。

---

<!-- INCLUDE-IF: 診断 ② org IssueType が不足/無効（issuetype-check に差分あり）-->
## 節 A: org の IssueType を整える（追加＋既定型の説明調整）

CLI は、課題の種別（EPIC・課題・設計・計画など）を、主に GitHub の IssueType から判定する。`https://github.com/organizations/{org}/settings/issue-types` で 11 型すべてを以下に揃える（org レベル共有・同 org の他リポは設定済みなら不要）。

| IssueType | 軸 | 操作 | 説明（Description に設定） | 色 |
|-----------|----|------|--------------------------|-----------|
| `Feature` | nature | **既定型・説明のみ確認/調整（色は変えない）** | 新機能・機能追加 | BLUE（既定） |
| `Bug` | nature | **既定型・説明のみ確認/調整（色は変えない）** | 不具合の修正 | RED（既定） |
| `Task` | nature | **既定型・説明のみ確認/調整（色は変えない）** | 雑多な作業タスク | YELLOW（既定） |
| `Plan` | role | 新規追加 | 計画 Issue（kind=plan・実装の段取りを決める） | PURPLE |
| `Design` | role | 新規追加 | 設計 Issue（kind=design・1 課題に 1 つ） | PURPLE |
| `Chore` | nature | 新規追加 | 雑務・保守（依存更新・設定作業） | GRAY |
| `Docs` | nature | 新規追加 | ドキュメントの作成・更新 | GREEN |
| `Research` | nature/継続 | 新規追加 | 調査（継続型・子全 Done でも親を自動 close しない） | GREEN |
| `Evolution` | nature | 新規追加 | 既存機能の進化・改善 | BLUE |
| `EPIC` | 構造/継続 | 新規追加 | 束ね親（継続型・子全 Done でも自動 close しない） | ORANGE |
| `ADR` | 決定 | 新規追加 | ADR 候補 Issue（審議→approve で ADR 正本ファイルへ確定） | PURPLE |

- **色の基準**（既定 3 型の色を軸に意味で揃える）: BLUE=価値を作る（Feature/Evolution）・RED=問題を直す（Bug）・YELLOW=実行作業（Task）・GRAY=保守雑務（Chore）・GREEN=知識を増やす（Docs/Research）・PURPLE=意思決定/役割文書（Plan/Design/ADR）・ORANGE=構造/束ね（EPIC）・PINK=人への依頼（HumanTask）。
- 既定の `Feature` / `Bug` / `Task` も、説明が空か不適切なら上表に合わせる（型が無い org なら追加する）。説明はトリアージで型を選ぶ材料になる。
- **任意の 1 型 `HumanTask`**（人への依頼・色は PINK・説明例「AI が人に頼む操作。人が済ませて閉じるか、Review にして AI に確かめさせる」）: 足すと、AI が人に頼む操作（merge・公開・設定の変更など）が `shirokuma-flow issue human-task` でこの型の Issue になり、人は `is:open type:HumanTask` で自分のやることを探せる。用が済んだ依頼は、人が閉じるか、Status を Review にする（AI が確かめて閉じる）。
  - 足すときは config の `issueTypes.topLevel` にも `HumanTask` を足す（close の後に AI が `shirokuma-flow config set` で書く。足さないと起票が止まる）。
  - 足さない org では、題名の接頭辞 `人への依頼:` で起票され、`is:open "人への依頼:" in:title` で探せる。`shirokuma-flow project issuetype-check` は推奨欄（`recommendedMissing`）に出すだけで、不足に数えない。

完了条件: `[ ] org の IssueType 11 型を揃えた（8 型追加＋既定 3 型の説明確認/調整）`（`HumanTask` は任意で、完了条件に含めない）

---

<!-- INCLUDE-IF: 診断 ① config の number 未設定（Project がまだ無い）-->
## 節 B: Project を手動で作成＋Status を 6 値に整形

> Project の作成と Status の整形は人が UI で行う。API で作ると既定の view やワークフローと競合し、option ID が変わると保存済みの view と item の Status が壊れる。

1. `https://github.com/orgs/{org}/projects` → New project → Table view で空のプロジェクトを作成。
2. **Status フィールドを 6 値に整える**（同じ画面の Status フィールド設定で）:

   | Status | 操作 | 意味 | 色 |
   |--------|------|------|-----|
   | `Backlog` | 既定の `Todo` を改名（削除しない・色を GREEN→BLUE に変更） | 未着手・トリアージ前 | BLUE |
   | `ToDo` | 新規追加（D 大文字・色は GREEN＝既定 Todo の色を引き継ぐ） | 承認済み・着手可 | GREEN |
   | `In progress` | 既定の `In Progress` を改名（p 小文字・色は既定のまま） | 作業中 | YELLOW |
   | `Blocked` | 新規追加 | 依存待ち・停止中 | RED |
   | `Review` | 新規追加 | 承認・取り込みの判断待ち（Issue の `approve`〔既定は AI。人が確認しながら進めるよう指示した回は人〕/ PR の `merge`〔既定は人ゲート〕）。人への依頼（`HumanTask`）では、人が AI に確かめて閉じさせる合図 | ORANGE |
   | `Done` | 既定のまま（色も既定の PURPLE のまま） | 完了 | PURPLE |

   > ⚠️ `Todo` は「削除して Backlog を追加」ではなく改名してください。組み込みワークフロー "Item added to project" が最初の option を追跡しているので、削除して新設すると、自動追加された item が `Backlog` で入らなくなります。
3. プロジェクト番号（URL の `/projects/<N>` の `N`）を控える。

完了条件: `[ ] Project を UI で手動作成した（Table view）` / `[ ] Status を 6 値に整えた（Todo→Backlog 改名・ToDo/Blocked/Review 追加・In Progress→In progress 改名）` / `[ ] Project 番号をこの Issue にコメントで共有した`

---

<!-- INCLUDE-IF: 診断 ③ 疎通エラー（Project アクセス不可）or unknown（collaborator は機械判定不可・確認として常に含めてよい）-->
## 節 C: Project の collaborator を登録

> Projects v2 は自前の collaborator の一覧を持つ。repo の write 権や org メンバーでも、Project に個別に追加されていないと読み書きできない。CLI では判定できないので、人が確かめる。

- Project の Settings → Manage access で、flow を実行するアカウント `{flow-account}` を Write 以上で追加する。
- トークンには `project` OAuth scope も要る（`read:project` だけでは起票や状態遷移の書き込みで落ちる）。付与は `gh auth refresh -h github.com -s project`。

完了条件: `[ ] Project の Manage access で {flow-account} を Write 以上で登録した（project scope も確認）`

---

<!-- INCLUDE-IF: 診断 ⑥ pages が未整備（pages.baseUrl 未設定 or .gitmodules に pages submodule が無い）-->
## 節 E: pages（確認用 HTML 公開基盤）の導入

確認用 HTML の公開先（非公開・認証の下の内部プレビュー）を用意する。人の作業は、pages 用リポと配信手段の用意、その URL の共有まで。submodule の追加・config の記入・疎通確認は AI が引き取る。

1. **pages 用リポジトリを、初期コミット入り・非公開で作成する**: org 配下に独立したリポを作る（例: `{org}/{repo}-pages`）。空リポでは `git submodule add` が成立しないので、次のどちらかで初期コミットごと作る。

   - **GitHub の Web UI**: 作成画面で「Add a README file」にチェックを入れる。
   - **`gh` CLI**: `gh repo create {org}/{repo}-pages --private --add-readme`

   > ⚠️ 親リポの中で clone しない（親リポ直下に余計なディレクトリが残る）。

   作成したリポの clone URL を、この Issue にコメントで共有する。
2. **確認ビューの配信手段を用意する**: `.shirokuma/pages/` の作業ツリーを read-only でそのまま配信し、認証を掛けた URL で閲覧できるようにする。手段はプロジェクトが選ぶ。満たす条件は規範 `pages-preview-infra` の「配信手段がまだ無いとき（可搬な骨子）」が正本。決まった URL をこの Issue にコメントで共有する。恒久の URL が決まる前でも、一時の URL で先へ進める。
3. （人の作業ではない。Issue の close 後に AI が行う）`git submodule add '<pages-repo-url>' .shirokuma/pages` と `shirokuma-flow config set pages.baseUrl '<URL>'` を打ち、共有アセット（配信先の `/assets/style.css`）が開けることを確かめる。手順と値の確かめ方は `setting-up-project` スキルの手順 7。

完了条件: `[ ] pages 用リポを作成し（非公開・初期コミット入り）その clone URL をこの Issue にコメントで共有した` / `[ ] 配信手段を用意し、閲覧 URL をこの Issue にコメントで共有した`

### 付録: 項目 3 が成功したことの確かめ方（AI 側の検証）

コミットの前は GitHub の画面に何も現れないので、画面で「submodule になっていない」と判断しない。ローカルで次を見る。

```bash
git submodule status .shirokuma/pages   # gitlink の SHA と (heads/<branch>) が出る
git ls-files -s .shirokuma/pages        # mode が 160000（gitlink）である
file .shirokuma/pages/.git              # ディレクトリではなく「gitdir: ...」を含むファイルである
ls -d *-pages pages 2>/dev/null         # 何も出なければよい（出たら誤って作られたクローン）
```

---

<!-- INCLUDE-IF: 診断 ⑧ リポジトリ設定が不足（必須項目の不充足。ほかの理由で課題を立てる回は、推奨項目の不充足とブランチ保護の可否が未判断も）、または ../docs/branch-layout.md の段 2 がブランチと既定ブランチの作業を求める回（その回は下の作業 0 を含める）-->
## 節 F: GitHub リポジトリ設定を揃える＋ブランチ保護の可否を決める

リポジトリ設定は `gh api` で読めるが、変更は人の UI 作業（Settings → General）。

### 期待値表

必須の項目を満たさないとセットアップ完了にならない。推奨の項目は別方針（squash 運用など）なら外してよいが、外すと壊れるもの（右端の列）を承知したうえで、この Issue にコメントで残す。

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

### 作業

<!-- AI: 作業 0 は ../docs/branch-layout.md の段 2 に当たる回だけ含め、{mainline}・{upstream} と {upstream-source}（構成 2 だけ）・{current-default}（今の既定ブランチ）を 1 の問いと段 2 の読み取りで決めた値に埋める。作業 0 は origin にまだ無いブランチを作る行と、今の既定ブランチが {mainline} でない回の切り替えの行と、手元の origin/HEAD が {mainline} を指していない回（空リポで前段を済ませた回を含む）の set-head の行だけを残す。作業 0 を含める回は config の project.defaultBranch がまだ書かれていない（書くのは節 F の close の後）ので、作業 2 と完了条件の 4 つ目の「config の project.defaultBranch」を「{mainline}」に読み替えて埋める。当たらない回は作業 0 と完了条件の先頭の 2 つを消す。 -->

0. ブランチと既定ブランチを用意する（コマンドは手元の clone で、Claude Code のセッションでは先頭に `!` を付けて打つ）。
   - mainline が無い回: `git fetch origin && git push origin 'refs/remotes/origin/{current-default}:refs/heads/{mainline}'`
   - 構成 2 で上流ブランチが無い回: `git fetch origin && git push origin 'refs/remotes/origin/{upstream-source}:refs/heads/{upstream}'`（`{upstream-source}` は今の既定ブランチ、空リポで前段に mainline だけを作った回は `{mainline}`。上流ブランチに今の既定ブランチの名前を選んだ回はこの行を消す）
   - Settings → General → Default branch を `{mainline}` に切り替える。
   - `git remote set-head origin --auto` を打つ（Default branch を切り替えた回は切り替えの後に）。

1. `{repo}` の Settings → General → Pull Requests を開き、上の期待値表と一行ずつ突き合わせて設定する。
2. Settings → General → Default branch が `config.yaml` の `project.defaultBranch` と一致しているか確認する（不一致なら合わせる。合わせない判断ならその理由をコメントで残す）。
3. <!-- AI: 応答区分が「判定不能（mainline 未作成）」の回は、作業 3 と完了条件の最後の 1 つを消す（close の後に測り直す）。 -->ブランチ保護の可否を見て、判断を記録する。AI が読み取りで判定した結果（表は `../criteria/repository-settings.md`）は次のとおり。

   <!-- AI: 診断 ⑧ で得たブランチ保護の判定結果を次の 2 行に転記してから起票する（応答区分と API の原文メッセージ）。プレースホルダを残したまま起票しない。 -->

   - **応答区分**: 【200 保護あり / 404 未設定 / 403 Pro 未加入 = この環境では選べない / 判定不能（その他） のいずれかを転記】
   - **API 原文メッセージ**: 【`gh api` の応答本文をそのまま転記（200 の場合は保護内容の要点）】

   403 Pro 未加入（この環境では選べない）だった場合は、次から 1 つを選んでこの Issue にコメントで記録する。

   - (a) GitHub Pro へ上げてブランチ保護を使う
   - (b) リポジトリを public 化してブランチ保護を使う — ⚠️ 不可逆（全コミット履歴と `.shirokuma/` 配下の内部記録が公開され、非公開へ戻しても一度公開された内容は取り消せない）。人が判断・操作する（AI は実行しない）
   - (c) 機構による強制を諦め、規律＋ hook 層で担保する

完了条件: `[ ] {mainline}（構成 2 は {upstream} も）が origin に在る（git ls-remote --heads origin で返る）` / `[ ] Default branch を {mainline} にし、git remote set-head origin --auto を打った` / `[ ] リポジトリ設定を上の期待値表と一行ずつ突き合わせて設定した（必須項目を満たし、外した推奨項目はコメントに残した）` / `[ ] Default branch を config の project.defaultBranch と一致させた（or 不一致のまま進める理由をコメントした）` / `[ ] ブランチ保護の判定結果（応答区分）を確認し、それに対する判断（(a)/(b)/(c) or 保護を設定した）をコメントで記録した`

---

## 節 G: Claude Code の permission を置く（`.claude/settings.json`）

<!-- INCLUDE-IF: 診断 ⑩ permission が不足（tracked な .claude/settings.json が無い／通常 push が allow に無い／force 3 変種が ask・deny で明示されていない）-->

この作業は人が行う。permission は AI の実行境界そのものなので、AI は診断と検証だけを行い、値は書かない。

### なぜ要るか

- 通常の `git push` が `allow` に無いと、Claude Code は push のたびに確認を出す。「AI が自律的に進めない」と見え、設定の不足だと気づきにくい。
- `permissions` はコマンド文字列の前方一致で評価される（優先は deny > ask > allow）。広い `Bash(git push:*)` は、明示していない force 変種を飲み込む。だから 3 変種すべてと `--mirror` / `--delete` / `-d` を `ask`（または `deny`）に書く。1 つでも欠けると、その形だけが確認なしで実行されうる。
- `ask` は禁止ではなく人への委任である。`deny` にすると、人が必要と判断した force push まで実行できなくなる。

### permission が覆えるもの・覆えないもの

- permission は二次 / 三次の層である。
  - フラグ形（`--mirror` / `--delete` / `-d`）は、`push` の直後に置いた語順なら permission で覆える。
  - 語順を変えたフラグ形・refspec 形・宛先を書かない形は permission では覆えない。例: `git push origin --delete x`・`git push origin x --force`・`git push -u -f origin x`／`git push origin +main`（強制更新）・`git push origin :branch`（削除）／`git push`・`git push origin HEAD`。
- `--prune` も remote の ref を消すが、設定例には入れていない。止めたい回は `ask` に `Bash(git push --prune:*)` を足す（効くのは `push` の直後に置いた語順だけ）。
- 覆えない形を止めるのは PreToolUse hook 層である。本セットアップは hook 層の導入を必須にしていない。入れ方は節 H の `shirokuma-hooks`。入れない場合は、上の 3 形が確認なしで実行されうることを承知して進める。本節の完了を、破壊的な push が全部止まることと読まない。

### 作業

1. `{repo}` のルートに `.claude/settings.json` を作る（tracked＝git の追跡下に置く）。既に在るなら `permissions` を下記に合わせて追記する。

   <!-- FROZEN-BEGIN: 設定例 -->

   ```jsonc
   {
     "permissions": {
       "allow": ["Bash(git push:*)"],
       "ask": [
         "Bash(git push --force:*)",
         "Bash(git push -f:*)",
         "Bash(git push --force-with-lease:*)",
         "Bash(git push --mirror:*)",
         "Bash(git push --delete:*)",
         "Bash(git push -d:*)"
         // プロジェクト固有の外向き操作をここに追記（例: 配信スクリプト）
       ],
       "deny": []
     }
   }
   ```

   <!-- FROZEN-END -->

   `//` で始まる行は落とす（追記する場所の案内で、Claude Code が JSON のコメントを受け付けるかは確認できていない）。壊れた JSON はエラーも出ずに `permissions` ごと無視されるので、コミットした後に新しいセッションを開き、`/permissions` に上の規則が載っていることを確かめる。この Issue の close の後に AI も `shirokuma-flow project doctor` の `permission` が `ok` になることを確かめるが、`ok` でも Claude Code が読み込めたことにはならない（doctor は壊れた形も寛容に読む）。

2. プロジェクト固有の外向き・不可逆な操作（配信スクリプト・本番デプロイ等）があれば `ask` に足す。何を足すかはこのリポが決める。
3. `.claude/settings.local.json` に書かない。通常は git の追跡外で、他の環境・他の人・他の checkout に効かない。local 側には環境固有の値だけを残す。追跡されているかは `git ls-files --error-unmatch .claude/settings.json` で確かめる（`git check-ignore` では分からない）。
4. `.claude/settings.json` をコミットし、mainline へ入れてから Issue を close する（手元の commit だけでは、AI の確かめに届かない）。

完了条件: `[ ] .claude/settings.json を作成（または追記）し、通常 push を allow・上の設定例の ask 6 変種（force 3 ＋ --mirror / --delete / -d）をすべて ask に置いた` / `[ ] プロジェクト固有の外向き操作を ask に追記した（無ければ「無し」とコメント）` / `[ ] .claude/settings.json をコミットし、mainline へ入れた`

> permission の設定例・覆える形と覆えない形・置くファイルは本節が正本。何を AI が行い何を人に渡すかは、配布物の規範 `permission-boundary` が持つ。

---

## 節 H: Claude Code の共有設定を置く（プラグイン・hooks・config の直接編集の `deny`）

<!-- INCLUDE-IF: 編成モードで起票する回に、追跡された .claude/settings.json に下の設定例の項目が揃っていない（project doctor はこの節の項目を見ない・不足ゼロ判定に数えない）-->

この作業は人が行う。節 G と同じく、AI は `.claude/settings.json` を書かない。節 G と同じファイルへ書き足す。

### なぜ要るか

- プラグインの有効化を共有設定に置かないと、clone した人ごとに手で入れることになり、入れ忘れると skill も agent も無い状態で作業が始まる。
- `shirokuma-hooks` を入れないと、節 G の permission で覆えない破壊的 push が止まらない。
- 設定ファイル（`config.yaml`）の値は `changing-config` スキルの経路で変える。`deny` は、AI の編集ツールによるうっかりした書き換えを止める。

### 置換する値（起票前に AI が埋める）

- `{marketplace-repo}`: プラグインを配る配信 repo の `owner/repo`（`claude plugin marketplace add` に渡す値）。
- `{marketplace}`: その配信 repo の `.claude-plugin/marketplace.json` の `name`。
- 確かめられない回は推測で埋めず、プレースホルダを残して「登録したマーケットプレースの名前と repo を確かめて埋める」と書き添える。

### 設定例

```json
{
  "extraKnownMarketplaces": {
    "{marketplace}": {
      "source": { "source": "github", "repo": "{marketplace-repo}" }
    }
  },
  "enabledPlugins": {
    "shirokuma-flow@{marketplace}": true,
    "shirokuma-hooks@{marketplace}": true
  },
  "permissions": {
    "deny": ["<設定ファイルの Edit を止める規則（項目 3）>"]
  }
}
```

- 形は Claude Code の公式ドキュメント（settings・plugin marketplaces の頁）の例に合わせた。実環境で読み込ませては確かめていないので、下の作業 4 まで通し、読み込まれなければ公式ドキュメントの形に合わせる。
- **フォルダの信頼が要る**: `extraKnownMarketplaces` と `permissions.allow` は、各人がそのフォルダを信頼するダイアログを承認するまで、黙って無視される（`deny` と `ask` はすぐ効く。版で変わりうる）。clone した人に承認するよう伝える。
- `permissions` は節 G で置いたオブジェクトに `deny` を足す（2 つ書かない）。

### 項目ごとの扱い

1. **`extraKnownMarketplaces` / `enabledPlugins`**: 拡張プラグイン（`shirokuma-nextjs`・`shirokuma-infra`）は、使うリポだけ `enabledPlugins` に足す。配信 repo が private なら、取得は各人の git の認証で行われる。
2. **`shirokuma-hooks`**（任意・入れるかはこのリポが決める）: 次の 4 つの hook がまとめて入り、選んで入れる手段は無い。どれも CLI が PATH に無い環境では止めずに通す。CLI が失敗した回も通す。見るのは下の 4 つの経路だけで、SendMessage などは見ない。
   - **Bash の PreToolUse**: 破壊的な git / GitHub 操作のほか、`gh` の直接の呼び出しと、python / node / perl などの inline スクリプト（`-c`・heredoc・パイプ）も止める。ファイルにしたスクリプトの実行やテストは止めない。inline スクリプトを日常に使うリポでは、作業の形が変わる。止められた操作は、本当に要るかを確かめてから人が打つ。
   - **Agent / Task の PreToolUse**: worker へ渡すブリーフに Claude のセッション URL や `Claude-Session` trailer が入っていれば、起動を止める。config の `hooks.allow` では外せない。
   - **Stop**: 作業のチェーン（タスク一覧）に未完了の段が残っているとき、メインのセッションが止まるのを止めて続きへ進ませる（同じ未完了のままでは 3 回まで）。自動で次へ進む動きを望まないリポは、このプラグインを入れない。
   - **SubagentStop**: サブエージェントが終わったとき、未完了の段があればメインへ続きを促す。
3. **設定ファイル（`config.yaml`）の直接編集の `deny`**: 規則の逐語・置いた後の確かめ方・止まらないものの正本は `changing-config` スキルの `reference/permission-deny.md`。AI は `config set` で書くので、置いてもセットアップは止まらない。
4. **入れないもの**: `language`（応答の言語）。共有設定に置くと clone した全員の応答言語が変わる。置くなら各人の `~/.claude/settings.json` か `.claude/settings.local.json` にする。

### 作業

1. `{marketplace}` / `{marketplace-repo}` が、自分が実際に登録して使っている配信 repo と同じであることを `claude plugin marketplace list` などで確かめ、`{repo}` の `.claude/settings.json` に設定例の項目を書き足す（`shirokuma-hooks` を入れない判断なら、その行を落としてこの Issue にコメントで残す）。
2. `.claude/settings.local.json` に書かない（他の checkout に効かない）。
3. `.claude/settings.json` をコミットし、mainline へ入れる。
4. 新しいセッションで確かめる。壊れた JSON は静かに無視されうるので、飛ばさない。
   - プラグインが有効になっている（`/implement-flow` などの skill が出る）。
   - `shirokuma-hooks` を入れたなら、`/hooks` に Bash の PreToolUse hook が載っている。破壊的な操作の試し打ちでは確かめない（効いていなければそのまま実行される）。
   - `deny` は `changing-config` スキルの `reference/permission-deny.md` の確かめ方。
   - この Issue の close の後に、AI が `shirokuma-flow project doctor` の `permission` が `ok` のままであることを確かめる。

完了条件: `[ ] .claude/settings.json にプラグインの有効化（extraKnownMarketplaces / enabledPlugins）を書き足した` / `[ ] shirokuma-hooks を有効にした（or 入れない判断と理由をコメントした）` / `[ ] 設定ファイル（config.yaml）の Edit を deny に置いた` / `[ ] .claude/settings.json をコミットし、mainline へ入れた` / `[ ] 新しいセッションで作業 4 の確かめを通した`

---

<!-- INCLUDE-IF: 診断 ⑨ Project の組み込みワークフローが不足（下の 3 本のどれかが無効）or 判定不能（有効・無効を読み取れなかった）-->
## 節 I: Project の組み込みワークフローを有効にする

対象 Project の組み込みワークフロー（built-in workflows）のうち、次の 3 本を有効にする。無効のままだと、flow の状態機械とボードの Status が黙ってずれる（ずれを検知する層は無い）。設定は人が UI で行う（AI は Project の設定を生 API で書き換えない）。

| ワークフロー | 無効だと起きること |
|---|---|
| `Item added to project` | flow を通さずに Project へ追加された item に Status が入らない（flow の起票が入れる `Backlog` と揃わない） |
| `Pull request merged` | `shirokuma-flow merge` を経ずに取り込んだ PR（GitHub の画面での取り込み・mainline より上流への取り込み）がボードに残り続ける |
| `Item closed` | GitHub の画面で閉じた Issue / PR の Status が `Done` にならない |

<!-- AI: 診断 ⑨ の結果を次の行に転記してから起票する。プレースホルダを残したまま起票しない。判定不能のワークフローが 1 本も無い回は、作業 4 と完了条件の 3 つ目を落として起票する。 -->

- **診断の結果**: 【無効だったワークフローの名前と、読み取れなかったワークフローの名前・理由（API がエラーを返した回はその原文メッセージも）を転記】

### 作業

1. 対象の Project を開き、右上のメニュー（`…`）から Workflows を開く（見つからなければ Project の設定から探す）。
2. 上の 3 本を 1 本ずつ開き、無効なら有効にして保存する。
3. `Item added to project` は、セットする Status が `Backlog` であることも確かめる（API から読めないので、AI の診断では分からない）。
4. 診断の結果が判定不能だった回は、3 本それぞれの有効・無効を画面で見た結果をこの Issue にコメントで残す。
5. 3 本以外の組み込みワークフローは、このリポの運用に合わせて決める（完了条件に含めない）。

この Issue の close の後、AI が 3 本の有効を読み取りで確かめる（Project を新しく作った回は、番号を設定に記入した後。読み取れない環境では、作業 4 のコメントを確認の記録とする）。まだ無効なものがあれば、この Issue にコメントで残して人に戻し、セットアップ完了としない。

完了条件: `[ ] Project の Workflows で 3 本（Item added to project / Pull request merged / Item closed）が有効であることを確かめた（無効だったものは有効にした）` / `[ ] Item added to project がセットする Status が Backlog であることを確かめた` / `[ ] （診断が判定不能だった回）3 本の有効・無効を画面で見た結果をコメントで残した`

---

## 完了条件（採用した節のチェックだけをここに集める）

- 上記で採用した節の完了条件を抜き出して並べる（不採用節は入れない）。
- [ ] この Issue を close した（＝AI が引き取り、不足だった項目の検証・結線・疎通確認へ）
