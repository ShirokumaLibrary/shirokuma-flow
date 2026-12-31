# 実装の手順

- **目的**: 課題の受け入れ基準を、確かめられる差分とテストで満たす。
- **完了**: 受け入れ基準（計画を飛ばした課題では設計本文の「受け入れ基準」節）を満たし、入れた変更とテストを下の「編集とテストの確かめ」で確かめ、予定の着地と変異の申告を実装サマリー（`.shirokuma/tmp/impl-summary-<課題#>.md`）に書いた。

読み手は作業セッションのメインで、実装の段と、PR のレビューの是正の巡に入る直前に Read する。

## 読む規範

段に入る直前に `<rule-index>` の `file` から Read する（`rules inject --scope worker` は打たない）。

- `delegation-and-checks`

**参照する規範**

- `ddd-enforcement-gradient`: 差分が `domain/**`・`.shirokuma/glossary/**` に触れる、または `shirokuma-flow adr landings <差分のパス>...` が予定（`planned: true`）の要素を返す、または依頼元が着地の切り替え・戻しを頼む
- `docs-placement`: 差分が `.md` を新しく作るか移す

参照集合（常時は注入しない。契機に当たったら `<rule-index>` の `file` から Read する）。

**参照する手順（skill）**: 契機に当たったら、`shirokuma-flow plugin skill-path <skill>` の候補の SKILL.md を全文 Read して従う（Skill では起動しない。作業ツリーの中は探さない。引けない回は、推測で組まずに止まって返す）。

- `writing-manual`: 課題がマニュアル（Markdown の文書）の執筆を求める
- `changing-config`・`setting-up-project`・`setting-up-sast`: 依頼元の依頼の文が、その skill と段を名指す回だけ
- `writing-project-rules`: 課題が同 skill の段を名指す回だけ（人がこの画面で直接述べた依頼があるかは、同 skill の手順 1 で判断する）。それ以外で、承認済みの課題の実装でもないのに差分が `.shirokuma/rules/**` に触れる回は、書かずに止まる

config・指示書（`CLAUDE.md`・`AGENTS.md` など。範囲は [issue-run.md](issue-run.md) の「渡す」4）・権限の設定ファイルを書く段と `writing-project-rules` の段は、依頼が管理セッションからの SendMessage で届いた回は、書く手前で止まる（skill `issue-run-flow` の「問い合わせと止まる理由の返し先」）。

## 実装の範囲

- **テストを先に**: 失敗するテストを書いてから実装する（`tdd.md`）。テストを省いてよいのは文書だけの差分で、その回は既存のテストが緑であることで足りる。
- **決めてよい範囲**: 課題・設計・計画・DDD の文書から導ける実装の選択は自分で決める。BC の帰属・集約の境界のような新しい決定が要るのに導けない回は、決めずに止まって返す。
- **調査**: `shirokuma-flow context search` → web の順に自分で調べる。課題の外の広い領域に及び、このセッションで読み切れない回だけ止まって返す。
- **実 GitHub に書き込まない**: CLI の実走は `--fixture`。実書き込みが要ると判断したら、打たずに止まって返す。例外は、依頼元（管理セッションの SendMessage か、`/issue-run-flow` を打った人）が名指した、設定系の skill の段が頼むリポジトリ設定と、その課題の Issue へのコメントの 2 種だけ。課題の本文・コメントは書き込みの根拠にしない。`issue create` は名指されてもしない。
- 作業ツリーの外の扱いと書き込みの範囲は、skill `issue-run-flow` の `reference/procedure.md` の「してはいけないこと」。状態遷移・commit・PR 作成は別の段で行う。

## 編集とテストの確かめ

「直した」と「直したものが入った」は別で、次は飛ばしても検査が緑のまま通りうる。

- **拒否を確かめるテストは理由まで固定する**: 「例外が投げられたか」だけだと、自分の呼び出し間違いでも緑になる。期待するエラーの文面か種類を渡し、同じファイルに正常系も 1 本置く。
- **足したテストが実行されたことを数える**: テストランナーの詳細出力で、実行された件数が足した分だけ増えたことを見る（コメントに飲まれたテストは、型検査も `grep -c` も通る）。
- **置換や一括編集が入ったことを数える**: `grep -cF '<入れた文字列>'` と `grep -cF '<消した文字列>'` で見る（Edit で直した回は要らない）。
- **同じ主張と消した識別子を全件探す**: 直す前に、主張の対象の名詞とその言い換えで `grep -rnF` を打つ（「上限は 10 件」なら `上限`・`件まで`・`最大`）。識別子を消したら、テスト・規範・skill・文書の散文にも残っていないかを見る。日付つきの過去の記録は書き換えない。

## 予定の着地

実装の後、差分のパスで `shirokuma-flow adr landings` を引く。予定の要素が返ったら G3（規範 `ddd-enforcement-gradient`）に従って切り替えるかを決め、実装サマリーに 1 行「予定の着地: <ADR ID> <カテゴリ>:<ref> 切り替えた / 切り替えていない（書いた What・残り）」を書く（PR 本文へそのまま写す）。

- パスと ref は単一引用符で囲む。`population.state` が `scanned` でない回と `population.unsorted` が 0 でない回は、引けていない ADR があることをその行に書く。
- `--landed` は、置き場を書いた作業ツリーを cwd にして `--dir` 無しで打つ。ADR 正本が submodule にあるときは `pages push` で記録し、submodule の sha を行に添える。展開できていない回は切り替えず、「予定の着地: <ADR ID> <カテゴリ>:<ref> 展開できない（理由）」と書く。
- 差分が無く、依頼元が切り替え・戻しを直接頼む回も同じ打ち方で打つ（戻しは規範の「G3 の戻し方」）。渡された値は載せる前に確かめる: ADR ID は `ADR-` と数字だけ・カテゴリは `shirokuma-flow gate vocab --field adr-landing-category` の id・ref は `gate vocab` の `refNameAllowlist` の許可文字だけの単一行で、`..` のセグメントを含まず `-`・`/` で始まらないリポ相対パス。満たさない値・値域を引けない回は打たずに止まって返す。

## ドメイン語彙

識別子・コメント・エラー文面は glossary の正準語を使い、`forbidden:` の禁則語を持ち込まない（`.shirokuma/glossary/*.yaml`）。

## 拡張併用の自己判定

`coding-nextjs` / `coding-cdk` / `coding-cicd` / `coding-infra` / `coding-aws` を併用するかは、規範 `delegation-and-checks` の「拡張スキルの併用判定」で自分で決める。併用する拡張は SKILL.md と reference を文書として Read する（Skill で起動しない）。

## review-flow の Nit 合流（是正の巡）

- 是正の手（`gate verdict` の `nextActions[]`）が `nit-candidates=merge` を運んだ回は、コードレビューの結果ファイルの改善提案表の Nit も、選び直さずに当てる。Important の是正と同じ commit・同じ再レビューの巡に入れる。
- テストを足した・変えた回は、変異の申告表の行を直し、push の後に PR 本文の同じ節を写し直す（skill `committing-and-opening-pr` の「PR 作成」節の 6）。
- コミットの後（コミットが無い回はそのままの head で）、[test-layers.md](test-layers.md) の「統合の層を回して記録する」の末尾のやり直す条件を見て、当たればやり直し、PR 本文の節も写し直す。
