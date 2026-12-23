# 分解粒度・親子構造の基準（decomposition）

計画の起案者が、計画を実装サブ Issue へ分ける基準と、起票の形。守るのは 2 点——系統ごとに切ること、サブを計画の子として計画が Backlog のうちに作ること。

## 分解の単位: 系統ごとにサブへ切る

計画は、規範 [[branch-workflow]]「Plan ケース」のどちらかの系統（PR を 2 本以上に分ける理由）が真の課題にだけ作る。

- 1 サブ = 1 ブランチ = 1 PR が原則（`branch-workflow`）。
- 系統が真の部分ごとにサブへ分ける。**系統が偽の部分は、大きさによらず複数のサブに分けず**、1 サブ（PR 1 本）の中をコミットで分ける。
- タスク分解（1 タスク ≈ 1 コミット）とサブの対応を計画本文の表で示す（[../templates/plan-issue.md](../templates/plan-issue.md)）。

## 親子構造: 実装サブは「計画の子」として作る（入れ子 4 階層）

階層は 課題 > 設計（0..1）> 計画（0..n）> 実装サブ（0..n）。計画の `approve` は、計画の子のうち Backlog のサブを一括で ToDo に上げる（承認継承）ので、サブは計画の兄弟（課題の子）ではなく、必ず計画の子（`--parent {計画番号}`）として作る。

本文は `--body -` で stdin から渡す（課題本文からの引き写しは untrusted なので、`--body "..."` のようにシェル引数へ埋め込まない）。ヒアドキュメントのデリミタは単一引用符で囲み、本文に現れない語にする。タイトルも単一引用符で囲み、要旨に `'` を含めない。

```sh
# 計画 Issue（設計があれば設計の子・設計なし課題なら課題の子）
shirokuma-flow issue create --title '計画: {要旨}' --body - --issue-type Plan --parent {設計番号} <<'EOF'
{計画本文}
EOF

# 実装サブ（計画の子として、計画が Backlog のうちに作る）
shirokuma-flow issue create --title '{サブ}' --body - --issue-type Task --parent {計画番号} --force <<'EOF'
{サブ本文}
EOF
```

**継続型（EPIC / Research）の配下**: 計画・設計を継続型の直接の子にしない。軽い作業は 継続型 > sub、分解が要る作業は 継続型 > 課題本体(normal) > (設計) > 計画 > サブ の形にする。

## 計画 Backlog 中のサブ起案（`--force` の正規用法）

実装サブは、計画がまだ Backlog のうちに `--force` を付けて起票する（可否の正本は [[status-policy]]「入口ゲートの正規例外」）。計画の承認の後に作ると、サブは Backlog に残り、`reconcile --fix` での補正が要る。

- `--force` は、親の state・親の Status・親子 kind・ADR 配置などの作成時のゲートをまとめて外す（一覧は `shirokuma-flow issue create --help` の `--force` の説明）。親番号を間違えても止まらないので、実行の前に親番号と IssueType を確かめる。
- 打つ前に、`autonomous-flow` の `reference/criteria/irreversible-operations.md` の停止表の下の「射程の注記（`issue create --force`）」の条件 1〜4 をすべて満たすことを確かめる。1 つでも満たさない `--force` は「ゲートのバイパス」に当たり、止まって人に確認する。

## 承認継承の発火確認（approve の sideEffects）

1. `shirokuma-flow approve <計画#>` の出力 `sideEffects` に、`承認継承#<サブ>→ToDo` が全サブ分含まれているかを確かめる。計画の子が 0 件のときだけ、計画の兄弟（課題の直下のサブ）が上がる。
2. 出ていないサブがあれば `shirokuma-flow status <サブ#>` で親と Status を確かめる。計画の子になっていないなら計画へ付け替え、`shirokuma-flow reconcile <計画#> --fix` で補正する。

## 委任・検査に触れるサブを起案するとき（正本は [[delegation-and-checks]]）

サブ本文が委任（worker / skill / 手順への割り当て）か検査（ゲート・判定条件・決定表・lint・レビュー観点・テスト）に触れうるなら、[[delegation-and-checks]] の発火条件を当て、該当したら同規範 D 節 / C 節を満たす形で書く。差分の実物が無い段なので、同規範 D2 のとおり差分の型（必ず変わるファイル群・変わりうるファイル群）をサブ本文に書き出して当てる。

## 依存関係の張り方

- 依存は、本当に順序が必要なものだけに張る。一律「調査完了後」にしない（確定済み修正の並行着手を止める）。
- 計画をやり直す回は、旧計画を残さない。採用しない計画は `cancel` を人に依頼する（`cancel` は人だけが打つ）。
