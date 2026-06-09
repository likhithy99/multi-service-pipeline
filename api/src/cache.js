const { createClient } = require('redis');

let client;

async function getRedisClient() {
  if (!client) {
    client = createClient({ url: process.env.REDIS_URL || 'redis://redis:6379' });
    client.on('error', (err) => console.error('Redis error:', err));
    await client.connect();
  }
  return client;
}

async function getCache(key) {
  try {
    const redis = await getRedisClient();
    const val = await redis.get(key);
    return val ? JSON.parse(val) : null;
  } catch {
    return null;
  }
}

async function setCache(key, value, ttl = 60) {
  try {
    const redis = await getRedisClient();
    await redis.setEx(key, ttl, JSON.stringify(value));
  } catch {
    // cache failure is non-fatal
  }
}

async function delCache(key) {
  try {
    const redis = await getRedisClient();
    await redis.del(key);
  } catch {
    // cache failure is non-fatal
  }
}

module.exports = { getCache, setCache, delCache };
