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
