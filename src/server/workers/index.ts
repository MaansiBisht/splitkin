import { Worker, Queue } from 'bullmq';
import IORedis from 'ioredis';

const connection = new IORedis(process.env.REDIS_URL ?? 'redis://localhost:6379', {
  maxRetriesPerRequest: null,
});

export const recurringQueue = new Queue('recurring', { connection });

const worker = new Worker(
  'recurring',
  async (job) => {
    console.log('[recurring]', job.id, job.data);
    // TODO: post recurring expense.
  },
  { connection },
);

worker.on('ready', () => console.log('worker ready'));
worker.on('failed', (job, err) => console.error('job failed', job?.id, err));
