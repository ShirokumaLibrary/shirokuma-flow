# Content Security Policy（CSP）パターン

nonce ベースの CSP を、開発と本番でディレクティブを分けて当てる。

## 先に決めること

- **nonce を使うページは、動的レンダリングにする**（静的生成・ISR は使えない）。自動では切り替わらないので、ルートの layout で `headers()` を読むか、page で `await connection()`（`next/server`）を呼ぶ。静的のまま残ったページは、ビルドは通るのに本番で script が止まる。静的に配りたいページがあるなら、nonce を使う範囲を先に決める。部分的な事前レンダリング（PPR・`cacheComponents`）とは両立しない（静的な部分の script に nonce が付かない）。
- nonce はリクエストごとに作る（使い回すと意味が無くなる）。

## ディレクティブ

| ディレクティブ | 本番 | 開発で変えるもの |
|---|---|---|
| `default-src` | `'self'` | — |
| `script-src` | `'self' 'nonce-<値>' 'strict-dynamic'` | `'unsafe-eval'` を足す（React が eval を使う）。**本番には持ち込まない** |
| `style-src` | `'self' 'nonce-<値>'` | nonce の代わりに `'unsafe-inline'`（nonce と並べると `'unsafe-inline'` は無視される） |
| `img-src` | `'self' data: blob:` | — |
| `font-src` | `'self' data:` | — |
| `connect-src` | `'self'` | `ws: wss:` を足す（HMR の WebSocket） |
| `frame-ancestors`・`object-src` | `'none'` | — |
| `base-uri`・`form-action` | `'self'` | — |
| `upgrade-insecure-requests` | 付ける | 付けない |

## 配り方

`proxy.ts`（Next.js 16 で `middleware.ts` から改名。15 以前は `middleware.ts` と `middleware` 関数）で nonce を作り、CSP を**リクエストヘッダと応答ヘッダの両方**に載せる。Next.js はリクエストの CSP ヘッダから nonce を読み、自分の script に付ける。

```typescript
// proxy.ts（buildCspHeader は上の表を組み立てる自作の関数）
export function proxy(request: NextRequest) {
  const nonce = Buffer.from(crypto.randomUUID()).toString("base64")
  const csp = buildCspHeader(nonce, process.env.NODE_ENV !== "production")

  const requestHeaders = new Headers(request.headers)
  requestHeaders.set("x-nonce", nonce)
  requestHeaders.set("Content-Security-Policy", csp)

  const response = NextResponse.next({ request: { headers: requestHeaders } })
  response.headers.set("Content-Security-Policy", csp)
  return response
}
```

- 自分で書く `<Script>` や script には、`(await headers()).get("x-nonce")` で読んだ値を `nonce` に渡す。
- matcher では、CSP の要らない静的ファイル（`_next/static`・`_next/image`・`favicon.ico`）と `next/link` の prefetch を除く。**同じ proxy に認証のリダイレクトを置くなら、prefetch は除かない**（除外はクライアントが付けられるヘッダで決まり、認証も飛ばせる）。

## 違反が出たとき

- 初期の JS が `script-src` で止まる: リクエストヘッダに CSP を載せていないか、ページが静的に作られている（「先に決めること」の方法で動的にする）。
- inline style が止まる: 外部 CSS か nonce 付きへ移せないかを先に見る。

## 緩めるのは必要な分だけ

ライブラリの実際の挙動で要ると確かめた分だけ緩め、どのライブラリの何のためかをコメントに残す（依存を外したときに締め直すため）。

- 実行時に inline style を注入するライブラリ（ポップオーバーの配置・アニメーション・テーマ切替）: `style-src` を `'self' 'unsafe-inline'` にする。
- `blob:` URL から Web Worker を作るライブラリ（エディタ・重い変換）: `worker-src 'self' blob:`。
- 外部ストレージの画像: `img-src` にそのオリジンだけを足す。
