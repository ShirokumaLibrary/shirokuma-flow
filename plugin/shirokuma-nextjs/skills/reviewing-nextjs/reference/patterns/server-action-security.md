# server action 安全性: 検出 → 修正方針

criteria NH2 の各項目を、PR 差分からどう検出し、どう直させるか。対象ファイルは `grep -rn "use server" app lib`（`src/` 構成ならその下）で挙げ、export 関数を 1 つずつ見る。

| 項目 | 検出 | 修正方針 |
|---|---|---|
| 1. 認証チェックの欠落 | export 関数の先頭付近に認証呼び出し（`requireUser` / `verifySession` 等）が無い。読み取り action も見る | 全 action の最初に認証を置き、未認証は `UNAUTHORIZED` の構造化レスポンスで返す |
| 2. 入力検証の欠落・マスアサインメント | `formData.get(...) as string` の直接使用・`Object.fromEntries(formData)` や `{ ...input }` がデータ操作に渡っている（ロール等の意図しないフィールドが書き込める） | スキーマで `safeParse` し、失敗は `VALIDATION_FAILED`、成功時は `validated.data` の明示フィールドだけを渡す |
| 3. 所有権 / 権限チェックの欠落（IDOR） | id を受け取る更新・削除で、操作前に現リソースの所有者・権限を引いて比べていない（id の存在チェックだけでは不足） | 認証・検証の後、データ操作の前に所有権とロールを確かめ、`NOT_FOUND` と `FORBIDDEN` を区別して返す |
| 4. 内部エラー詳細の露出 | catch 節で `error.message` / `String(error)` を戻り値に入れている（接続情報・SQL の断片が出る） | 詳細はサーバログだけに残し、client へは汎用メッセージと `INTERNAL_ERROR` を返す |
| 5. fail-open | 認証・認可・CSRF 検証を try/catch で包み、catch の後も処理が続く。`redirect()` を try 内で呼び catch が rethrow していない（redirect は throw するので、握りつぶすと成功扱いで遷移しない） | 認証・認可の失敗は即 return / throw。`redirect()` は try の外で呼ぶか、catch で rethrow する |
| 6. `"use server"` の露出範囲過多 | action 以外の値の export（関数・定数・スキーマ）がある。型だけの export（`export type` / `export interface`）はコンパイルで消えるので対象外 | `"use server"` の無い別ファイルへ移すか、export しない |
| 7. オープンリダイレクト | client 由来の値（`callbackUrl` 等）が検証なしで `redirect(...)` / `window.location.href` に渡っている | `new URL(url, <自分のオリジン>)` で解析して `origin` の一致を確かめ、解析後の `href` を渡し（`pathname` だけを渡す形も、`/.//evil.example` で外部へ飛びうるので不足と指摘する。先頭の `/`・`//` だけの判定は、`\` やタブを挟んだ値を通すので不足と指摘する）、不正値は既定のパスへ落とす |
| 8. CSRF / 出所検証の構成漏れ | リバースプロキシ・マルチドメイン構成（rewrites・複数ホスト運用）で Origin と Host（`X-Forwarded-Host`）が一致しないのに、`serverActions.allowedOrigins` が無い。公開フォーム action に出所検証が無い | 信頼するホストだけを `allowedOrigins` に足す。明示の検証では Origin / Referer を期待オリジンと比べ、両方無い要求は拒否する |
| 9. タイミングによる情報漏洩（認証系 action のみ） | ログイン等が「ユーザー不存在で早期 return / 存在時のみパスワード検証」になっている（応答時間で存在が分かる） | 失敗経路の応答時間を揃え（不存在時もダミーの検証を行う）、エラーメッセージも存在 / 不存在で同一にする |
