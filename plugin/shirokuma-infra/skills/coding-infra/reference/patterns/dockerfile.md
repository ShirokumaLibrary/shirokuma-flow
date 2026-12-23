# Dockerfile パターン集

Dockerfile と `.dockerignore` の決まり。レジストリへの push・CI/CD・本番デプロイは対象外。

## どの Dockerfile を書くか（デプロイ先で分かれる）

判定軸は「cdk-nextjs をデプロイ先にするか」。汎用コンテナ経路は、cdk-nextjs を使わず ECS Fargate などで自前で組む構成を指す。cdk-nextjs の Containers の construct は、コンテナで動いても cdk-nextjs の側に入る。

| デプロイ先 | next.config | 書く Dockerfile |
|-----------|------------|----------------|
| 汎用コンテナ経路 | `output: "standalone"` | 下の standalone マルチステージ（非 Next.js の Node アプリは「汎用 Node.js アプリ」節） |
| cdk-nextjs | `output: "standalone"` は使わない（両立しない）。`adapterPath` の要否は版で変わる | 本番用は書かない（cdk-nextjs が作る）。ローカル compose を使うなら `base`・`deps`・`dev` の 3 ステージだけを置く |

Next.js はどちらの経路でも 16.4.1 以上（セキュリティ告知による下限。告知で上がりうるので `shirokuma-flow versions --npm next` の `vulnerabilities` で確かめる）。cdk-nextjs をデプロイ先にするなら、固定した cdk-nextjs の版の要件も満たす（0.5 系は Next.js 16.2 以上で `adapterPath` が要る。0.8 系は 16.4.5 以上で通常は要らない）。

## Next.js standalone マルチステージビルド

```dockerfile
# syntax=docker/dockerfile:1

FROM node:24-alpine AS base
RUN corepack enable

FROM base AS deps
WORKDIR /app
COPY package.json pnpm-lock.yaml* ./
RUN --mount=type=cache,id=pnpm,target=/root/.local/share/pnpm/store \
    pnpm install --frozen-lockfile

FROM base AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
ENV NEXT_TELEMETRY_DISABLED=1
RUN pnpm build

FROM base AS runner
WORKDIR /app
ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1
RUN addgroup --system --gid 1001 nodejs && \
    adduser --system --uid 1001 nextjs
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static
COPY --from=builder --chown=nextjs:nodejs /app/public ./public
USER nextjs
EXPOSE 3000
ENV PORT=3000
ENV HOSTNAME="0.0.0.0"
CMD ["node", "server.js"]
```

- standalone 出力は `.next/static` と `public` を含まないので、別にコピーする。
- npm を使うなら、キャッシュマウントは `target=/root/.npm`。

## ローカル開発用の dev ステージ

ローカル compose の `app` サービス（雛形 `docker-compose.dev.yml.template` の `target: dev`）が名指すステージ。`deps` の後に足す。本番イメージには使わない。

```dockerfile
FROM base AS dev
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
ENV NEXT_TELEMETRY_DISABLED=1
EXPOSE 3000
CMD ["pnpm", "dev", "--hostname", "0.0.0.0"]
```

compose はソースを `.:/app` でバインドマウントし、`/app/node_modules` を匿名ボリュームにする。匿名ボリュームは初回にイメージの `/app/node_modules` で埋まるので、ホストの `node_modules` で上書きされない。

## 汎用 Node.js アプリ

上と同じ形で、`builder` が作った成果物と本番の依存（`pnpm install --frozen-lockfile --prod`）だけを `runner` へ `--chown` 付きで写し、non-root で起動する。

## 安全の決まり

- **non-root で実行する**（`USER` を必ず書く。侵害されたコンテナの権限を狭める）。
- **秘密値を `ARG` / `ENV` に渡さない**（イメージの履歴に残る）。ビルド時に要るなら BuildKit の secret マウント、実行時は環境変数の注入を使う。`NEXT_PUBLIC_*` はビルド時に埋め込まれ、公開される。
- **`**/.env*` を `.dockerignore` に入れる**（実値をビルドコンテキストに入れない。`**/` が無いとコンテキストの直下だけに効き、`apps/*/.env` などが残る）。
- ネイティブモジュール（bcrypt・canvas 等）が Alpine で動かないときは `node:24-slim` に替える。

## .dockerignore

```gitignore
node_modules
.next
dist
build
coverage
**/.env*
.git
*.log
*.md
docs
infra
cdk.out
cdk.context.json
Dockerfile*
docker-compose*
compose*.y*ml
.dockerignore
```

`infra`・`cdk.out`・`cdk.context.json` は、リポのルートをビルドコンテキストにする経路（`coding-cdk` の手書きの construct `AppService`＝ECS + ALB）で、CDK のコードとアカウント ID などの機微情報がイメージに混ざるのを防ぐ（infra を submodule に分けても、同じコンテキストに入れば混ざる）。cdk-nextjs の経路は、construct に渡した Next.js プロジェクトの場所の配下だけをビルドするので要らない。逆に、cdk-nextjs がイメージを作る版・構成では `.next` の行を入れない（イメージが `.next/standalone` を COPY する）。
