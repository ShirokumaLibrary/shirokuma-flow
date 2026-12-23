---
name: reviewing-nextjs
description: Next.js（App Router）のレビュー支援。server/client 境界・server action の安全性・アノテーション整合をレビューする（review-flow のレビューの担い手が併読する・framework コンパニオン）。Use when Next.js のコードをレビューするとき、server action の安全性を確認するとき。
model: opus
disable-model-invocation: true
---

# reviewing-nextjs（Next.js レビュー支援）

- **目的**: 利用者の Next.js（App Router）の PR を、コアのレビュー観点に Next.js 固有の観点を足して判定する。
- **始める条件**: `review-flow` のレビューか、人が直接頼んだ回（変更の無い既存のコードの点検を含む）で、対象が Next.js のコードを含む。レビューの担い手（review-worker）は本 SKILL.md と reference を Read で読む（Skill では起動しない）。
- **完了**: [reference/criteria/nextjs.md](reference/criteria/nextjs.md) の観点を差分に当て、結果をコアの判定に合算した。機械検査で確かめられなかった項目は、そのことをレビュー報告に書いた。

## レビュー観点

1. **server/client 境界**: 不要な `"use client"`・client 境界からの秘密 / サーバ専用 import の漏れ。
2. **server action の安全性**: 認証・入力検証・権限・CSRF・`"use server"` の露出範囲。
3. **データフェッチの場所**: client での取得・N+1・revalidate 漏れ。
4. **アノテーション整合**: page の `@screen` / `@usedActions` が実装と一致するか（`shirokuma-flow nextjs feature-map` の出力と突き合わせる）。
5. **構造**: route group / 動的セグメントの誤り・app 間 import。

## `nextjs` verb が無い環境

`shirokuma-flow nextjs lint` / `feature-map` は、拡張 `@shirokuma-library/nextjs` が CLI を起動した cwd の `package.json` の (dev)dependencies に在るときだけ使える。在るかは `shirokuma-flow describe` の subcommands に `nextjs` が出るかで判定する。無ければ手動の grep と目視（`@screen` が PascalCase か・アノテーションと実装の対応）で代え、代えたことをレビュー報告に書く（機械検査を回したと読まれないようにするため）。

## スクリーンショット撮影（Playwright MCP・任意）

UI の視覚確認が要るときに行う。撮るのは MCP の browser ツールを使えるセッション（作業セッションのメインか人）で、review-worker と headless CI では撮れない。review-worker は、撮った画像が渡されれば所見の根拠として読む。

1. `shirokuma-flow nextjs screenshots` で、`@screenshot` アノテーションから撮影計画（route・viewport・auth・waitFor）を出す。
2. 稼働中のアプリに対し、各エントリで `browser_resize`（viewport があれば）→ `browser_navigate <route>` →（waitFor があれば）`browser_wait_for` → `browser_take_screenshot`。`auth: required` は認証セッションを用意してから撮る。

Playwright は同梱しない。使うプロジェクトが `.mcp.json` に `@playwright/mcp` を足し、ブラウザを入れる（書式とコマンドは `@playwright/mcp` の README）。

## リファレンス

| ドキュメント | 内容 | 読むとき |
|---|---|---|
| [reference/criteria/nextjs.md](reference/criteria/nextjs.md) | 観点 1〜5 のハード / ソフト観点 | 毎回 |
| [reference/patterns/server-action-security.md](reference/patterns/server-action-security.md) | action の安全性の検出と修正方針 | 観点 2 |
| [reference/patterns/boundary-violations.md](reference/patterns/boundary-violations.md) | 境界違反の検出と修正方針 | 観点 1・3・5 |
| [reference/patterns/hydration.md](reference/patterns/hydration.md) | hydration 不一致の検出と深刻度の目安 | client UI の変更 |
