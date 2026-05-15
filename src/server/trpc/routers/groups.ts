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
