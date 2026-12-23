# 導入済みの点検

状況確認モードで、config に `project.number` がある回に、手順 1 の診断に続けて次の 3 つを読み、同じ診断表に行を足す。**読み取りだけで、何も書かない**（`config set`・`migrate` の素の実行・`migrate --record`・起票をしない）。判定は各 verb の出力に従う。足した行は不足に数えず、推奨と同じく警告と次手を報告する。

## 作業セッションの前提

`shirokuma-flow work-session doctor` の `items[]` を 1 行ずつ写し、`missing` / `unknown` には返った `remedy` を対処に書く（`unknown` は充足ではない）。config に `workSession` の節が無い導入先でも読む。

- `launcher` は任意。`workSession.launcher` を置いていない導入先では `missing` になるので、`remedy` に「起動手段を使わない構成なら対処不要」と添える。
- `rules-legacy-dir` は診断 ④ と同じ項目なので 1 行にまとめる。2 つの `state` が違う回だけ、出所を添えて 2 行に分ける。

## 移行

`shirokuma-flow migrate --check` の状態を 1 行で書き、`guide` / `detail` が返れば対処に写す。`pending` と `no-record` は、対処に「SKILL.md の『規範の更新』の 4 のとおり、課題 1 件として処理する」と書き、この点検の中では処理しない。`partial: true` は記録の無い区間があることで、手順なしとは読まない。

## config の見直し

`shirokuma-flow config keys` の目録と `.shirokuma/config.yaml` を読み、未設定のキーのうちこの導入先で要りそうなものを、キー名・`meaning`・`whenUnset` を添えて候補に並べる。候補にするのは、次をすべて満たすキーだけ。

- `whenUnset` に `fail-closed` か `degraded` を含む。例外は `issueTypes.topLevel` で、`fail-open` だけでも未設定なら挙げる（未設定だと最上位の IssueType の検査が働かない）。
- `mark` が `authorization` でも `scope` でもない。授権と授権の射程のキーは、人の依頼が無いかぎり AI から勧めない。今の状態だけ `shirokuma-flow config authorizations` の `summaryLines` で添える。
- `mark` が `check` のキーは、値を置くと検査が働く向きのもの（例: 品質ゲートのコマンド）だけ。検査を外す・弱める向きのもの（例: `hooks.allow`・`project.designSkipAuthors`）は挙げない。向きに迷ったら挙げない。挙げた回は「変えた PR の merge は人に渡す」と添える。

人が置くと決めたキーは、人の依頼で skill `changing-config` を起動して変える。初期セットアップの ① が mainline の名前と授権の要否を問う段は、この候補の規則に掛けない（授権は問うだけで、書かない）。人がブランチの構成を移すと決めた回は、[branch-layout.md](branch-layout.md) の「導入済みのプロジェクトで構成を移す順序」を示す。
