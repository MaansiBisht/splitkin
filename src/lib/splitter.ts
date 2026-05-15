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
