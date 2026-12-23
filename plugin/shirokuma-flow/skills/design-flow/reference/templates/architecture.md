# アーキテクチャ対応表雛形（architecture）

DDD レベル L2（[../criteria/ddd-adoption.md](../criteria/ddd-adoption.md)）の課題で、BC を実装の所在へ対応づけるときに埋める雛形。プロジェクトの `domain/architecture.md` の下敷きにする。[bounded-contexts.md](bounded-contexts.md) と [domain-model.md](domain-model.md) の後に書く。

書き方の規律:

- **対応表は「BC → 実装の所在」だけを持つ**: 1 行 1 BC で、パッケージ / モジュールの所在と主な集約を書く。CLI verb や skill の全量は列挙しない。
- BC 名は行頭のセルに強調（`**…**`）で置く。`auditing-docs` の DDD レベル L2 検査は、行頭が `| **` で始まり、`**` の直後が空白・`*`・`|` 以外の行を数え、0 件なら `ddd-artifact-empty`(error) になる（雛形の記入例の行も 1 件に数えられる）。
- 表のヘッダ行は強調しない（強調するとヘッダ自身が数えられ、中身の無い対応表が検査を通る）。
- 決定の Why は ADR に置き、本書からは参照する。

---

```markdown
# アーキテクチャ導出（BC → 実装の所在）

[bounded-contexts](bounded-contexts.md) / [domain-model](domain-model.md) の BC・集約を、実装の所在（パッケージ / モジュール）へ対応づける。本表は **BC 導出の代表例**であり、稼働インベントリの正本は filesystem。

## BC → 実装の所在

| BC | 所在（パッケージ / モジュール） | 主な集約 | 備考 |
|---|---|---|---|
| **Order Fulfillment** | `packages/app/src/domain/` | Shipment | 記入例。自プロジェクトの BC・所在に置き換える（[ADR-xxxx]） |

## 次
各行の所在に対して実装単位（CLI verb / skill / agent / rule 等）を置く。

---

[ADR-xxxx]: {決定の Why を置いた ADR（ADR 正本ファイル等）への URL}
```
