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
