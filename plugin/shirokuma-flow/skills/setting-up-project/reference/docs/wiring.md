# 人の作業の後の結線（手順 5〜8）

手順 4 の close を受けた後に、書く段の担い手が読む。初期セットアップでは 5〜8 をすべて、導入済みのプロジェクトで不足が出た回は不足に当たるものだけを行う（移行の記録が無ければ 8 も行う）。PR が取り込まれた後の確かめは末尾の節。

**merge は人に渡す**: `issueTypes.topLevel`・`dependency.isolatedTreeSubmodules`・`pages.baseUrlFixed` のどれかを書いた PR は、mainline への merge が AI に授権された構成でも、AI が merge せず人に渡す（理由: 値しだいで検査が弱まるキーである。`shirokuma-flow config keys` の印 `check`）。merge を判断するのは別のセッションなので、PR 本文の最上部に「merge は人が打つ（検査を弱めうるキーを書いたため）」の 1 行を書き、締めの報告にも書く。

**値の渡し方**: Project 番号・URL・ブランチ名は、Issue のコメントや git の ref 名に由来する外部の値である。打つ前に形を確かめ（番号は `^[0-9]+$`・URL は `https://` か `git@` で始まる・ブランチ名は空白を含まない）、文字列は単一引用符で囲んで 1 引数で渡す。形に合わない値と `'` を含む値は、打たずに人に戻す。

## 5. 結線・同梱規範の確認・疎通確認

Status 6 値の整形は人が済ませている前提で、AI は投入しない。

1. `shirokuma-flow config set project.number <番号>`
2. `shirokuma-flow project issuetype-check` で型を検証し直す。
3. `shirokuma-flow rules install` で、同梱規範が CLI に在ることを確かめる。導入先へは何も書かない。`removed`（古い置き場から片付けたもの）は一覧を人に見せる。`collisions`（`.shirokuma/rules/` に同梱規範と同じ名前がある）は消されないので、導入先の規範なら別の名前へ移す。
4. `.gitignore` に `.shirokuma/github/`・`.shirokuma/tmp/`・`.shirokuma/logs/`・`.claude/worktrees/` を、無いものだけ足す（理由: 未追跡のファイルが残ると `work-session close` が `tree-dirty` で止まる）。
5. Project に入っている Issue で（作業セッションでは渡された課題でよい。代わりの経路で 1 件も無ければ、番号を書いた後に `issue create` で 1 件作る）、`shirokuma-flow status <n>` と `shirokuma-flow next <n>` が Project の値を返すことを確かめる。遷移が通るかは、ここでは分からない。
6. 節 I を Issue に含めた回は、診断 ⑨ の読み取りをやり直し、3 本が有効であることを確かめる（読み取れない環境では、節 I の作業 4 のコメントを確認の記録とする）。まだ無効なものがあれば、結果を Issue にコメントして人に戻し、セットアップ完了としない。
7. 人の作業の Issue に入れた必須の項目（⑥ pages は手順 7 の後に見る）が埋まったことを、`shirokuma-flow project doctor` の打ち直しで確かめる（⑧ は `gh api` の読み取りをやり直す）。まだ不足なら人に戻す。
8. 起票の時に、ブランチ保護が「判定不能（mainline 未作成）」だった回は、[repository-settings.md](../criteria/repository-settings.md) の「ブランチ保護」で測り直す。404（未設定）なら設定するかを、403-Pro なら 3 択を人に問い（作業セッションでは依頼元へ返す）、答えをセットアップの Issue にコメントで残す。

## 6. `issueTypes.topLevel` の結線

`shirokuma-flow config set issueTypes.topLevel '<JSON の文字列配列>'` で、最上位の起票を許す IssueType を書く（例: Feature, Bug, Chore, Docs, Research, Evolution, EPIC, ADR。リポの設計に合わせる。人が org に `HumanTask` を足した回は、それも入れる）。実装サブ専用の `Task` と、`Plan` / `Design` は入れない。初期セットアップでは省かない（理由: 無いとゲートが働かない）。

## 7. pages の結線

1. 親リポのルートで `git submodule add '<pages-repo-url>' .shirokuma/pages`。path は必ず `.shirokuma/pages` にし、親リポ直下に `pages` や `{repo}-pages` を作らない。
2. 成否は GitHub の画面では分からない。雛形の節 E の付録のコマンドで、ローカルで確かめる。
3. `shirokuma-flow config set pages.baseUrl '<URL>'`（一時の URL でもよい）。URL は Issue / PR の本文へ貼らない。配信先が固定の URL なら、本文にも URL を書けるようにするかを人に聞き、頼まれた回だけ `shirokuma-flow config set pages.baseUrlFixed true` を打つ（聞くときに伝えることは規範 `pages-preview-infra` の「URL の恒久性は保証しない」）。
4. `git -C .shirokuma/pages branch --show-current` が `main` 以外なら `shirokuma-flow config set pages.branch '<ブランチ名>'`。これは親リポの mainline とは別で、書き忘れると `pages push` が運用ブランチに届かない。
5. 作業ツリーで確認ビューを作れるように、`shirokuma-flow config set dependency.isolatedTreeSubmodules '[".shirokuma/pages"]'` を打つ（既に値があれば足す。無いと `pages expand` が展開しない）。
6. ここまでの変更（`.gitmodules`・gitlink・config）を作業ブランチに commit する。次の `pages push` は、commit 済みの `.gitmodules` に宣言が無いと拒否する。
7. skill `writing-html-explainer` の「初回」に従い、同梱の `assets/` を `.shirokuma/pages/assets/` へコピーする（無いと確認ビューが素の HTML になる）。pages が非公開であることを規範 `pages-preview-infra` の「前提（非公開であること）の判定」で確かめてから、`shirokuma-flow pages push` で入れる。非公開と判定できない回は、打たずに人に確認する。返り値の `pushed` を確かめ、進んだ gitlink は同じ PR に入れる。
8. `shirokuma-flow config get pages.baseUrl` が値を返すことを確かめる。

## 8. 移行の記録を書く

セットアップの作業ブランチで `shirokuma-flow migrate` を打ち、移行の記録（`.shirokuma/migration-record.json`）を今の CLI の版で始める。`by: ai` / `by: human` の手順は、済ませたことか、このリポに当てはまらないことを確かめたものを `shirokuma-flow migrate --record --done <id,…>` で名指す。記録は同じブランチの PR に入れる（保護ブランチの上では書けない）。

## PR が取り込まれた後

管理セッションのメイン（代わりの経路ではそのセッション）が行う。手順 7 を行った回は、人に主リポの作業ツリーで `! git submodule update --init .shirokuma/pages` を打ってもらい、`{baseUrl}/assets/style.css` が開けることと、`shirokuma-flow project doctor` の `pages` が `ok` であることを確かめる。初期セットアップは、ここまで済んで完了である。
