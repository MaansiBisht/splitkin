#!/usr/bin/env bash
# Splitkin scaffold bootstrapper.
# Idempotent: re-running overwrites generated files; pnpm-lock and node_modules untouched.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

echo "→ Splitkin scaffold @ $ROOT"

mkdir -p \
  src/app/api/trpc/\[trpc\] \
  src/app/\(app\)/groups/\[groupId\] \
  src/app/\(auth\)/login \
  src/components/ui \
  src/components/expense \
  src/components/group \
  src/lib \
  src/lib/trpc \
  src/server/db \
  src/server/trpc/routers \
  src/server/workers \
  src/styles \
  drizzle \
  docker/postgres \
  caddy \
  public \
  tests

# ---------------------------------------------------------------------------
# Config files
# ---------------------------------------------------------------------------

cat > .gitignore <<'EOF'
node_modules
.next
.turbo
dist
.env
.env.local
.env.*.local
*.log
.DS_Store
coverage
playwright-report
test-results
.drizzle
EOF

cat > .dockerignore <<'EOF'
node_modules
.next
.git
.env*
!.env.example
README.md
*.log
coverage
playwright-report
test-results
EOF

cat > .env.example <<'EOF'
# App
NODE_ENV=development
NEXT_PUBLIC_APP_URL=http://localhost:3000

# Postgres
POSTGRES_USER=splitkin
POSTGRES_PASSWORD=splitkin
POSTGRES_DB=splitkin
DATABASE_URL=postgresql://splitkin:splitkin@localhost:5432/splitkin

# Redis
REDIS_URL=redis://localhost:6379

# Auth (Better Auth)
BETTER_AUTH_SECRET=replace-with-32-byte-random
BETTER_AUTH_URL=http://localhost:3000

# FX
FX_PROVIDER=frankfurter
FX_BASE_CURRENCY=USD
EOF

cat > tsconfig.json <<'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "lib": ["dom", "dom.iterable", "esnext"],
    "allowJs": false,
    "skipLibCheck": true,
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "noImplicitOverride": true,
    "noFallthroughCasesInSwitch": true,
    "noEmit": true,
    "esModuleInterop": true,
    "module": "ESNext",
    "moduleResolution": "Bundler",
    "resolveJsonModule": true,
    "isolatedModules": true,
    "jsx": "preserve",
    "incremental": true,
    "plugins": [{ "name": "next" }],
    "baseUrl": ".",
    "paths": { "@/*": ["./src/*"] }
  },
  "include": ["next-env.d.ts", "**/*.ts", "**/*.tsx", ".next/types/**/*.ts"],
  "exclude": ["node_modules", ".next", "dist"]
}
EOF

cat > next.config.ts <<'EOF'
import type { NextConfig } from 'next';

const config: NextConfig = {
  reactStrictMode: true,
  experimental: {
    typedRoutes: true,
    optimizePackageImports: ['lucide-react'],
  },
  output: 'standalone',
  poweredByHeader: false,
  async headers() {
    return [
      {
        source: '/:path*',
        headers: [
          { key: 'X-Content-Type-Options', value: 'nosniff' },
          { key: 'X-Frame-Options', value: 'DENY' },
          { key: 'Referrer-Policy', value: 'strict-origin-when-cross-origin' },
          {
            key: 'Permissions-Policy',
            value: 'camera=(), microphone=(), geolocation=()',
          },
        ],
      },
    ];
  },
};

export default config;
EOF

cat > biome.json <<'EOF'
{
  "$schema": "https://biomejs.dev/schemas/1.9.4/schema.json",
  "files": { "ignore": [".next", "node_modules", "drizzle", "dist"] },
  "formatter": {
    "enabled": true,
    "indentStyle": "space",
    "indentWidth": 2,
    "lineWidth": 100
  },
  "javascript": {
    "formatter": { "quoteStyle": "single", "semicolons": "always", "trailingCommas": "all" }
  },
  "linter": {
    "enabled": true,
    "rules": {
      "recommended": true,
      "suspicious": { "noExplicitAny": "error" },
      "style": { "noNonNullAssertion": "warn" },
      "complexity": { "noExcessiveCognitiveComplexity": "off" }
    }
  }
}
EOF

cat > postcss.config.mjs <<'EOF'
const config = {
  plugins: {
    '@tailwindcss/postcss': {},
  },
};
export default config;
EOF

cat > drizzle.config.ts <<'EOF'
import { defineConfig } from 'drizzle-kit';

export default defineConfig({
  schema: './src/server/db/schema.ts',
  out: './drizzle',
  dialect: 'postgresql',
  dbCredentials: {
    url: process.env.DATABASE_URL ?? 'postgresql://splitkin:splitkin@localhost:5432/splitkin',
  },
  strict: true,
  verbose: true,
});
EOF

cat > vitest.config.ts <<'EOF'
import { defineConfig } from 'vitest/config';
import path from 'node:path';

export default defineConfig({
  test: {
    environment: 'node',
    include: ['src/**/*.test.ts'],
    coverage: {
      provider: 'v8',
      thresholds: { lines: 80, functions: 80, branches: 80, statements: 80 },
      include: ['src/lib/**', 'src/server/**'],
    },
  },
  resolve: {
    alias: { '@': path.resolve(__dirname, 'src') },
  },
});
EOF

# ---------------------------------------------------------------------------
# Docker
# ---------------------------------------------------------------------------

cat > Dockerfile <<'EOF'
# syntax=docker/dockerfile:1.7-labs
FROM node:20-alpine AS base
RUN corepack enable && corepack prepare pnpm@9.12.0 --activate
WORKDIR /app

FROM base AS deps
COPY package.json pnpm-lock.yaml* ./
RUN --mount=type=cache,id=pnpm,target=/root/.local/share/pnpm/store \
    pnpm install --frozen-lockfile || pnpm install

FROM base AS builder
COPY --from=deps /app/node_modules ./node_modules
COPY . .
ENV NEXT_TELEMETRY_DISABLED=1
RUN pnpm build

FROM node:20-alpine AS runner
WORKDIR /app
ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 PORT=3000
RUN addgroup --system --gid 1001 nodejs && adduser --system --uid 1001 nextjs
COPY --from=builder /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static
USER nextjs
EXPOSE 3000
CMD ["node", "server.js"]
EOF

cat > docker-compose.yml <<'EOF'
services:
  postgres:
    image: postgres:16-alpine
    environment:
      POSTGRES_USER: ${POSTGRES_USER:-splitkin}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-splitkin}
      POSTGRES_DB: ${POSTGRES_DB:-splitkin}
    ports: ['5432:5432']
    volumes:
      - pgdata:/var/lib/postgresql/data
      - ./docker/postgres/init.sql:/docker-entrypoint-initdb.d/init.sql:ro
    healthcheck:
      test: ['CMD-SHELL', 'pg_isready -U ${POSTGRES_USER:-splitkin}']
      interval: 5s
      timeout: 3s
      retries: 10

  redis:
    image: redis:7-alpine
    command: ['redis-server', '--appendonly', 'yes']
    ports: ['6379:6379']
    volumes: [redisdata:/data]
    healthcheck:
      test: ['CMD', 'redis-cli', 'ping']
      interval: 5s
      timeout: 3s
      retries: 10

  web:
    profiles: [prod]
    build: .
    environment:
      DATABASE_URL: postgresql://${POSTGRES_USER:-splitkin}:${POSTGRES_PASSWORD:-splitkin}@postgres:5432/${POSTGRES_DB:-splitkin}
      REDIS_URL: redis://redis:6379
      BETTER_AUTH_SECRET: ${BETTER_AUTH_SECRET}
      BETTER_AUTH_URL: ${BETTER_AUTH_URL}
      NEXT_PUBLIC_APP_URL: ${NEXT_PUBLIC_APP_URL}
    depends_on:
      postgres: { condition: service_healthy }
      redis: { condition: service_healthy }
    ports: ['3000:3000']

  worker:
    profiles: [prod]
    build: .
    command: ['node', '--enable-source-maps', '-r', 'tsx/cjs', 'src/server/workers/index.ts']
    environment:
      DATABASE_URL: postgresql://${POSTGRES_USER:-splitkin}:${POSTGRES_PASSWORD:-splitkin}@postgres:5432/${POSTGRES_DB:-splitkin}
      REDIS_URL: redis://redis:6379
    depends_on:
      postgres: { condition: service_healthy }
      redis: { condition: service_healthy }

volumes:
  pgdata:
  redisdata:
EOF

cat > docker/postgres/init.sql <<'EOF'
-- Splitkin postgres bootstrap.
-- Drizzle owns schema migrations; this file only enables required extensions.
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "citext";
EOF

cat > caddy/Caddyfile <<'EOF'
# Production reverse proxy (use on Contabo).
# Replace example.com with your domain. Caddy auto-provisions Let's Encrypt.
{
  email admin@example.com
}

splitkin.example.com {
  encode zstd gzip
  reverse_proxy web:3000
  header {
    Strict-Transport-Security "max-age=31536000; includeSubDomains; preload"
    X-Content-Type-Options nosniff
    X-Frame-Options DENY
    Referrer-Policy strict-origin-when-cross-origin
  }
}
EOF

# ---------------------------------------------------------------------------
# Makefile
# ---------------------------------------------------------------------------

cat > Makefile <<'EOF'
.PHONY: help install up down logs reset migrate generate seed dev build start test test-watch lint typecheck format prod-up prod-down

help:
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}'

install: ## Install JS deps with pnpm
	pnpm install

up: ## Start postgres + redis (dev infra only)
	docker compose up -d postgres redis

down: ## Stop all services
	docker compose down

reset: ## Wipe all containers + volumes
	docker compose down -v

logs: ## Tail infra logs
	docker compose logs -f postgres redis

generate: ## Generate Drizzle migrations from schema
	pnpm db:generate

migrate: ## Apply Drizzle migrations
	pnpm db:migrate

seed: ## Seed dev data
	pnpm db:seed

dev: ## Run Next.js dev server
	pnpm dev

build: ## Production build
	pnpm build

start: ## Start production server (after build)
	pnpm start

test: ## Run unit tests
	pnpm test

test-watch: ## Watch unit tests
	pnpm test:watch

lint: ## Biome check
	pnpm lint

typecheck: ## tsc --noEmit
	pnpm typecheck

format: ## Biome format
	pnpm format

prod-up: ## Start full stack including web + worker
	docker compose --profile prod up -d --build

prod-down: ## Stop full stack
	docker compose --profile prod down
EOF

# ---------------------------------------------------------------------------
# Domain & money primitives
# ---------------------------------------------------------------------------

cat > src/lib/money.ts <<'EOF'
/**
 * Money primitives for Splitkin.
 * Amounts are stored as bigint minor units (e.g. cents/paise).
 * NEVER use floating-point arithmetic on money.
 */

export type CurrencyCode = string; // ISO-4217, validated at boundaries

export type Money = {
  readonly amount: bigint;
  readonly currency: CurrencyCode;
};

const CURRENCY_DECIMALS: Record<string, number> = {
  USD: 2, EUR: 2, GBP: 2, JPY: 0, INR: 2, AUD: 2, CAD: 2, CHF: 2,
  SGD: 2, HKD: 2, KRW: 0, CNY: 2, NZD: 2, SEK: 2, NOK: 2, DKK: 2,
  AED: 2, THB: 2, MYR: 2, IDR: 2, PHP: 2, VND: 0, BRL: 2, MXN: 2,
};

export const decimalsFor = (c: CurrencyCode): number => CURRENCY_DECIMALS[c] ?? 2;

export const money = (amount: bigint | number | string, currency: CurrencyCode): Money => {
  const a = typeof amount === 'bigint' ? amount : BigInt(amount);
  return { amount: a, currency };
};

export const zero = (currency: CurrencyCode): Money => ({ amount: 0n, currency });

export const add = (a: Money, b: Money): Money => {
  if (a.currency !== b.currency) throw new Error(`currency mismatch: ${a.currency} vs ${b.currency}`);
  return { amount: a.amount + b.amount, currency: a.currency };
};

export const sub = (a: Money, b: Money): Money => {
  if (a.currency !== b.currency) throw new Error(`currency mismatch: ${a.currency} vs ${b.currency}`);
  return { amount: a.amount - b.amount, currency: a.currency };
};

export const neg = (a: Money): Money => ({ amount: -a.amount, currency: a.currency });

export const eq = (a: Money, b: Money): boolean =>
  a.currency === b.currency && a.amount === b.amount;

export const sum = (xs: readonly Money[], currency: CurrencyCode): Money =>
  xs.reduce((acc, m) => add(acc, m), zero(currency));

export const format = (m: Money, locale = 'en-US'): string => {
  const decimals = decimalsFor(m.currency);
  const divisor = 10n ** BigInt(decimals);
  const whole = m.amount / divisor;
  const frac = (m.amount < 0n ? -m.amount : m.amount) % divisor;
  const sign = m.amount < 0n ? '-' : '';
  const wholeAbs = whole < 0n ? -whole : whole;
  const fracStr = decimals === 0 ? '' : `.${frac.toString().padStart(decimals, '0')}`;
  const wholeStr = new Intl.NumberFormat(locale).format(wholeAbs);
  return `${sign}${wholeStr}${fracStr} ${m.currency}`;
};
EOF

cat > src/lib/splitter.ts <<'EOF'
/**
 * Expense splitting algorithms.
 *
 * Invariant: sum(shares) === total exactly. Never lose or gain a minor unit.
 * Rounding leftovers are distributed deterministically to the lowest-indexed
 * participants ("largest-remainder" / Hamilton method).
 */

import { type Money, zero, sub } from './money';

export type Participant = { readonly userId: string };

export type SplitInput = {
  readonly total: Money;
  readonly participants: readonly Participant[];
};

export type Allocation = { readonly userId: string; readonly amount: Money };

const ensureNonEmpty = (xs: readonly Participant[]): void => {
  if (xs.length === 0) throw new Error('splitter: at least one participant required');
};

/** Equal split with deterministic remainder distribution. */
export const splitEqual = ({ total, participants }: SplitInput): readonly Allocation[] => {
  ensureNonEmpty(participants);
  const n = BigInt(participants.length);
  const base = total.amount / n;
  const remainder = total.amount - base * n;
  const remainderAbs = remainder < 0n ? -remainder : remainder;
  const sign = remainder < 0n ? -1n : 1n;

  return participants.map((p, i) => {
    const extra = BigInt(i) < remainderAbs ? sign : 0n;
    return { userId: p.userId, amount: { amount: base + extra, currency: total.currency } };
  });
};

export type ExactInput = {
  readonly total: Money;
  readonly amounts: readonly { userId: string; amount: bigint }[];
};

/** Exact-amount split. Validates sum matches total. */
export const splitExact = ({ total, amounts }: ExactInput): readonly Allocation[] => {
  if (amounts.length === 0) throw new Error('splitter: at least one entry required');
  const sumA = amounts.reduce((acc, x) => acc + x.amount, 0n);
  if (sumA !== total.amount) {
    throw new Error(`splitter.exact: sum ${sumA} !== total ${total.amount}`);
  }
  return amounts.map((x) => ({
    userId: x.userId,
    amount: { amount: x.amount, currency: total.currency },
  }));
};

export type ShareInput = {
  readonly total: Money;
  readonly shares: readonly { userId: string; weight: number }[];
};

/** Weighted shares (e.g. 1/2/1). Largest-remainder for rounding. */
export const splitShares = ({ total, shares }: ShareInput): readonly Allocation[] => {
  if (shares.length === 0) throw new Error('splitter: at least one share required');
  const totalWeight = shares.reduce((a, s) => a + s.weight, 0);
  if (totalWeight <= 0) throw new Error('splitter: total weight must be > 0');

  const provisional = shares.map((s) => {
    const exact = (Number(total.amount) * s.weight) / totalWeight;
    const floor = BigInt(Math.floor(exact));
    return { userId: s.userId, floor, frac: exact - Math.floor(exact) };
  });

  const allocated = provisional.reduce((a, x) => a + x.floor, 0n);
  let remainder = total.amount - allocated;

  const order = [...provisional.keys()].sort(
    (a, b) => provisional[b]!.frac - provisional[a]!.frac,
  );
  const bumps = new Set<number>();
  let i = 0;
  while (remainder > 0n && i < order.length) {
    bumps.add(order[i]!);
    remainder -= 1n;
    i += 1;
  }

  return provisional.map((p, idx) => ({
    userId: p.userId,
    amount: {
      amount: p.floor + (bumps.has(idx) ? 1n : 0n),
      currency: total.currency,
    },
  }));
};

/** Verify allocations sum exactly to expected total (defense in depth). */
export const verifyAllocations = (
  allocs: readonly Allocation[],
  expected: Money,
): void => {
  const got = allocs.reduce(
    (acc, a) => ({ amount: acc.amount + a.amount.amount, currency: expected.currency }),
    zero(expected.currency),
  );
  if (got.amount !== expected.amount) {
    throw new Error(`allocations sum ${got.amount} !== expected ${expected.amount}`);
  }
};

void sub;
EOF

cat > src/lib/splitter.test.ts <<'EOF'
import { describe, expect, test } from 'vitest';
import * as fc from 'fast-check';
import { money } from './money';
import { splitEqual, splitExact, splitShares, verifyAllocations } from './splitter';

const users = ['a', 'b', 'c', 'd'].map((u) => ({ userId: u }));

describe('splitEqual', () => {
  test('exact division', () => {
    const out = splitEqual({ total: money(1000n, 'USD'), participants: users });
    expect(out.map((o) => o.amount.amount)).toEqual([250n, 250n, 250n, 250n]);
  });

  test('distributes remainder deterministically', () => {
    const out = splitEqual({ total: money(1001n, 'USD'), participants: users });
    expect(out.map((o) => o.amount.amount)).toEqual([251n, 250n, 250n, 250n]);
  });

  test('property: sum equals total', () => {
    fc.assert(
      fc.property(
        fc.bigInt({ min: 1n, max: 10n ** 12n }),
        fc.integer({ min: 1, max: 25 }),
        (total, n) => {
          const ps = Array.from({ length: n }, (_, i) => ({ userId: `u${i}` }));
          const out = splitEqual({ total: money(total, 'USD'), participants: ps });
          const sumA = out.reduce((a, o) => a + o.amount.amount, 0n);
          return sumA === total;
        },
      ),
    );
  });
});

describe('splitExact', () => {
  test('passes when sum matches', () => {
    const out = splitExact({
      total: money(1000n, 'USD'),
      amounts: [
        { userId: 'a', amount: 400n },
        { userId: 'b', amount: 600n },
      ],
    });
    expect(out).toHaveLength(2);
  });

  test('throws when sum mismatches', () => {
    expect(() =>
      splitExact({
        total: money(1000n, 'USD'),
        amounts: [
          { userId: 'a', amount: 400n },
          { userId: 'b', amount: 500n },
        ],
      }),
    ).toThrow();
  });
});

describe('splitShares', () => {
  test('basic weighted', () => {
    const out = splitShares({
      total: money(1000n, 'USD'),
      shares: [
        { userId: 'a', weight: 1 },
        { userId: 'b', weight: 1 },
        { userId: 'c', weight: 2 },
      ],
    });
    const sumA = out.reduce((a, o) => a + o.amount.amount, 0n);
    expect(sumA).toBe(1000n);
  });

  test('property: sum equals total for arbitrary weights', () => {
    fc.assert(
      fc.property(
        fc.bigInt({ min: 1n, max: 10n ** 10n }),
        fc.array(fc.integer({ min: 1, max: 100 }), { minLength: 1, maxLength: 12 }),
        (total, weights) => {
          const shares = weights.map((w, i) => ({ userId: `u${i}`, weight: w }));
          const out = splitShares({ total: money(total, 'USD'), shares });
          const sumA = out.reduce((a, o) => a + o.amount.amount, 0n);
          return sumA === total;
        },
      ),
    );
  });
});

describe('verifyAllocations', () => {
  test('throws on mismatch', () => {
    expect(() =>
      verifyAllocations(
        [{ userId: 'a', amount: money(100n, 'USD') }],
        money(200n, 'USD'),
      ),
    ).toThrow();
  });
});
EOF

cat > src/lib/utils.ts <<'EOF'
export const cn = (...parts: Array<string | false | null | undefined>): string =>
  parts.filter(Boolean).join(' ');

export const formatRelative = (date: Date, now = new Date()): string => {
  const diff = Math.round((date.getTime() - now.getTime()) / 1000);
  const abs = Math.abs(diff);
  const rtf = new Intl.RelativeTimeFormat('en', { numeric: 'auto' });
  if (abs < 60) return rtf.format(Math.round(diff), 'second');
  if (abs < 3600) return rtf.format(Math.round(diff / 60), 'minute');
  if (abs < 86400) return rtf.format(Math.round(diff / 3600), 'hour');
  if (abs < 604800) return rtf.format(Math.round(diff / 86400), 'day');
  return date.toLocaleDateString();
};
EOF

# ---------------------------------------------------------------------------
# Database schema (Drizzle)
# ---------------------------------------------------------------------------

cat > src/server/db/schema.ts <<'EOF'
import {
  pgTable,
  text,
  timestamp,
  uuid,
  bigint,
  integer,
  varchar,
  jsonb,
  pgEnum,
  index,
  uniqueIndex,
} from 'drizzle-orm/pg-core';
import { relations } from 'drizzle-orm';

export const groupTypeEnum = pgEnum('group_type', [
  'trip', 'household', 'couple', 'project', 'adhoc',
]);

export const splitMethodEnum = pgEnum('split_method', [
  'equal', 'exact', 'shares', 'percentage', 'itemized',
]);

export const expenseStatusEnum = pgEnum('expense_status', ['active', 'deleted']);

export const users = pgTable('users', {
  id: uuid('id').primaryKey().defaultRandom(),
  email: varchar('email', { length: 320 }).notNull().unique(),
  name: varchar('name', { length: 160 }).notNull(),
  avatarUrl: text('avatar_url'),
  defaultCurrency: varchar('default_currency', { length: 3 }).notNull().default('USD'),
  locale: varchar('locale', { length: 16 }).notNull().default('en-US'),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
});

export const groups = pgTable('groups', {
  id: uuid('id').primaryKey().defaultRandom(),
  name: varchar('name', { length: 200 }).notNull(),
  type: groupTypeEnum('type').notNull().default('adhoc'),
  baseCurrency: varchar('base_currency', { length: 3 }).notNull(),
  lockedFxRates: jsonb('locked_fx_rates'),
  archivedAt: timestamp('archived_at', { withTimezone: true }),
  createdBy: uuid('created_by').notNull().references(() => users.id),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
});

export const memberships = pgTable(
  'memberships',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    groupId: uuid('group_id').notNull().references(() => groups.id, { onDelete: 'cascade' }),
    userId: uuid('user_id').notNull().references(() => users.id, { onDelete: 'cascade' }),
    role: varchar('role', { length: 16 }).notNull().default('member'),
    joinedAt: timestamp('joined_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => ({
    uniqGroupUser: uniqueIndex('memberships_group_user_uniq').on(t.groupId, t.userId),
    byUser: index('memberships_user_idx').on(t.userId),
  }),
);

export const expenses = pgTable(
  'expenses',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    groupId: uuid('group_id').notNull().references(() => groups.id, { onDelete: 'cascade' }),
    description: varchar('description', { length: 500 }).notNull(),
    notes: text('notes'),
    category: varchar('category', { length: 64 }),
    amount: bigint('amount', { mode: 'bigint' }).notNull(),
    currency: varchar('currency', { length: 3 }).notNull(),
    fxRateToBase: varchar('fx_rate_to_base', { length: 32 }),
    fxSource: varchar('fx_source', { length: 64 }),
    splitMethod: splitMethodEnum('split_method').notNull().default('equal'),
    occurredAt: timestamp('occurred_at', { withTimezone: true }).notNull().defaultNow(),
    createdBy: uuid('created_by').notNull().references(() => users.id),
    status: expenseStatusEnum('status').notNull().default('active'),
    version: integer('version').notNull().default(1),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => ({
    byGroupOccurred: index('expenses_group_occurred_idx').on(t.groupId, t.occurredAt),
  }),
);

export const expensePayers = pgTable(
  'expense_payers',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    expenseId: uuid('expense_id').notNull().references(() => expenses.id, { onDelete: 'cascade' }),
    userId: uuid('user_id').notNull().references(() => users.id),
    amount: bigint('amount', { mode: 'bigint' }).notNull(),
  },
  (t) => ({ byExpense: index('expense_payers_expense_idx').on(t.expenseId) }),
);

export const expenseShares = pgTable(
  'expense_shares',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    expenseId: uuid('expense_id').notNull().references(() => expenses.id, { onDelete: 'cascade' }),
    userId: uuid('user_id').notNull().references(() => users.id),
    amount: bigint('amount', { mode: 'bigint' }).notNull(),
    weight: integer('weight'),
    note: text('note'),
  },
  (t) => ({ byExpense: index('expense_shares_expense_idx').on(t.expenseId) }),
);

export const settlements = pgTable(
  'settlements',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    groupId: uuid('group_id').notNull().references(() => groups.id, { onDelete: 'cascade' }),
    fromUserId: uuid('from_user_id').notNull().references(() => users.id),
    toUserId: uuid('to_user_id').notNull().references(() => users.id),
    amount: bigint('amount', { mode: 'bigint' }).notNull(),
    currency: varchar('currency', { length: 3 }).notNull(),
    note: text('note'),
    occurredAt: timestamp('occurred_at', { withTimezone: true }).notNull().defaultNow(),
    confirmedAt: timestamp('confirmed_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => ({ byGroup: index('settlements_group_idx').on(t.groupId) }),
);

export const fxRates = pgTable(
  'fx_rates',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    base: varchar('base', { length: 3 }).notNull(),
    quote: varchar('quote', { length: 3 }).notNull(),
    rate: varchar('rate', { length: 32 }).notNull(),
    asOf: timestamp('as_of', { withTimezone: true }).notNull(),
    source: varchar('source', { length: 64 }).notNull(),
  },
  (t) => ({
    uniq: uniqueIndex('fx_rates_uniq').on(t.base, t.quote, t.asOf, t.source),
  }),
);

export const activityEvents = pgTable(
  'activity_events',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    groupId: uuid('group_id').notNull().references(() => groups.id, { onDelete: 'cascade' }),
    actorId: uuid('actor_id').notNull().references(() => users.id),
    kind: varchar('kind', { length: 64 }).notNull(),
    payload: jsonb('payload').notNull(),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => ({ byGroup: index('activity_group_idx').on(t.groupId, t.createdAt) }),
);

export const sessions = pgTable('sessions', {
  id: uuid('id').primaryKey().defaultRandom(),
  userId: uuid('user_id').notNull().references(() => users.id, { onDelete: 'cascade' }),
  token: text('token').notNull().unique(),
  expiresAt: timestamp('expires_at', { withTimezone: true }).notNull(),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
});

export const usersRelations = relations(users, ({ many }) => ({
  memberships: many(memberships),
}));

export const groupsRelations = relations(groups, ({ many, one }) => ({
  members: many(memberships),
  expenses: many(expenses),
  settlements: many(settlements),
  creator: one(users, { fields: [groups.createdBy], references: [users.id] }),
}));

export const expensesRelations = relations(expenses, ({ many, one }) => ({
  group: one(groups, { fields: [expenses.groupId], references: [groups.id] }),
  payers: many(expensePayers),
  shares: many(expenseShares),
}));
EOF

cat > src/server/db/index.ts <<'EOF'
import { drizzle } from 'drizzle-orm/postgres-js';
import postgres from 'postgres';
import * as schema from './schema';

const url = process.env.DATABASE_URL;
if (!url) throw new Error('DATABASE_URL is not set');

const queryClient = postgres(url, { max: 10, prepare: false });
export const db = drizzle(queryClient, { schema, casing: 'snake_case' });
export { schema };
EOF

cat > src/server/db/seed.ts <<'EOF'
import { db } from './index';
import { users, groups, memberships } from './schema';

const main = async () => {
  console.log('Seeding…');
  const [alice] = await db
    .insert(users)
    .values({ email: 'alice@splitkin.dev', name: 'Alice', defaultCurrency: 'USD' })
    .returning();
  const [bob] = await db
    .insert(users)
    .values({ email: 'bob@splitkin.dev', name: 'Bob', defaultCurrency: 'USD' })
    .returning();

  if (!alice || !bob) throw new Error('seed failed');

  const [trip] = await db
    .insert(groups)
    .values({
      name: 'Goa 2026',
      type: 'trip',
      baseCurrency: 'INR',
      createdBy: alice.id,
    })
    .returning();
  if (!trip) throw new Error('seed group failed');

  await db.insert(memberships).values([
    { groupId: trip.id, userId: alice.id, role: 'owner' },
    { groupId: trip.id, userId: bob.id, role: 'member' },
  ]);

  console.log('OK. group=', trip.id);
  process.exit(0);
};

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
EOF

# ---------------------------------------------------------------------------
# tRPC
# ---------------------------------------------------------------------------

cat > src/server/trpc/init.ts <<'EOF'
import { initTRPC, TRPCError } from '@trpc/server';
import superjson from 'superjson';
import { ZodError } from 'zod';
import type { Context } from './context';

const t = initTRPC.context<Context>().create({
  transformer: superjson,
  errorFormatter: ({ shape, error }) => ({
    ...shape,
    data: {
      ...shape.data,
      zod: error.cause instanceof ZodError ? error.cause.flatten() : null,
    },
  }),
});

export const router = t.router;
export const publicProcedure = t.procedure;

export const protectedProcedure = t.procedure.use(({ ctx, next }) => {
  if (!ctx.userId) throw new TRPCError({ code: 'UNAUTHORIZED' });
  return next({ ctx: { ...ctx, userId: ctx.userId } });
});
EOF

cat > src/server/trpc/context.ts <<'EOF'
import type { NextRequest } from 'next/server';

export type Context = {
  userId: string | null;
  req: NextRequest | null;
};

export const createContext = async (
  opts: { req: NextRequest } | undefined,
): Promise<Context> => {
  // TODO: integrate Better Auth session lookup once wired.
  return { userId: null, req: opts?.req ?? null };
};
EOF

cat > src/server/trpc/routers/_app.ts <<'EOF'
import { router } from '../init';
import { groupsRouter } from './groups';
import { expensesRouter } from './expenses';

export const appRouter = router({
  groups: groupsRouter,
  expenses: expensesRouter,
});

export type AppRouter = typeof appRouter;
EOF

cat > src/server/trpc/routers/groups.ts <<'EOF'
import { z } from 'zod';
import { router, publicProcedure } from '../init';

const ISO_4217 = /^[A-Z]{3}$/;

export const groupsRouter = router({
  list: publicProcedure.query(async () => {
    return [
      { id: 'demo-1', name: 'Goa 2026', baseCurrency: 'INR', type: 'trip' as const, balance: -240000n },
      { id: 'demo-2', name: 'Apartment 4B', baseCurrency: 'USD', type: 'household' as const, balance: 12500n },
    ];
  }),

  create: publicProcedure
    .input(
      z.object({
        name: z.string().min(1).max(200),
        type: z.enum(['trip', 'household', 'couple', 'project', 'adhoc']),
        baseCurrency: z.string().regex(ISO_4217),
      }),
    )
    .mutation(async ({ input }) => {
      return { id: 'stub', ...input };
    }),
});
EOF

cat > src/server/trpc/routers/expenses.ts <<'EOF'
import { z } from 'zod';
import { router, publicProcedure } from '../init';

export const expensesRouter = router({
  listByGroup: publicProcedure
    .input(z.object({ groupId: z.string() }))
    .query(async () => {
      return [];
    }),
});
EOF

cat > 'src/app/api/trpc/[trpc]/route.ts' <<'EOF'
import { fetchRequestHandler } from '@trpc/server/adapters/fetch';
import { appRouter } from '@/server/trpc/routers/_app';
import { createContext } from '@/server/trpc/context';

const handler = (req: Request) =>
  fetchRequestHandler({
    endpoint: '/api/trpc',
    req,
    router: appRouter,
    createContext: () => createContext({ req: req as never }),
  });

export { handler as GET, handler as POST };
EOF

cat > src/lib/trpc/client.ts <<'EOF'
'use client';
import { createTRPCReact } from '@trpc/react-query';
import type { AppRouter } from '@/server/trpc/routers/_app';

export const trpc = createTRPCReact<AppRouter>();
EOF

cat > src/lib/trpc/provider.tsx <<'EOF'
'use client';

import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { httpBatchLink } from '@trpc/client';
import { useState, type ReactNode } from 'react';
import superjson from 'superjson';
import { trpc } from './client';

const makeClient = () =>
  new QueryClient({
    defaultOptions: {
      queries: { staleTime: 30_000, refetchOnWindowFocus: false },
    },
  });

export const TRPCProvider = ({ children }: { children: ReactNode }) => {
  const [queryClient] = useState(makeClient);
  const [trpcClient] = useState(() =>
    trpc.createClient({
      links: [httpBatchLink({ url: '/api/trpc', transformer: superjson })],
    }),
  );
  return (
    <trpc.Provider client={trpcClient} queryClient={queryClient}>
      <QueryClientProvider client={queryClient}>{children}</QueryClientProvider>
    </trpc.Provider>
  );
};
EOF

# ---------------------------------------------------------------------------
# Workers stub
# ---------------------------------------------------------------------------

cat > src/server/workers/index.ts <<'EOF'
import { Worker, Queue } from 'bullmq';
import IORedis from 'ioredis';

const connection = new IORedis(process.env.REDIS_URL ?? 'redis://localhost:6379', {
  maxRetriesPerRequest: null,
});

export const recurringQueue = new Queue('recurring', { connection });

const worker = new Worker(
  'recurring',
  async (job) => {
    console.log('[recurring]', job.id, job.data);
    // TODO: post recurring expense.
  },
  { connection },
);

worker.on('ready', () => console.log('worker ready'));
worker.on('failed', (job, err) => console.error('job failed', job?.id, err));
EOF

# ---------------------------------------------------------------------------
# Styles (editorial-finance)
# ---------------------------------------------------------------------------

cat > src/styles/tokens.css <<'EOF'
@theme {
  --font-display: 'Fraunces', 'Iowan Old Style', 'Apple Garamond', Georgia, serif;
  --font-body: 'Inter', system-ui, -apple-system, sans-serif;
  --font-mono: 'JetBrains Mono', ui-monospace, SFMono-Regular, Menlo, monospace;

  --text-xs: 0.75rem;
  --text-sm: 0.875rem;
  --text-base: 1rem;
  --text-lg: 1.125rem;
  --text-xl: 1.5rem;
  --text-2xl: 2rem;
  --text-display: clamp(2.5rem, 1rem + 5vw, 5rem);

  --color-paper: oklch(98% 0.005 80);
  --color-ink: oklch(20% 0.01 250);
  --color-ink-soft: oklch(40% 0.01 250);
  --color-rule: oklch(88% 0.005 80);
  --color-accent: oklch(65% 0.18 40);
  --color-accent-soft: oklch(92% 0.04 40);
  --color-positive: oklch(45% 0.12 150);
  --color-negative: oklch(40% 0.10 25);

  --color-surface: oklch(99% 0.003 80);
  --color-surface-2: oklch(96% 0.005 80);

  --space-section: clamp(3rem, 2rem + 4vw, 6rem);

  --duration-fast: 150ms;
  --duration-normal: 220ms;
  --duration-slow: 380ms;
  --ease-out-expo: cubic-bezier(0.16, 1, 0.3, 1);
}
EOF

cat > src/app/globals.css <<'EOF'
@import 'tailwindcss';
@import '../styles/tokens.css';

@layer base {
  :root {
    color-scheme: light;
    background: var(--color-paper);
    color: var(--color-ink);
    font-family: var(--font-body);
    font-feature-settings: 'ss01', 'cv11';
    -webkit-font-smoothing: antialiased;
  }

  html, body { height: 100%; }
  body { background: var(--color-paper); color: var(--color-ink); }

  .num, [data-num] {
    font-variant-numeric: tabular-nums;
    font-feature-settings: 'tnum';
  }

  .display {
    font-family: var(--font-display);
    font-weight: 400;
    letter-spacing: -0.02em;
    line-height: 1.05;
  }

  .mono {
    font-family: var(--font-mono);
    font-variant-numeric: tabular-nums;
  }

  .rule { border-color: var(--color-rule); }

  *:focus-visible {
    outline: 2px solid var(--color-accent);
    outline-offset: 2px;
    border-radius: 4px;
  }

  ::selection {
    background: var(--color-accent-soft);
    color: var(--color-ink);
  }

  @media (prefers-reduced-motion: reduce) {
    *, *::before, *::after {
      animation-duration: 0.01ms !important;
      transition-duration: 0.01ms !important;
    }
  }
}

@keyframes splitkin-fade-in {
  from { opacity: 0; transform: translateY(4px); }
  to   { opacity: 1; transform: translateY(0); }
}

.fade-in { animation: splitkin-fade-in var(--duration-normal) var(--ease-out-expo) both; }
EOF

# ---------------------------------------------------------------------------
# App shell (Next.js routes)
# ---------------------------------------------------------------------------

cat > src/app/layout.tsx <<'EOF'
import type { Metadata } from 'next';
import { Fraunces, Inter, JetBrains_Mono } from 'next/font/google';
import './globals.css';
import { TRPCProvider } from '@/lib/trpc/provider';

const fraunces = Fraunces({
  subsets: ['latin'],
  display: 'swap',
  variable: '--font-display-loaded',
});

const inter = Inter({
  subsets: ['latin'],
  display: 'swap',
  variable: '--font-body-loaded',
});

const jetbrains = JetBrains_Mono({
  subsets: ['latin'],
  display: 'swap',
  variable: '--font-mono-loaded',
});

export const metadata: Metadata = {
  title: 'Splitkin — shared expenses for your kin',
  description:
    'Track, split, and settle expenses across trips, households, and groups. Multi-currency, audit-grade, designed for clarity.',
  metadataBase: new URL(process.env.NEXT_PUBLIC_APP_URL ?? 'http://localhost:3000'),
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${fraunces.variable} ${inter.variable} ${jetbrains.variable}`}>
      <body>
        <TRPCProvider>{children}</TRPCProvider>
      </body>
    </html>
  );
}
EOF

cat > src/app/page.tsx <<'EOF'
import Link from 'next/link';

export default function HomePage() {
  return (
    <main className="min-h-screen">
      <header className="border-b rule">
        <div className="mx-auto max-w-6xl px-6 py-5 flex items-baseline justify-between">
          <Link href="/" className="display text-2xl">Splitkin</Link>
          <nav className="flex gap-6 text-sm">
            <Link href="/groups" className="hover:opacity-70">Groups</Link>
            <Link href="/login" className="hover:opacity-70">Sign in</Link>
          </nav>
        </div>
      </header>

      <section className="mx-auto max-w-6xl px-6 py-24 fade-in">
        <p className="mono text-xs uppercase tracking-[0.18em] opacity-60 mb-6">
          v0.1 · Editorial preview
        </p>
        <h1 className="display text-display max-w-3xl">
          Shared expenses,<br />
          <em className="not-italic" style={{ color: 'var(--color-accent)' }}>tallied</em> with care.
        </h1>
        <p className="mt-8 max-w-xl text-lg opacity-80">
          A modern ledger for trips, households, and groups. Multi-currency.
          Itemized splits. Minimum-transaction settle-up. Every change recorded.
        </p>
        <div className="mt-10 flex gap-4">
          <Link
            href="/groups"
            className="inline-block px-6 py-3 text-sm tracking-wide"
            style={{ background: 'var(--color-ink)', color: 'var(--color-paper)' }}
          >
            Open the ledger →
          </Link>
          <Link href="/login" className="inline-block px-6 py-3 text-sm tracking-wide border rule">
            Sign in
          </Link>
        </div>
      </section>

      <section className="border-t rule">
        <div className="mx-auto max-w-6xl px-6 py-16 grid grid-cols-1 md:grid-cols-3 gap-10">
          <Feature title="Itemized splits" body="Tap-to-assign line items from a receipt. You had the wine, I had the salad." />
          <Feature title="Multi-currency" body="Every expense stores its original amount and FX provenance. Lock a trip rate." />
          <Feature title="Audit-grade" body="Every edit creates a new version. Balances are derived. Nothing silently changes." />
        </div>
      </section>

      <footer className="border-t rule">
        <div className="mx-auto max-w-6xl px-6 py-8 text-xs opacity-60 flex justify-between">
          <span className="mono">Splitkin · v0.1.0</span>
          <span>Built for kin, not for banks.</span>
        </div>
      </footer>
    </main>
  );
}

function Feature({ title, body }: { title: string; body: string }) {
  return (
    <article>
      <h3 className="display text-xl mb-3">{title}</h3>
      <p className="opacity-80 leading-relaxed">{body}</p>
    </article>
  );
}
EOF

cat > 'src/app/(app)/layout.tsx' <<'EOF'
import Link from 'next/link';

export default function AppLayout({ children }: { children: React.ReactNode }) {
  return (
    <>
      <header className="border-b rule">
        <div className="mx-auto max-w-6xl px-6 py-4 flex items-baseline justify-between">
          <Link href="/" className="display text-xl">Splitkin</Link>
          <nav className="flex gap-6 text-sm">
            <Link href="/groups" className="hover:opacity-70">Groups</Link>
            <Link href="/login" className="hover:opacity-70">Sign in</Link>
          </nav>
        </div>
      </header>
      {children}
    </>
  );
}
EOF

cat > 'src/app/(app)/groups/page.tsx' <<'EOF'
import Link from 'next/link';
import { format, money } from '@/lib/money';

type GroupSummary = {
  id: string;
  name: string;
  type: 'trip' | 'household' | 'couple' | 'project' | 'adhoc';
  baseCurrency: string;
  balance: bigint;
};

const STUB: GroupSummary[] = [
  { id: 'demo-1', name: 'Goa 2026', type: 'trip', baseCurrency: 'INR', balance: -240000n },
  { id: 'demo-2', name: 'Apartment 4B', type: 'household', baseCurrency: 'USD', balance: 12500n },
  { id: 'demo-3', name: 'Lisbon offsite', type: 'project', baseCurrency: 'EUR', balance: 0n },
];

export default function GroupsPage() {
  return (
    <main className="mx-auto max-w-4xl px-6 py-12 fade-in">
      <div className="flex items-baseline justify-between mb-10">
        <div>
          <p className="mono text-xs uppercase tracking-[0.18em] opacity-60 mb-2">Your ledger</p>
          <h1 className="display text-2xl">Groups</h1>
        </div>
        <button className="px-4 py-2 text-sm border rule hover:bg-[var(--color-surface-2)]">
          + New group
        </button>
      </div>

      <ul className="border-y rule divide-y divide-[var(--color-rule)]">
        {STUB.map((g) => (
          <li key={g.id}>
            <Link
              href={`/groups/${g.id}`}
              className="grid grid-cols-[1fr_auto_auto] items-baseline gap-6 px-2 py-5 hover:bg-[var(--color-surface-2)] transition-colors"
            >
              <div>
                <div className="display text-xl">{g.name}</div>
                <div className="mono text-xs uppercase tracking-wider opacity-60 mt-1">
                  {g.type} · {g.baseCurrency}
                </div>
              </div>
              <BalanceLabel balance={g.balance} currency={g.baseCurrency} />
              <span className="opacity-40 text-sm">→</span>
            </Link>
          </li>
        ))}
      </ul>

      <p className="mt-10 text-xs opacity-50 mono">
        {STUB.length} group{STUB.length === 1 ? '' : 's'} · stubbed data, db wiring next
      </p>
    </main>
  );
}

function BalanceLabel({ balance, currency }: { balance: bigint; currency: string }) {
  if (balance === 0n) {
    return <span className="num text-sm opacity-50">settled</span>;
  }
  const owed = balance > 0n;
  const m = money(balance < 0n ? -balance : balance, currency);
  return (
    <span
      className="num text-sm"
      style={{ color: owed ? 'var(--color-positive)' : 'var(--color-negative)' }}
    >
      {owed ? 'owed to you ' : 'you owe '}
      <span className="mono">{format(m)}</span>
    </span>
  );
}
EOF

cat > 'src/app/(auth)/login/page.tsx' <<'EOF'
export default function LoginPage() {
  return (
    <main className="min-h-screen flex items-center justify-center px-6">
      <form className="w-full max-w-sm fade-in">
        <p className="mono text-xs uppercase tracking-[0.18em] opacity-60 mb-3">Welcome back</p>
        <h1 className="display text-3xl mb-8">Sign in to Splitkin</h1>

        <label className="block mb-5">
          <span className="block text-sm mb-2 opacity-80">Email</span>
          <input
            type="email"
            placeholder="you@example.com"
            className="w-full px-3 py-3 border rule bg-transparent focus:bg-[var(--color-surface)]"
          />
        </label>

        <button
          type="button"
          className="w-full py-3 text-sm tracking-wide"
          style={{ background: 'var(--color-ink)', color: 'var(--color-paper)' }}
        >
          Continue with passkey
        </button>

        <p className="mt-4 text-xs opacity-60 mono">
          Auth wiring lands in the next pass · Better Auth + WebAuthn
        </p>
      </form>
    </main>
  );
}
EOF

# ---------------------------------------------------------------------------
# README + workspace placeholder
# ---------------------------------------------------------------------------

cat > pnpm-workspace.yaml <<'EOF'
packages: []
EOF

cat > README.md <<'EOF'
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
EOF

cat <<'BANNER'

✓ Splitkin scaffold complete.

Next:
  1. cp .env.example .env.local
  2. pnpm install                  (or: corepack enable && pnpm install)
  3. make up                       (postgres + redis)
  4. make generate && make migrate
  5. make seed
  6. make dev                      (http://localhost:3000)

Run unit tests:
  pnpm test
BANNER
