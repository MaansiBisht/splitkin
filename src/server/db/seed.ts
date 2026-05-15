import { db } from './index';
import { users, groups, memberships } from './schema';

const main = async () => {
  console.log('Seeding…');
  const [alice] = await db
    .insert(users)
    .values({ email: 'alice@splitkin.dev', name: 'Alice', defaultCurrency: 'USD' })
    .returning();
  const [bob] = await db
    .insert(users)
    .values({ email: 'bob@splitkin.dev', name: 'Bob', defaultCurrency: 'USD' })
    .returning();

  if (!alice || !bob) throw new Error('seed failed');

  const [trip] = await db
    .insert(groups)
    .values({
      name: 'Goa 2026',
      type: 'trip',
      baseCurrency: 'INR',
      createdBy: alice.id,
    })
    .returning();
  if (!trip) throw new Error('seed group failed');

  await db.insert(memberships).values([
    { groupId: trip.id, userId: alice.id, role: 'owner' },
    { groupId: trip.id, userId: bob.id, role: 'member' },
  ]);

  console.log('OK. group=', trip.id);
  process.exit(0);
};

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
