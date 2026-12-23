# SAST 導入手順（観点ごと）

> 冒頭の `<!-- INCLUDE-IF: ... -->` が指す観点が不足だった節だけを使う。節 A はコマンドの提示に留め、人の実行を待つ（リポの外の環境を変えるため）。節 B・C は、作業セッションのメインが PR の差分として作り、人がその PR の merge で確定する。

---

<!-- INCLUDE-IF: 診断 ① Semgrep バイナリが不足（semgrep --version が版を返さない）-->
## 節 A: Semgrep CE をインストールする（第2層）

次のどれかを環境に合わせて示す（npm の依存ではなく、独立したバイナリ）。

- **pipx（推奨・隔離環境に入る）**: `pipx install semgrep`
- **pip**: `pip install semgrep`（venv 推奨。グローバルへ入れる場合は `pip install --user semgrep`）
- **Homebrew（macOS/Linuxbrew）**: `brew install semgrep`

registry へのアクセスは要らない（CLI 同梱のルールで動く）。

完了条件: `[ ] semgrep --version がバージョンを返す`

---

<!-- INCLUDE-IF: 診断 ② ESLint security 設定が不足（plugin 登録・devDeps・`quality.securityLintCommand` の宣言のどれかが欠ける。宣言だけが無い回は B-4 だけを行う）-->
## 節 B: ESLint security（第1層）を導入する

### B-1. devDeps を追加する

```sh
npm install -D eslint typescript-eslint eslint-plugin-security eslint-plugin-no-unsanitized
```

pnpm / yarn のプロジェクトでは、同じパッケージを `pnpm add -D` / `yarn add -D` で足す。

### B-2. 最小 flat config を配置する

プロジェクト root に `eslint.config.mjs` を置く。既存の `eslint.config.*` があれば上書きせず、差分を示して人にマージの方針を確かめる（作業セッションでは問いを依頼元へ返す）。`ERROR_RULES` のルールを既存の設定が warn か off にしている回も、この確認に当たる。

- `ERROR_RULES` は雛形どおり置く（規範 `sast-operation` の「error の設定（warn や off からの昇格を含む）は人が確定する」の例外に当たり、依頼元への問い合わせは要らない）。PR 本文に error で置いたルールを並べる。
- 雛形に無いルールを error で足す・warn のルールを error へ上げる・`ERROR_RULES` から外すことは、作業セッションでは行わず、人の判断が要る点として依頼元へ返す。

```js
// SAST 第1層: eslint-plugin-security 系の最小 flat config。
// 初期方針: recommended は全件 warn（誤検知で止めない）。高信頼ルールのみ最初から error。
// 走査対象（files）はプロジェクトのソース配置に合わせて調整する。
import security from "eslint-plugin-security";
import noUnsanitized from "eslint-plugin-no-unsanitized";
import tseslint from "typescript-eslint";

// 検出が出れば真陽性確度が高く、混入時は即 fail させたいルール。
const ERROR_RULES = {
  "security/detect-child-process": "error",
  "security/detect-eval-with-expression": "error",
  "security/detect-non-literal-require": "error",
  "security/detect-pseudoRandomBytes": "error",
  "security/detect-disable-mustache-escape": "error",
  "security/detect-bidi-characters": "error",
  "security/detect-buffer-noassert": "error",
};

export default tseslint.config(
  { ignores: ["**/dist/**", "**/node_modules/**", "**/coverage/**"] },
  {
    files: ["src/**/*.{ts,tsx,js,mjs,cjs}"],
    languageOptions: {
      parser: tseslint.parser,
      parserOptions: { ecmaVersion: "latest", sourceType: "module" },
    },
    plugins: {
      security,
      "no-unsanitized": noUnsanitized,
      // 既存 disable ディレクティブを解決させるため登録のみ（ルールは有効化しない）。
      "@typescript-eslint": tseslint.plugin,
    },
    rules: {
      ...security.configs.recommended.rules, // 初期は全件 warn ベースライン
      "no-unsanitized/method": "warn",
      "no-unsanitized/property": "warn",
      ...ERROR_RULES, // 高信頼ルールのみ最初から error
    },
  }
);
```

`npx eslint .`（または `package.json` の lint script）が走り、security 系ルールが評価されることを確かめる。誤検知の多いルール（`detect-object-injection`・`detect-non-literal-fs-filename` 等）は warn のままにし、error への昇格は人が確定する。

### B-3. 真正の誤検知（FP）に出会ったときの抑止

外部入力を経由しない・値が固定など、攻撃者制御でないと判断できる箇所だけを抑止する。

- 行単位の `// eslint-disable-next-line security/<rule>` で抑止し、なぜ安全かを同じ行か直前のコメントに残す。
- ファイル単位（`/* eslint-disable */`）とルール単位の off は使わない（将来の真陽性まで見えなくなる）。
- 同種の FP が繰り返すときも、ルール設定は変えず、ルールを直すシグナルとして記録し、人の確定を経て反映する（Semgrep 側の `// nosemgrep: <rule>` も同じ）。

```ts
// 環境変数アクセサ: name はビルド時固定の定数で外部入力を経由しない（真正 FP）。
// eslint-disable-next-line security/detect-object-injection
const value = process.env[name];
```

### B-4. 実行エントリを `quality.securityLintCommand` に宣言する

品質ゲート（finalize）の段 1 は、このキーのコマンドだけを実行する。宣言が無いと、B-1〜B-2 を済ませても ESLint security は走らない。

- `shirokuma-flow config set quality.securityLintCommand '<コマンド>'` で書く（例: `npx eslint .`。実行エントリの script があればその起動コマンド）。値は単一引用符で囲んで 1 引数で渡す。値が単一行でない・制御文字か `'` を含む回は、書かずに依頼元へ返す。
- `eslint.config.*`・devDeps の変更と同じ PR に入れ、別の課題（`changing-config`）に分けない。
- 値は無検証でシェル実行され、値によって検査を弱めうる。PR 本文に、宣言したコマンドと、人が merge の前にその値を読んで確かめることを書く。
- **AI はこの PR を merge しない**（mainline への merge が AI に授権された構成でも、宣言を含まない導入の PR でも同じ）。`pr checks` が `runBy:"ai"` を返しても打たない。`review-flow` を起動する側は merge の段を打たないと明示し、作業セッションは締めの報告で merge を「人の判断が要る点」として返す。
- `shirokuma-flow config get quality.securityLintCommand` が、終了コード 0 で値を返すことを確かめる。
- キーを新設したこの PR では、段 1 は実行されず `fail` になる（base 側の config に同じ値が無いため）。想定どおりなので、値を消す・変えて通そうとせず、PR の作成も止めない。報告表の観測（新設）のまま PR 本文に書いて人に渡す。段 1 は、宣言が base へ merge された後の PR から実行される。

完了条件: `[ ] security 系 devDeps を追加した` / `[ ] eslint.config.* に security plugin を配置した（既存があればマージ確認済み）` / `[ ] npx eslint が security ルールを評価する` / `[ ] quality.securityLintCommand を宣言した（B-4）`

---

<!-- INCLUDE-IF: 診断 ③ プロジェクト固有ルールの上乗せ/上書きが必要と明示されたとき（任意・既定では不要）-->
## 節 C: Semgrep ルール上書き層を作る（任意）

1. プロジェクト直下の `.shirokuma/semgrep/` に、Semgrep ルール（`*.yml`）を置く。同梱ルールに上乗せされ、解決では最優先になる。空のディレクトリのまま残さない。
2. `shirokuma-flow lint areas sast` を実走し、置いたルールが評価されることを確かめる。

完了条件: `[ ] .shirokuma/semgrep/ にルールを置いた` / `[ ] lint areas sast でそのルールが評価される`

---

## 動作確認（採用した節のチェックだけをここに集める）

- 上記で採用した節の完了条件を抜き出して並べる（不採用節は入れない）。
- [ ] Semgrep を導入した環境で `shirokuma-flow lint areas sast` を実行し、skip でなく実走した（`SAST scan skipped` / skipReason が出ない）ことを確認した。`sast-rules-degraded` が出た場合は原因を確かめた（`../diagnosis.md` の観点③）。
