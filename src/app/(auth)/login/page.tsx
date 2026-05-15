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
