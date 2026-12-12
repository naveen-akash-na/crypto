import test from 'node:test';
import assert from 'node:assert/strict';
import { app, cache, upstream } from '../server.js';

test('health endpoint responds with the backend status', async () => {
  const server = app.listen(0);
  try {
    const address = server.address();
    const response = await fetch(`http://127.0.0.1:${address.port}/api/health`);
    const body = await response.json();
    assert.equal(response.status, 200);
    assert.equal(body.data.status, 'ok');
    assert.equal(body.error, null);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});

test('coin query validates ids before contacting CoinGecko', async () => {
  const server = app.listen(0);
  try {
    const address = server.address();
    const response = await fetch(`http://127.0.0.1:${address.port}/api/coins?ids=bad%20id`);
    assert.equal(response.status, 400);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});

test('market, detail, chart, global, search, and trending routes map provider responses', async () => {
  const previousAdapter = upstream.defaults.adapter;
  const requestedPaths = [];
  upstream.defaults.adapter = async (config) => {
    requestedPaths.push(config.url);
    const data = config.url.endsWith('/ohlc')
      ? [[1000, 2, 4, 1, 3]]
      : config.url.endsWith('/market_chart')
      ? { prices: [[1000, 2]], market_caps: [], total_volumes: [] }
      : config.url.endsWith('/coins/markets')
        ? [{ id: 'bitcoin', current_price: 10 }]
        : config.url.endsWith('/search')
          ? { coins: [{ id: 'bitcoin' }] }
          : config.url.endsWith('/search/trending')
            ? { coins: [] }
            : config.url.endsWith('/global')
              ? { data: { active_cryptocurrencies: 1 } }
              : { id: 'bitcoin', market_data: {} };
    return { data, status: 200, statusText: 'OK', headers: {}, config, request: {} };
  };
  cache.flushAll();
  const server = app.listen(0);
  try {
    const address = server.address();
    const paths = [
      '/api/coins?page=1&limit=50&currency=usd',
      '/api/coins?ids=bitcoin,ethereum',
      '/api/coins/bitcoin',
      '/api/coins/bitcoin/chart?days=7',
      '/api/coins/bitcoin/ohlc?days=7',
      '/api/market/global',
      '/api/search?q=bitcoin',
      '/api/trending',
    ];
    for (const path of paths) {
      const response = await fetch(`http://127.0.0.1:${address.port}${path}`);
      const body = await response.json();
      assert.equal(response.status, 200, path);
      assert.equal(body.error, null, path);
      assert.notEqual(body.data, null, path);
    }
    assert.equal(requestedPaths.length, paths.length);
  } finally {
    upstream.defaults.adapter = previousAdapter;
    cache.flushAll();
    await new Promise((resolve) => server.close(resolve));
  }
});
