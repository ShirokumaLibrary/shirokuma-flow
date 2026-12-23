# permission-deny（`.shirokuma/config.yaml` の書き換えを止める設定例）

導入先が任意で置く設定。AI の編集ツールによるうっかりした書き換えを止める。置かなくても `changing-config` の手順は変わらない。

`.claude/settings.json` の `permissions.deny` に置く。

```json
{
  "permissions": {
    "deny": ["Edit(/.shirokuma/config.yaml)"]
  }
}
```

- **`Edit(...)` の 1 つで足りる**: Claude Code の `Edit` の規則は、ファイルを書く組み込みツール（Edit・Write・NotebookEdit など）すべてに掛かる。`Write(...)` は参照されず、素の `"Write"`（パスなし）はツールそのものを使えなくするので置かない。
- **パスは `/` 始まりで書く**: `/` は設定ファイルの置き場所が基準である（ファイルシステムの根ではない）。素のパスは現在のディレクトリが基準で、サブディレクトリから始めたセッションでは当たらないことがある。
- 配布物の規範は CLI に同梱され、導入先に写しが無いので、配布物の規範のための deny は要らない。規範を足す・変えるなら、置き場は導入先の `.shirokuma/rules/`。
- **置いたら確かめる**: 書き方を誤った規則は、その項目だけが黙って読み飛ばされる。新しいセッションで ①Edit ツールと Write ツールで `.shirokuma/config.yaml` を書こうとして拒否される ②`/permissions` に規則が警告なしで載っている、の 2 つを確かめる（Claude Code の公式ドキュメントで確かめた書き方で、版によって変わりうる）。

## 限界

- Claude Code が見分けるファイル操作のコマンド（`sed`・`tee` など）とリダイレクト（`> file`）も止まる。スクリプト（`python`・`node` など）のように自分でファイルを開くプロセスは止まらない。
- **`shirokuma-flow config set` / `config unset` は止まらない**（設定スキルはこの経路で書き換える）。人のエディタでの編集も止まらない。
- 意図した迂回は止めない（fail-open）。全プロセスを止めるには OS レベルのサンドボックスが要る。
