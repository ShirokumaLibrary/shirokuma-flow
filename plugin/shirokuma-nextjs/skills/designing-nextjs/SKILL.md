---
name: designing-nextjs
description: Next.js（App Router）の設計支援。route 階層・server/client 境界・server action のデータフローを設計する（design-flow の設計の起案で作業セッションのメインが併読する・framework コンパニオン）。Use when Next.js のルーティングを設計するとき、server/client 境界を設計するとき。
model: opus
disable-model-invocation: true
---

# designing-nextjs（Next.js 設計支援）

- **目的**: 利用者の Next.js（App Router）の設計で、下の 4 点を実装の前に決める。
- **始める条件**: `design-flow` の設計の起案か、人が直接頼んだ回で、対象が Next.js の route・境界・server action である。
- **完了**: 対象に関わる観点の決定と理由が設計本文にある。

## 設計観点

1. **route 階層**: `app/**/page.tsx` の構成と、route group・動的 `[id]`・parallel `@slot` の使い分け。現状は `shirokuma-flow nextjs routes` で把握する（`nextjs` verb は拡張 `@shirokuma-library/nextjs` が入った環境にだけ在る。無ければ `app/` を直接読む）。
2. **server/client 境界**: 既定は server component。client にする範囲を葉に絞る。
3. **server action のデータフロー**: 認証 → 入力検証 → 認可と処理 → revalidate の順。client から呼ぶ境界を明示する。
4. **アノテーション方針**: どの単位を 1 画面（1 page）とみなすかを決める。各 `page.tsx` に `@screen <Name>` と、その画面（子の client component を含む）が呼ぶ server action の `@usedActions` を付ける。

## 出力

- 設計案の確認ビューは、生成するかを `html-report-criteria` で決め（既定は生成しない）、生成は `explainer-worker` へ委任する（本 skill の観点では HTML を作らない）。状態遷移は design-flow の flow verb で行う。
- 横断の決定を ADR に切り出したら、決めた内容（What）をどの文書に書くかを、規範 `docs-placement` 第 1 節の基準で決める。置き場のカテゴリは `shirokuma-flow gate vocab --field adr-landing-category` が返す値から選ぶ（この領域だけのカテゴリは無い）。

## リファレンス（要るときに Read する）

| ドキュメント | 内容 | 読むとき |
|---|---|---|
| [reference/patterns/route-design.md](reference/patterns/route-design.md) | route の構成・proxy（旧 middleware）の責務・認可を一元管理する構成の書き込みの口 | 観点 1・4 |
| [reference/patterns/boundary-design.md](reference/patterns/boundary-design.md) | server/client の合成・server action と route handler の選び方・再検証 | 観点 2・3 |
