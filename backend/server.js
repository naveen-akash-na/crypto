import 'dotenv/config';
import express from 'express';
import axios from 'axios';
import NodeCache from 'node-cache';
import { pathToFileURL } from 'node:url';

const app = express();
const port = Number(process.env.PORT || 3000);
const cache = new NodeCache({ stdTTL: Number(process.env.CACHE_TTL_SECONDS || 60) });
const pending = new Map();
const allowedOrigins = (process.env.CORS_ORIGINS || '*').split(',').map((v) => v.trim());
const upstream = axios.create({
  baseURL: process.env.COINGECKO_BASE_URL || 'https://api.coingecko.com/api/v3',
  timeout: 12000,
  headers: process.env.COINGECKO_API_KEY
    ? { 'x-cg-demo-api-key': process.env.COINGECKO_API_KEY }
    : {},
});

app.use((req, res, next) => {
  const origin = req.headers.origin;
  if (allowedOrigins.includes('*')) res.setHeader('Access-Control-Allow-Origin', '*');
  else if (origin && allowedOrigins.includes(origin)) res.setHeader('Access-Control-Allow-Origin', origin);
  res.setHeader('Vary', 'Origin');
  res.setHeader('Access-Control-Allow-Methods', 'GET,OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  if (req.method === 'OPTIONS') return res.sendStatus(204);
  next();
});
app.use(express.json({ limit: '32kb' }));

function ok(res, data) { return res.json({ data, error: null }); }
function validPositiveInt(value, fallback, max) {
  const parsed = Number.parseInt(value, 10);
  return Number.isInteger(parsed) && parsed > 0 ? Math.min(parsed, max) : fallback;
}
async function cached(key, fetcher, ttl = undefined) {
  const hit = cache.get(key);
  if (hit !== undefined) return hit;
  if (pending.has(key)) return pending.get(key);
  const request = fetcher().then((result) => {
    cache.set(key, result, ttl);
    return result;
  }).finally(() => pending.delete(key));
  pending.set(key, request);
  return request;
}
async function cg(path, params = {}) {
  const { data } = await upstream.get(path, { params });
  return data;
}

app.get('/api/health', (_req, res) => ok(res, { status: 'ok', upstreamKeyConfigured: Boolean(process.env.COINGECKO_API_KEY) }));
app.get('/api/coins', async (req, res, next) => {
  try {
    const currency = String(req.query.currency || 'usd').toLowerCase();
    if (!/^[a-z]{3,5}$/.test(currency)) return res.status(400).json({ data: null, error: 'Invalid currency.' });
    const params = { vs_currency: currency, per_page: validPositiveInt(req.query.limit, 50, 250), page: validPositiveInt(req.query.page, 1, 1000), order: 'market_cap_desc', sparkline: true, price_change_percentage: '24h' };
    if (req.query.ids) {
      const ids = String(req.query.ids).split(',').map((v) => v.trim()).filter(Boolean);
      if (!ids.length || ids.length > 100 || ids.some((v) => !/^[a-z0-9-]+$/i.test(v))) return res.status(400).json({ data: null, error: 'Invalid coin IDs.' });
      params.ids = ids.join(','); delete params.page; delete params.per_page;
    }
    ok(res, await cached(`coins:${JSON.stringify(params)}`, () => cg('/coins/markets', params), 45));
  } catch (error) { next(error); }
});
app.get('/api/coins/:id', async (req, res, next) => {
  if (!/^[a-z0-9-]+$/i.test(req.params.id)) return res.status(400).json({ data: null, error: 'Invalid coin ID.' });
  try {
    ok(res, await cached(`coin:${req.params.id}`, () => cg(`/coins/${encodeURIComponent(req.params.id)}`, { localization: false, tickers: false, market_data: true, community_data: false, developer_data: false, sparkline: true }), 120));
  } catch (error) { next(error); }
});
app.get('/api/coins/:id/chart', async (req, res, next) => {
  const days = String(req.query.days || '7');
  if (!/^[a-z0-9-]+$/i.test(req.params.id) || !['1', '7', '30', '90', '365'].includes(days)) return res.status(400).json({ data: null, error: 'Invalid coin ID or chart range.' });
  try { ok(res, await cached(`chart:${req.params.id}:${days}`, () => cg(`/coins/${encodeURIComponent(req.params.id)}/market_chart`, { vs_currency: 'usd', days }), 180)); }
  catch (error) { next(error); }
});
app.get('/api/coins/:id/ohlc', async (req, res, next) => {
  const days = String(req.query.days || '7');
  if (!/^[a-z0-9-]+$/i.test(req.params.id) || !['1', '7', '30', '90', '365'].includes(days)) return res.status(400).json({ data: null, error: 'Invalid coin ID or OHLC range.' });
  try { ok(res, await cached(`ohlc:${req.params.id}:${days}`, () => cg(`/coins/${encodeURIComponent(req.params.id)}/ohlc`, { vs_currency: 'usd', days }), 180)); }
  catch (error) { next(error); }
});
app.get('/api/market/global', async (_req, res, next) => {
  try { ok(res, await cached('global', () => cg('/global'), 120)); } catch (error) { next(error); }
});
app.get('/api/search', async (req, res, next) => {
  const query = String(req.query.q || '').trim();
  if (query.length < 1 || query.length > 100) return res.status(400).json({ data: null, error: 'Search query must contain 1–100 characters.' });
  try { ok(res, await cached(`search:${query.toLowerCase()}`, () => cg('/search', { query }), 300)); } catch (error) { next(error); }
});
app.get('/api/trending', async (_req, res, next) => {
  try { ok(res, await cached('trending', () => cg('/search/trending'), 300)); } catch (error) { next(error); }
});

app.use((error, _req, res, _next) => {
  const status = error.response?.status === 429 ? 429 : error.response?.status >= 500 ? 502 : 502;
  const message = status === 429 ? 'CoinGecko rate limit reached. Retry shortly.' : 'Market data provider is unavailable.';
  res.status(status).json({ data: null, error: message, retryAfter: error.response?.headers?.['retry-after'] || null });
});

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  app.listen(port, () => console.log(`Crypto API listening on ${port}`));
}
export { app, cache, pending, upstream };
