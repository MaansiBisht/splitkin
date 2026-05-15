# Splitkin

Shared-expense and settlement platform. Multi-currency. Audit-grade. Editorial-finance UI.

## Quick start

```bash
pnpm install
cp .env.example .env.local
make up                 # postgres + redis via docker compose
make generate           # generate drizzle migration files from schema
make migrate
make seed
make dev                # http://localhost:3000
```

## Stack

- Next.js 15+ (App Router) · TypeScript strict
- Tailwind v4 · CSS-only theme
- tRPC + Zod · superjson
- Drizzle ORM · Postgres 16
- Better Auth (passkeys) — _stubbed in v0.1, wires next_
- BullMQ + Redis for recurring expenses
- bigint money primitives + property-tested splitter
- Vitest + fast-check
- Biome (lint + format)
- Docker Compose for local dev and Contabo deploy

## Layout

```
src/
├── app/                  Next.js routes (App Router)
├── components/           UI components
├── lib/
│   ├── money.ts          bigint minor-unit money primitives
│   ├── splitter.ts       equal/exact/shares splitters
│   └── trpc/             client + provider
├── server/
│   ├── db/               Drizzle schema + connection + seed
│   ├── trpc/             routers + context
│   └── workers/          BullMQ recurring jobs
└── styles/tokens.css     Editorial-finance design tokens
```

## What's in v0.1

- ✅ Domain model (users, groups, expenses, payers, shares, settlements, fx_rates, activity_events)
- ✅ Money primitives + property-tested splitter
- ✅ Editorial-finance theme tokens (Fraunces · Inter · JetBrains Mono)
- ✅ Group inbox screen with stubbed data
- ✅ tRPC router skeleton
- ✅ Docker Compose (postgres + redis dev infra; web + worker prod profile)
- ⏳ Better Auth wiring
- ⏳ Add-expense screen
- ⏳ Settlement engine (min-tx algorithm)
- ⏳ Receipt OCR
- ⏳ Recurring rules

## Deploy on Contabo

```bash
git clone <repo> splitkin && cd splitkin
cp .env.example .env
# edit .env → set BETTER_AUTH_SECRET, NEXT_PUBLIC_APP_URL, etc.
make prod-up
```

Caddyfile in `caddy/` — wire as a separate compose service when you point a domain.

## Engineering rules

- Money is **bigint minor units**. Floats are a bug.
- Validation at boundaries (Zod). Never trust external responses.
- Immutable patterns: edits create new versions, balances are derived.
- 80%+ test coverage on `src/lib/**` and `src/server/**`.
- Server-side authorization on every query. Never trust the client.
