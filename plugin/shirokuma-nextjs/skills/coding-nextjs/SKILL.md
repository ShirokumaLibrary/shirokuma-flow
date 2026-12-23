---
name: coding-nextjs
description: Next.js（App Router）の実装支援。page/component/server action を規約に沿って実装しアノテーションを付ける（implement-flow の実装の段で作業セッションのメインが併読する・framework コンパニオン）。Use when Next.js のコードを実装するとき、page/component を実装するとき。
disable-model-invocation: true
---

# coding-nextjs（Next.js 実装支援）

- **目的**: 利用者の Next.js（App Router）のコードを、下の規約に沿って実装する。
- **始める条件**: `implement-flow` の実装の段（是正の回を含む）か、人が直接頼んだ回で、変更の対象が Next.js のコードである。
- **完了**: [reference/criteria/checklist.md](reference/criteria/checklist.md) の、変更に関わる項目をすべて満たすか、満たさない理由を書いた。品質ゲート・commit・PR 作成はこのスキルでは行わず、`implement-flow` の段 4・段 5 へ戻る。

## 実装規約

1. **server component 既定**: `"use client"` は state / effect / event / ブラウザ API が要る最小の葉だけに付ける。
2. **server action**: 認証 → 入力検証（zod 等）→ 認可と処理 → revalidate / redirect の順。client 入力を信頼しない。
3. **データフェッチ**: server component で直接取る。client へは props か server action で渡す。
4. **アノテーション**: `page.tsx` に `@screen <Name>` と `@usedActions <action>, …`（その画面が呼ぶ server action。子の client component が呼ぶものも page に書く）を付ける。`shirokuma-flow nextjs feature-map` は page ファイルだけを読み、`@screen`・`@usedActions` と page の import を拾う。route はファイルの位置から導くので `@route` は要らず、`@usedComponents` は読まない。
5. **命名・構造**: route group で整理し、公開面は barrel export で示す。app 間 import（ある route 配下のモジュールを別の route から import する）を避ける。

`nextjs` verb は、拡張 `@shirokuma-library/nextjs` が入った環境にだけ在る。在るかの判定と、無いときの扱いは checklist.md §4 の「前提」に従う。

## リファレンス（要るときに Read する）

| ドキュメント | 内容 | 読むとき |
|---|---|---|
| [reference/templates/page.tsx.template](reference/templates/page.tsx.template) | page の雛形 | page を作る |
| [reference/templates/server-action.ts.template](reference/templates/server-action.ts.template) | server action の雛形（認証→検証→処理→revalidate・ActionResult） | action を作る |
| [reference/templates/form-component.tsx.template](reference/templates/form-component.tsx.template) | client フォームの雛形 | client component を作る |
| [reference/templates/server-action.test.ts.template](reference/templates/server-action.test.ts.template) | action のテストの雛形 | テストを書く（実装より先） |
| [reference/templates/component.test.tsx.template](reference/templates/component.test.tsx.template) | コンポーネントのテストの雛形 | テストを書く（実装より先） |
| [reference/patterns/server-client-boundary.md](reference/patterns/server-client-boundary.md) | 境界・データフェッチ・構造 | 規約 1・3・5 |
| [reference/patterns/server-action.md](reference/patterns/server-action.md) | 認可・CSRF・redirect・分割 | 規約 2 |
| [reference/patterns/hydration.md](reference/patterns/hydration.md) | hydration 不一致の対策 | client UI を作る |
| [reference/patterns/csp.md](reference/patterns/csp.md) | nonce ベースの CSP | CSP・セキュリティヘッダを入れる |
| [reference/patterns/testing.md](reference/patterns/testing.md) | Next.js 固有のモック・E2E の規律 | テストを書く |
| [reference/patterns/streaming-sse.md](reference/patterns/streaming-sse.md) | SSE を route handler から出すときの関係 | サーバー→ブラウザのリアルタイム配信を作る |
| [reference/criteria/checklist.md](reference/criteria/checklist.md) | 完了前の自己検査 | 完了の前（毎回） |
| [reference/patterns/tech-stack.md](reference/patterns/tech-stack.md) | 推奨する技術スタックと版の確かめ方 | 依存・版を選ぶ |
