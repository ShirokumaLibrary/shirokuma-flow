# 途中からの再開

課題のブランチが既にある回（前の作業セッションが途中で終わった）と、課題を閉じる open な PR がある回の入口。

- **目的**: 前の作業を失わず、済んだ段をやり直さずに、最初の未完の段から続ける。
- **完了**: 作業ツリーが課題のブランチ（か PR の head から切った続きのブランチ）にあり、再開する段が決まった。

段に入った後の手順と、判定不能の扱い・コマンド行へ載せる値の確かめ・push の先は `procedure.md` のとおり。

## 途中から続ける（課題のブランチが既に在る回）

課題のブランチとは、`shirokuma-flow branch name <課題#>` の `prefix` に `/<課題#>` か `/<課題#>-` が続く名前と、それに `-cont-<k>` が付いた名前である。`-cont-<k>` の付いた回は、比べる相手と push の先を、それを除いた名前の origin のブランチとする。

- **このツリーが課題のブランチを checkout している**: `gate worktree-isolation` の出力で、`checks.linkedWorktree` が `pass` で、`branch` が課題のブランチであることだけを確かめる（`verdict` が `not-isolated` でもよい。未コミットの変更は前の続きとして残す）。origin に比べる相手があれば fetch し、それが HEAD の祖先か HEAD と同じであることを確かめる（違えば何も書かずに止まる）。ブランチは切り直さない。実装サマリーに `quality.isolatedPrepareCommand` の記録が無い回だけ、「実装の段の入口」の 2〜4 を通す。
- **手元にあるが checkout していない**: 「分離の確かめ」を通してから `git switch '<課題のブランチ>'` で移り（別の作業ツリーが使っていて移れなければ止まる）、上と同じ祖先の確かめをして、「実装の段の入口」の 2〜4 を通す。
- **origin にだけある**: 下の「是正の続き」と同じ形（`--head '<課題のブランチ>'`）で切り直す。

`begin` は打ち直さない。再開する段は、`implement-flow` の `reference/docs/recovery.md` の「再開する段の決め方」に従い、実状態で決める。控えのファイルからは、続けるのに要る値（base・巡の数など）だけを取る。PR がある回は、PR のレビューの段の残りから続ける。

## 是正の続き（課題を閉じる open な PR がある回）

このツリーが PR の head（か `<head>-cont-<k>`）を既に checkout している回は、上の「途中から続ける」に従う。それ以外の回は次のとおり切り直す。

1. `pr show` の `head` を取り、課題のブランチの形で、`..` を含まず、base・mainline・統合ブランチ（`epic/` で始まるもの）のどれでもないことを確かめる。満たさなければ、fetch も切り替えもせずに止まる。
2. `git fetch origin '<head>'` を打ってから、`procedure.md` の「分離の確かめ」を通す（`gate worktree-isolation` には `--head '<head>'` を足す）。
3. `git switch --detach 'origin/<base>'` で移り、`shirokuma-flow config get quality.isolatedPrepareCommand` の値を実装サマリーに書く（base 側の値を記録するため。打つのは次の後）。
4. `shirokuma-flow branch start <課題#> --base '<base>' --head '<head>'` を打つ。`<head>-cont-<k>` が切れる。分岐は「実装の段の入口」1 と同じ。
5. 「実装の段の入口」の 2 の `verify run`・3・4 を通し、PR のレビューの段（`review-flow` の段の順序）の残りから続ける。push は `HEAD:refs/heads/<head>` で送る。
