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
