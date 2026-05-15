import { z } from 'zod';
import { router, publicProcedure } from '../init';

export const expensesRouter = router({
  listByGroup: publicProcedure
    .input(z.object({ groupId: z.string() }))
    .query(async () => {
      return [];
    }),
});
