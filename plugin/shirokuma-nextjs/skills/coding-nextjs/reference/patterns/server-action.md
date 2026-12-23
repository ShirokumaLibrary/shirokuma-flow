# server action 構造パターン

SKILL.md 規約 2 の詳細。コードの形は [../templates/server-action.ts.template](../templates/server-action.ts.template) を使い、認証・データ層はプロジェクトの実装に差し替える。

## 順序

1. **認証**: 最初に確かめる。読み取りだけの action でも省かない（action は public な HTTP エンドポイントである）。
2. **入力検証**: zod 等のスキーマで server 側で必ず行う（client 側の検証は UX 用で、防御ではない）。
3. **認可と処理**: 更新・削除の前に、そのユーザーがそのリソースを操作してよいか（所有権・ロール）を確かめる（IDOR 防止）。複数のテーブルにまたがる書き込みはトランザクションでまとめる。
4. **revalidate / redirect**。

## 戻り値とエラー

- throw ではなく、成功 / 失敗の判別 union `ActionResult` で返し、エラーコード（`UNAUTHORIZED` / `VALIDATION_FAILED` / `NOT_FOUND` / `FORBIDDEN` / `INTERNAL_ERROR` 等）を付ける。
- 内部エラーの詳細（例外メッセージ・スタック）を client に返さない。`error.message` の素通しは禁止（接続情報や SQL の断片が漏れる）。詳細はサーバログだけに残す。

## マスアサインメントの禁止

データ操作へ渡すのは、検証済みスキーマの出力の明示フィールドだけにする。`Object.fromEntries(formData)` や受信オブジェクトの丸ごとの展開は、意図しないフィールド（ロール等）まで書き込めるので禁止。

## "use server" の露出範囲

`"use server"` を付けたファイルの export 関数は、すべて HTTP 経由で呼べるエンドポイントになる。action 以外のヘルパーは、`"use server"` の無い別ファイルに置くか、export しない。

## CSRF・リクエスト出所の検証

組み込みの Origin / Host 比較がある（Origin の無い要求は比較されない）。リバースプロキシ・マルチドメイン構成でホストが一致しないときは、`serverActions.allowedOrigins` に信頼するホストだけを足す。公開フォーム等で明示の検証を足すときは、Origin（無ければ Referer）を期待オリジンと比較し、両方無い要求と URL として読めない値は拒否する。

## オープンリダイレクト防止

client から渡された URL へそのまま redirect しない。`new URL(url, <自分のオリジン>)` で解析し、`origin` が自分のオリジンと一致するものだけを許して、解析後の `href`（自分のオリジンを含む絶対 URL）へ飛ばす。`pathname` だけを渡さない（`/.//evil.example` は解析後の `pathname` が `//evil.example` になる）。ほかは既定のパスへ落とす。先頭の文字列だけの判定（`/` で始まり `//` で始まらない）は、`/\` 始まりやタブ・改行を挟んだ値を通すので使わない（ブラウザは `//` と読み、外部へ飛びうる）。

## redirect は throw する

`redirect()` は例外を投げて制御を移す。try の外（成功が確定した後）で呼ぶか、catch で rethrow する。テストのモックも throw させる。

## ファイル分割

300 行 or 8 関数を超えたら、`lib/actions/<対象>/` の `index.ts`（barrel。既存の import パスを保つ）・`queries.ts`・`mutations.ts`・`types.ts`（型・定数）へ分ける。単一エンティティの CRUD と、複数エンティティにまたがる業務処理を同じファイルに混ぜない。分割してもテストの置き場所は変えない。
