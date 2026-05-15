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
