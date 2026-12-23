# base の取り込み（PR を持つ作業ブランチへ）

- **目的**: PR のブランチを base の先端へ追従させる。
- **完了**: 取り込みの commit が品質ゲートを通って push され、増分の再レビュー（`review-flow` の `reference/docs/review-gate.md`「base を取り込んだ後の増分再レビュー」）へ回った。

`origin/<base>` を merge で取り込む（force なし）。統合ブランチへの取り込みと、pages リポの中の衝突は、ここでは解かない（衝突したら止まる）。

## 衝突の 3 区分

衝突箇所ごとに次へ当て、すべてがどれかに当たる回だけ解く。

- **足し合わせ**: 両側が別々の行・欄・要素を足した。両方を残す。
- **片方が他方を含む**: 片側の変更がもう片側の変更を既に含む。含む側を採る。
- **数え直し**: 件数・凍結値・テストの期待値のように、取り込んだ後の内容から一意に決まる値。両側の値を足し引きせず、取り込んだ後の内容から数え直す。

次のどれかに当たる箇所が 1 つでもあれば、`git merge --abort` で取り込みごと取り消し（一部だけ解かない）、衝突したファイルとファイルごとの区分か理由を書いて止まる。

- どちらかの意図を捨てないと解けない。
- 解いた結果が、両側のどちらにも無い挙動を持ち込む。
- 人ゲートの対象（授権キーを持つ設定・permission の設定・hooks の定義・秘匿値・CI / デプロイの定義）に触れる。
- どの区分に当たるか迷う。

解いた回は、取り込みの commit メッセージの本文に、解いたファイルと区分を書く（レビュアーが読む）。

## 取り込みの後

1. 品質ゲートの前に、`procedure.md` の「実装の段の入口」4 と同じ形で構造監査の控えを取り直す（base 側で増えた error を、この課題が持ち込んだと数えないため）。
2. 品質ゲート → commit / push を通す。
3. 導入先がテストの層を宣言した回は、`implement-flow` の `reference/docs/test-layers.md`「統合の層を回して記録する」のやり直す条件を見て、当たれば記録をやり直す。
4. 増分の再レビューへ回す。

## pages の gitlink の取り込み

運用ブランチは一本の線なので、両側の gitlink は普通、片方がもう片方の子孫になる。子孫側へ揃える（祖先側を採ると gitlink が後退する）。pages を展開していない回に gitlink が衝突したら、取り込みごと取り消して止まる。

1. **衝突しなかった回**: git が index の gitlink を子孫側へ寄せている。取り込みの commit の後に 3 を行う。
2. **衝突した回**: clone の中で、両方の sha のコミットを持つことを `git cat-file -e '<sha>^{commit}'` で確かめる（無ければ運用ブランチ〔`shirokuma-flow config get pages.branch`・未設定なら `main`〕を fetch して確かめ直す）。`git merge-base --is-ancestor '<片方>' '<もう片方>'` を両向きに打ち、終了コードが 0 と 1 の組になる回だけ、親リポで `git update-index --cacheinfo` に mode `160000`・子孫側の sha・submodule のパスを渡して子孫側を採り、commit の前に 3 を行う。それ以外の結果は、取り込みごと取り消して止まる。
3. **clone を合わせる**: clone の `git status --porcelain --untracked-files=all` が空であることを確かめ、clone の中で `git switch --detach '<子孫側の sha>'` を打ち、親リポの `git ls-files -s -- '<submodule のパス>'` の sha と clone の `git rev-parse HEAD` が一致することを確かめる。空でない・一致しない回は、2 から来たなら commit せずに取り込みごと取り消して止まり、1 から来たなら次の commit も push もせずに止まる。

sha は 40 桁の 16 進だけであること、submodule のパスは `.gitmodules` の宣言から取り `gate vocab` の `isolatedTreeSubmodulesAllowlist` の条件を満たすことを、コマンド行へ載せる前に確かめる。
