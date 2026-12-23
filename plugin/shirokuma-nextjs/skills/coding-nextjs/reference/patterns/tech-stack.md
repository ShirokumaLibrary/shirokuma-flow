# 推奨技術スタック

アプリ層（Next.js）の推奨技術スタック。何も選んでいないプロジェクトの出発点で、**上書きしてよい**。選定済みのプロジェクトの決定は変えない。各領域は独立に差し替えられる（例: テストランナーを替えても TypeScript の方針は保てる）。

## 選定表

| 領域 | 採用 | 裏付け | 理由 |
|------|------|------|------|
| Next.js | 16 系 | 下の「推奨版と確かめ方」節 | — |
| TypeScript | 6 系（`eslint-config-next` が宣言する範囲に入る版） | 使用実績あり（6.0.3。CLI のパッケージでの実績で、Next.js アプリではない） | — |
| Vitest | 4 系 | 使用実績あり（4.1.11。CLI のパッケージでの実績で、Next.js アプリではない） | — |
| ESLint | 10 系 | 雛形で lint が動くことを確認（`create-next-app` 16.5.3・ESLint 10.17.0） | 9 系は配布元が保守を終えている（2026-12 時点） |
| Tailwind CSS | v4 系（CSS-first） | 使用実績の裏付けなし。方針が変わりやすい | shadcn の前提依存 |
| shadcn/ui | Tailwind v4 対応版 | 使用実績の裏付けなし。方針が変わりやすい | copy-in 方式（コードをプロジェクト内に持つ）で、改変・撤去が容易 |

裏付けのない行は、採用前に現行版の公式ドキュメントで方針が変わっていないかを確かめる。

## 推奨版と確かめ方

下表はプラグイン作成時点（2026-10。ESLint の行は 2026-12）の推奨で、設定時は次を打ち、返った最新版・導入先の版・既知の脆弱性で版を決める（`versions` はコア CLI の verb で、拡張パッケージは要らない。リポ直下で打てば、npm / pnpm の workspaces は各パッケージまで読む）。

```bash
shirokuma-flow versions --npm next react typescript vitest tailwindcss eslint eslint-config-next --node-lts
```

- **読み方**: 各要素の `latest` が推奨する版、`current` が導入先の版、`vulnerabilities` が導入済みの版の既知の脆弱性。`verified` が `false` なら、`unverified` の要素（`current` が `unreadable` の要素を含む）は確かめられていない（問題なしではない）ので、下表の確かめる先を読むか人に伝える。
- **新しいメジャー**: `latest` が下表より新しいメジャーを返したら、新しく作るプロジェクトはそのメジャーを採る（ESLint と TypeScript は次の項を通ったときだけ）。既存の導入先ではメジャーを固定し（マイナー / パッチは追従してよい）、上げるのはメジャーの移行として人に確かめる。
- **ESLint と TypeScript は `latest` だけで決めない**: `versions` は peer の宣言を見ない。ESLint は、`eslint-config-next` の直下の依存（プラグイン）がそのメジャーを宣言しているかを `npm view '<依存の名前>@<範囲>' peerDependencies.eslint` で 1 つずつ確かめてから上げる。宣言の足りない依存は、その名前だけに `overrides` を掛け、違反を入れたファイルでルールが動く（報告が出る）ことを見る。lint が例外で止まるか報告が出ないなら、前のメジャーに留める。TypeScript は、`eslint-config-next` 本体の `peerDependencies` の `typescript` の範囲に入る版にする。どちらも既存の導入先でも同じで、メジャーを上げ下げする前に人に確かめる。
- **コマンドが無い・失敗した回**（`versions` を持たない古い CLI・ネットワークが無い環境）: 全要素を未確認として扱い、下表の確かめる先とともに人に伝える。下表の値で確かめたことにしない。
- **最低版**: Next.js の行の最低版はセキュリティ告知による下限で、CLI の結果によらず満たす（告知で上がりうるので、`vulnerabilities` が空でないときは告知の置き場で確かめる）。

| 対象 | 作成時点の推奨 | 確かめる先 |
|------|------------|----------|
| Next.js | 16 系（16.4.1 以上。それより前の 16 系にはセキュリティ告知の脆弱性が残る） | https://nextjs.org/blog ・ https://github.com/vercel/next.js/releases ・ https://github.com/vercel/next.js/security/advisories |
| TypeScript | 6 系 | https://github.com/microsoft/TypeScript/releases |
| Vitest | 4 系 | https://github.com/vitest-dev/vitest/releases |
| Tailwind CSS | v4 系 | https://github.com/tailwindlabs/tailwindcss/releases |
| shadcn/ui | Tailwind v4 対応版 | https://ui.shadcn.com/docs/changelog |
| ESLint | 10 系 | https://github.com/eslint/eslint/releases |
| Node.js | LTS 系列を使う | https://nodejs.org/en/about/previous-releases |

## cdk-nextjs をデプロイ先にする場合の互換メモ

本番 AWS デプロイに cdk-nextjs を採用する場合だけ、アプリ側に次が要る（実際のデプロイで裏付けていない暫定のメモ）。ほかの構成には当てない。

- **`adapterPath`・Next.js・Node.js・Docker の要件は、cdk-nextjs の版で変わる**。0.5 系（0.5.16）は Next.js 16.2 以上・Node.js 24（または LTS）で、`adapterPath` と Docker が要る。0.8 系（0.8.10）は Next.js 16.4.5 以上・Node.js 22.2 以上で、`adapterPath` は通常要らず、Docker は Containers の construct だけに要る。ほかの版は、固定した版の README と型定義で確かめる。安全な版の下限（16.4.1）は上の節で別に満たす。
- **`output: "standalone"` を使わない**: cdk-nextjs は standalone 出力の前提と両立しない。汎用コンテナ経路向けの standalone 設定は外す（汎用コンテナ経路＝cdk-nextjs を使わず、ECS Fargate などで自前で組む構成）。

construct の選定・キャッシュ層・コストは、インフラの設計で決める（ここでは扱わない）。
