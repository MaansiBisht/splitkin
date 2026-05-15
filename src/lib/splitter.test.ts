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
