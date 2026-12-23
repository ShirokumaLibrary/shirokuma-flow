# Next.js テストパターン

Next.js だから要るモックと E2E の規律。TDD の刻み方と @testdoc の書き方は、実装の段（コア `implement-flow`）の定めに従う。コードの形は雛形（[../templates/server-action.test.ts.template](../templates/server-action.test.ts.template)・[../templates/component.test.tsx.template](../templates/component.test.tsx.template)）を使う（[tech-stack.md](tech-stack.md) の推奨に合わせて Vitest の API で書いてある）。

## Next.js ランタイムのモック（ユニットテスト）

`next/cache`・`next/headers`・`next/navigation` をモックする。`headers()` は Promise を返す形にし、`redirect` は本物と同じく throw させて `rejects.toThrow` で確かめる。

```typescript
vi.mock("next/headers", () => ({ headers: vi.fn().mockResolvedValue(new Headers()) }))
vi.mock("next/navigation", () => ({
  useRouter: () => ({ push: vi.fn(), replace: vi.fn(), back: vi.fn() }),
  usePathname: () => "/",
  useSearchParams: () => new URLSearchParams(),
  redirect: vi.fn((url: string) => { throw new Error(`NEXT_REDIRECT:${url}`) }),
}))
```

## データ層のモック

- action の単体テストでは、データ層（ORM / クエリ層）をモジュール境界でモックし、実 DB に繋がない。
- 一意・ロック・トランザクションなど DB の決まりは、モックでは確かめられない。本物の DB で action の処理を通す統合テストで確かめる（モックだけのテストが緑でも、DB の決まりは未確認として扱う。層の分け方の補足はコア implement-flow の `reference/docs/test-layers.md`）。
- 確かめるのは振る舞い（戻り値・revalidate の呼び出し・データ層に渡った引数）。モックの内部の呼び出し回数を細かくアサートしない。

## server action の最低テストケース

| ケース | 内容 |
|--------|------|
| 正常系 | 成功レスポンス＋`revalidatePath` / `redirect` の発火 |
| 未認証 | `UNAUTHORIZED` を返し、データ層が呼ばれない |
| 検証エラー | `VALIDATION_FAILED` を返し、データ層が呼ばれない |
| 権限なし | 所有権チェックで `FORBIDDEN`（更新・削除がある場合） |

## コンポーネントテスト（Testing Library）

- `getByRole` / `getByLabelText` / `getByText` を優先する。CSS セレクタ・test-id は最終手段。
- フォーム送信は server action をモックし、渡った FormData の中身・失敗時のエラー表示・`isPending` 中の disabled を確かめる。

## E2E（Playwright 等）の規律

- **任意の時間待ち禁止**: `waitForTimeout` でなく条件待ち（`expect(...).toBeVisible()` 等）にする。
- **条件付き skip 禁止**: 前提データが無いときは、skip でなく前提の存在をアサートする（無いならテスト環境の不備）。
- **force click 禁止**: `click({ force: true })` は実 UI の問題を隠す。ビューポートの調整か UI の修正で直す。
- **テスト分離**: `beforeEach` で cookie・サーバ側の状態をクリアする。共有状態を変えるテスト群は serial 実行にする。
- 視覚確認が要る画面は `@screenshot` を付け、`shirokuma-flow nextjs screenshots` の撮影計画に載せる（撮影はレビューの段で行う）。

完了前に打つ検証コマンドは [../criteria/checklist.md](../criteria/checklist.md) の §4・§7・§8。
