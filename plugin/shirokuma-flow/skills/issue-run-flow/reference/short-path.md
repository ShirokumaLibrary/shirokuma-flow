# 短い経路

文書（`.md`）だけ・コードのコメントだけ・テストの文字列リテラルの置き換えだけを変える課題（文書の字句の置き換えに合わせてテストの期待値を置き換える回を含む）を、提出前の分析と R1 の 3 本を省いて通す経路。

- **目的**: レビュー層が見る対象が無い変更を、書いた本人の確かめと CLI の判定で通す。
- **完了**: `--lane short-path` の判定記録が PR に書け、`review-flow` の段 3（`submit`）以降へ進んだ。

入るかは main が選び、通してよいかは `gate short-path` が決める。迷えば通常の経路。

**入れないもの**: コード（定数 1 つでも）・テストの期待値を弱める変更・挙動や検査に効くコメント（lint・SAST・型検査の抑制など）の増減・設定ファイル・ADR 正本・AI が指示として読むもの（skill・agent 定義・規範・`CLAUDE.md` など）・ファイルの追加・削除・改名。

1. **トリアージ**: 課題本文に短い経路を選んだことを書き、提出前の分析を省いて `submit` / `approve` する。設計要否・計画要否の両方を `NOT_NEEDED` とする契約コメントを自分で書いてよい（skill `analyze-issue` の「本文を書いた文脈では両方を NOT_NEEDED にしない」の例外）。
2. **作業**: 実装・品質ゲート（既存テストの実走を含む）・commit / push・PR 作成は通常どおり。実装サマリーの通したレーンの記録は短い経路の値にする。
3. **判定**: `pr show` の `base` のブランチ名が `^[A-Za-z0-9._/-]+$` に合い `-` で始まらないことを確かめ（合わなければ打たずに通常の経路へ）、fetch してから `shirokuma-flow gate short-path --worktree '<作業ツリー>' --base 'origin/<PR の base>' --head '<head sha>' --stale '<置き換えた旧い字句>'` を打つ。
   - `--base` に前回の head など別の祖先を渡さない（verb は PR の base と照らさないので、見る対象が縮む）。
   - `--stale` は 1 つ以上・繰り返し可。置き換え前に在って、後に残っていてはならない字句を渡す（値は規範 `trust-boundary` のとおり確かめる）。足すだけの変更で、そういう字句が 1 つも無ければ、こしらえずに通常の経路へ。
   - `no-heavy-signal` 以外は下の「戻し方」へ。
4. **差分の目視**: PR の差分を全文読み、意図しない変更が無いことを PR 本文に 1 行で残す。コードのファイルを含む回は、`result.languageJudged` のファイルと `result.languageJudge` の判定も同じ行に書く。
5. **文書のレビュー**（`result.docReviewRequired` が `true` の回だけ）: `review-worker` へ 1 本委任する（判定基準は skill `review-flow` の `reference/criteria/docs.md`。PR 番号・PR の base・head sha をブリーフに書く。base が欠けると `入力不足: base` が返る）。`入力不足: rules-base` が返った回は、`git fetch origin` の後に 1 回だけ委任し直し、なお返れば記録を打たずに止まって理由を依頼元へ返す。返った判定行の値で `shirokuma-flow pr record-verdict <PR#> --lane doc-review --head '<head sha>' --judged <値>` を打つ。`NEEDS_REVISION` なら直して push し、新しい head でもう一度回す。
6. **判定記録**: `shirokuma-flow pr record-verdict <PR#> --lane short-path --head '<head sha>' --base 'origin/<PR の base>' --worktree '<作業ツリー>' --stale '<旧い字句>'` を打つ。書けない回は理由が返る。`base-mismatch` は出力が示す sha を渡して、`base-unverifiable` は PR の base を fetch して打ち直し、それ以外は「戻し方」へ。
7. 書けたら R1 の 3 本と判定器を省き、`review-flow` の段 3 以降をそのまま通す（merge の授権・動作確認・未解決スレッドの確かめは変わらない）。

**戻し方**: 省いた提出前の分析を `review-worker` へ委任する。設計要否が `NEEDED` なら PR を残したまま止まり、依頼元へ返す。`NOT_NEEDED` なら skill `issue-run-flow` の「レビュー」のとおり通常のレビューを回す。

判定 JSON の `build` ブロック（`sourceMatch` / `dirty` / `degraded`・欠落した回の読み方を含む）の読み方は `shirokuma-flow gate limits --sub limits` の `H19` が正本（ここに写さない）。`stale` を名乗った回・`build` ブロックそのものが無い回は、その判定を現ソースの値として読まない。`stale` と `build.dirty: true` が同時に立つ回は、その判定を根拠に使わない。`build.dirty: null`（焼いていない）は、再現性の担保が無い側として `build.dirty: true` と同じに読む。
