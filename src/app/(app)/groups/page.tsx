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
