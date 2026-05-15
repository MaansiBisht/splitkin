import { router } from '../init';
import { groupsRouter } from './groups';
import { expensesRouter } from './expenses';

export const appRouter = router({
  groups: groupsRouter,
  expenses: expensesRouter,
});

export type AppRouter = typeof appRouter;
