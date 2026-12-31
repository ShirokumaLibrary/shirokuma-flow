# pages submodule と gitlink

`.shirokuma/pages`（pages submodule）を触った回の扱い。submodule の内容の push と、親リポの gitlink の前進を別々に判断する。

- **内容の push**: base に関わらず、すぐ行ってよい。`shirokuma-flow pages push` だけで書く（規範 `pages-preview-infra` 層 2）。
- **gitlink**: 自分の作業ブランチのコミットで、PR の base によって分ける。
  - base が mainline（ADR 候補の PR を含む）: 前進をコミットに入れる。
  - base が `epic/*`: 入れない。前進は統合の集約（統合ブランチの上の 1 つのコミット。最終 PR を作る作業セッションが、skill `issue-run-flow` の「最終 PR」の手順で作る）で 1 回にまとめる。兄弟の PR が別々に進めると gitlink が衝突し、CI が黙って発火しなくなる。`shirokuma-flow git commit-push` と `git add -A` は gitlink もステージするので使わず、`git add <パス>` で列挙する。
- **base の決め方**: 手順が渡した値 → 現在ブランチの PR の base（`shirokuma-flow pr list --head '<ブランチ>'`） → 規範 `branch-workflow` の検出順。
- gitlink は運用ブランチの先端を指すので、他の作業のコミットも一緒に運ぶ。設計どおりなので、外すために pages の履歴を書き換えたり、gitlink を据え置いたりしない。どの作業のコミットかは、`pages push` がコミットに残す trailer（親リポのブランチ名と HEAD の sha）で見分ける。この PR の中身は、PR のブランチの上で `pages push` を打って記録する（ほかのブランチから打つと、レビューがほかの作業のものと読みうる）。
- 作業セッションの submodule は `shirokuma-flow pages expand` が展開したローカルの clone で、push しても人の作業ツリーの submodule は動かない。
