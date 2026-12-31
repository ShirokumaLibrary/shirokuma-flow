# 規範の置き場の判定表

`writing-project-rules` の手順 2 で使う。「誰に届けたいか」と、条件付きの読み込みが要るかで選ぶ。選び間違えると、規範は何も知らされずに届かない。

| 届けたい相手・条件 | 置き場 | 届き方 | 機械段 |
|---|---|---|---|
| フローを編成する orchestrator（各 `-flow` skill）の判断に毎回効かせたい | `.shirokuma/rules/`・`scope: orchestrator` | orchestrator の `rules inject` に本文が載る | lint（frontmatter・同名）＋注入の確認 |
| orchestrator に効かせ、worker には必要なときに引かせればよい | `.shirokuma/rules/`・`scope: default` | orchestrator には本文が載る。`--rules` で集合を固定する worker（配布される worker を含む）には `<rule-index>` の 1 行（名前・category・パス・見出し）だけが載り、本文は worker が Read したときだけ読まれる。`--rules` を付けない agent には本文が載る | 同上 |
| 自分のプロジェクトで持つ agent に効かせたい | `.shirokuma/rules/`・`scope: worker` | その agent の定義が `rules inject --scope worker` を `--rules` なしで打つか、`--rules` に名前を書いたときに本文が載る。配布される worker には `<rule-index>` の 1 行だけ | 同上 |
| 配布される worker も含め、毎回の文脈に載せたい | `.claude/rules/`・`paths:` なし | Claude Code がメインとサブの文脈に常に載せる（Explore・Plan と、`omitClaudeMd: true` の agent には載らない〔Claude Code 2.1.310 で確かめた〕） | 無し。merge 前から、その作業ツリーで有効になる（PR のレビューを除く。「表の補足」） |
| 特定のファイル群を触るときだけ文脈に載せたい | `.claude/rules/`・`paths:` あり | glob に合うファイルを Read した直後に 1 回載る | 無し。merge 前から、その作業ツリーで有効になる（PR のレビューを除く。「表の補足」） |
| 手順・地図（How）・プロジェクトの説明 | 規範ではない（`CLAUDE.md` / docs） | — | — |

配布される worker は、注入する規範の集合を定義の中に固定している（委任ブリーフでは足せない）。だから導入先の規範の本文は、`.shirokuma/rules/` に置いても配布される worker には載らない。

## 表の補足

- **配布物を部分的に変えたい回**: 別の名前の規範を足し、本文に「配布物 `<名前>` の何を、このプロジェクトではどう扱うか」を書く（両方が注入されるので、書かないとどちらを優先するかが読み手次第になる）。
- **PR で規範を足す・直す回**: 配布されるレビュー担当は、規範を PR の base の版で読む。`.shirokuma/rules/` も `.claude/rules/` も、その PR が足した・直した版は差分として読まれ、レビューの基準になるのは merge の後の PR からである。
- **`category` と `priority`**: `category` は、配布物が使う値（`workflow` / `git` / `quality` / `knowledge` / `github`）か、プロジェクトの分類を使う。`rules inject --category` に知らない値を渡すと exit 1 になる。`priority` は `required` / `recommended` のどちらか。
- **必ず守らせたい回**: どの置き場も、文脈に載せるだけで強制はしない。lint の規則か hooks で止める形を、別に検討するよう人に伝える。
