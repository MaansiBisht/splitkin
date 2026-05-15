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
