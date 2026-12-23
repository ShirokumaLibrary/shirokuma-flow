# SAST 導入診断の判定手順（読み取りだけ）

SKILL.md 手順 1 の判定に迷う回と、手順 4 の出力を読む回に使う。install も設定変更もしない。「節 A」「節 B」は `templates/install-tasks.md` の節。

## 観点① Semgrep バイナリ

- **充足**: `semgrep --version` が版（例 `1.x.y`）を返す。
- **不足**: `command not found` か非ゼロ exit。→ 節 A。

## 観点② ESLint security 設定

次の 3 つが揃って充足。1 つでも欠けたら不足（→ 節 B）。

- **設定ファイル**: プロジェクト root の `eslint.config.*`（`.mjs` / `.js` / `.cjs` / `.ts`）に、`eslint-plugin-security` の plugin 登録と recommended rules、`eslint-plugin-no-unsanitized` の plugin 登録とルール（`no-unsanitized/method`・`no-unsanitized/property`）の有効化がある。旧 `.eslintrc` 系の回は、flat config への移行を案内に含めてよい。
- **依存の実体**: `package.json` の `devDependencies`（または `dependencies`）に、`eslint-plugin-security`・`eslint-plugin-no-unsanitized`・ESLint 本体がある。
- **実行エントリの宣言**: `shirokuma-flow config get quality.securityLintCommand` が、終了コード 0 で空でない値を返す（品質ゲートの段 1 はこの値だけを実行し、未宣言だと導入済みでも skip になる）。

## 観点③ Semgrep ルール上書き層（任意）

ルールは次の順で解決される: ①プロジェクトの `.shirokuma/semgrep/` → ②CLI 同梱のルール → ③導入済みの拡張（Next.js 等）の同梱ルール → ④①〜③がすべて 0 件のときだけ registry の `auto`。② が常に在るので、`.shirokuma/semgrep/` が無くても動く。

`lint areas sast` に `sast-rules-degraded` の warning が出たら、④ に落ちている。② の同梱のルールが見えていないこと（配布物が壊れている等）を疑う。上書き層を空で置いただけなら ② が使われ、④ には落ちない。

## 動作確認の出力の読み方（手順 4）

- `SAST scan skipped` / `skipReason`: Semgrep が未導入。観点① の導入が終わっていない。
- `SAST scan did not complete`（終了コード 2）: 導入済みだが実行に失敗した（イメージ欠落・設定誤り・registry を取れない等）。`Semgrep error:` 以降を読んで原因を取り除く。
- どちらも出ず検出 0 件: 正常。
