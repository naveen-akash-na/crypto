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
const configuredCoinGeckoKey = process.env.COINGECKO_API_KEY || '';
const hasCoinGeckoKey = Boolean(
  configuredCoinGeckoKey && !/(replace|your[-_ ]?key|example)/i.test(configuredCoinGeckoKey),
);
const upstream = axios.create({
  baseURL: process.env.COINGECKO_BASE_URL || 'https://api.coingecko.com/api/v3',
  timeout: 12000,
  headers: hasCoinGeckoKey
    ? { 'x-cg-demo-api-key': configuredCoinGeckoKey }
    : {},
});
const coinPaprika = axios.create({
  baseURL: process.env.COINPAPRIKA_BASE_URL || 'https://api.coinpaprika.com/v1',
  timeout: 12000,
});

const binance = axios.create({
  baseURL: process.env.BINANCE_BASE_URL || 'https://api.binance.com',
  timeout: 12000,
});
const geckoIdsByPaprikaId = {
  'btc-bitcoin': 'bitcoin',
  'eth-ethereum': 'ethereum',
  'usdt-tether': 'tether',
  'bnb-binance-coin': 'binancecoin',
  'xrp-xrp': 'ripple',
  'usdc-usd-coin': 'usd-coin',
  'sol-solana': 'solana',
  'trx-tron': 'tron',
  'doge-dogecoin': 'dogecoin',
  'ada-cardano': 'cardano',
  'steth-lido-staked-ether': 'staked-ether',
  'bch-bitcoin-cash': 'bitcoin-cash',
  'sui-sui': 'sui',
  'avax-avalanche': 'avalanche-2',
  'xlm-stellar': 'stellar',
  'hbar-hedera-hashgraph': 'hedera-hashgraph',
  'shib-shiba-inu': 'shiba-inu',
  'ltc-litecoin': 'litecoin',
  'uni-uniswap': 'uniswap',
  'dot-polkadot': 'polkadot',
  'dai-dai': 'dai',
  'near-near-protocol': 'near',
  'etc-ethereum-classic': 'ethereum-classic',
  'atom-cosmos': 'cosmos',
  'fil-filecoin': 'filecoin',
  'icp-internet-computer': 'internet-computer',
};
const paprikaIdsByGeckoId = Object.fromEntries(
  Object.entries(geckoIdsByPaprikaId).map(([paprikaId, geckoId]) => [geckoId, paprikaId]),
);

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

function ok(res, data, provider = 'coingecko') {
  res.setHeader('X-Market-Data-Provider', provider);
  return res.json({ data, error: null });
}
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
  if (typeof data === 'string') {
    try { return JSON.parse(data); } catch { /* Return provider text unchanged. */ }
  }
  return data;
}
async function paprika(path, params = {}) {
  const { data } = await coinPaprika.get(path, { params });
  if (typeof data === 'string') {
    try { return JSON.parse(data); } catch { /* Return provider text unchanged. */ }
  }
  return data;
}
async function withProviderFallback(primary, fallback) {
  try {
    return { data: await primary(), provider: 'coingecko' };
  } catch (primaryError) {
    try {
      return { data: await fallback(), provider: 'coinpaprika' };
    } catch {
      throw primaryError;
    }
  }
}
function appCoinId(paprikaId) {
  return geckoIdsByPaprikaId[paprikaId] || paprikaId;
}
function providerCoinId(id) {
  return paprikaIdsByGeckoId[id] || id;
}
function mapPaprikaTicker(ticker, currency = 'USD') {
  const quote = ticker.quotes?.[currency] || ticker.quotes?.USD || {};
  return {
    id: appCoinId(ticker.id),
    name: ticker.name,
    symbol: ticker.symbol,
    image: `https://static.coinpaprika.com/coin/${ticker.id}/logo.png`,
    market_cap_rank: ticker.rank,
    current_price: quote.price || 0,
    price_change_percentage_24h: quote.percent_change_24h || 0,
    market_cap: quote.market_cap || 0,
    total_volume: quote.volume_24h || 0,
    sparkline_in_7d: { price: [] },
  };
}
async function paprikaTickers(currency = 'USD') {
  return cached(
    `paprika:tickers:${currency}`,
    () => paprika('/tickers', { quotes: currency }),
    600,
  );
}
async function paprikaMarkets(params) {
  const tickers = await paprikaTickers(params.vs_currency.toUpperCase());
  if (!Array.isArray(tickers)) return [];
  if (params.ids) {
    const wanted = params.ids.split(',').map(providerCoinId);
    return tickers
      .filter((ticker) => wanted.includes(ticker.id))
      .map((ticker) => mapPaprikaTicker(ticker, params.vs_currency.toUpperCase()));
  }
  const start = (params.page - 1) * params.per_page;
  return tickers
    .slice(start, start + params.per_page)
    .map((ticker) => mapPaprikaTicker(ticker, params.vs_currency.toUpperCase()));
}
async function paprikaGlobal() {
  const [summary, ethereum] = await Promise.all([
    cached('paprika:global', () => paprika('/global'), 600),
    cached(
      'paprika:ticker:eth-ethereum',
      () => paprika('/tickers/eth-ethereum', { quotes: 'USD' }),
      600,
    ).catch(() => null),
  ]);
  const ethCap = ethereum?.quotes?.USD?.market_cap || 0;
  const totalCap = summary.market_cap_usd || 0;
  return {
    data: {
      total_market_cap: { usd: totalCap },
      total_volume: { usd: summary.volume_24h_usd || 0 },
      market_cap_percentage: {
        btc: summary.bitcoin_dominance_percentage || 0,
        eth: totalCap ? (ethCap / totalCap) * 100 : 0,
      },
      market_cap_change_percentage_24h_usd: summary.market_cap_change_24h || 0,
      active_cryptocurrencies: summary.cryptocurrencies_number || 0,
    },
  };
}
async function paprikaCoinDetails(id) {
  const paprikaId = providerCoinId(id);
  const [profile, ticker] = await Promise.all([
    cached(
      `paprika:coin:${paprikaId}`,
      () => paprika(`/coins/${encodeURIComponent(paprikaId)}`),
      600,
    ),
    cached(
      `paprika:ticker:${paprikaId}`,
      () => paprika(`/tickers/${encodeURIComponent(paprikaId)}`, { quotes: 'USD' }),
      600,
    ),
  ]);
  const quote = ticker.quotes?.USD || {};
  return {
    id,
    description: { en: profile.description || '' },
    market_data: {
      current_price: { usd: quote.price || 0 },
      price_change_percentage_24h: quote.percent_change_24h || 0,
      market_cap: { usd: quote.market_cap || 0 },
      total_volume: { usd: quote.volume_24h || 0 },
      circulating_supply: ticker.circulating_supply,
      total_supply: ticker.total_supply,
      max_supply: ticker.max_supply,
      ath: { usd: quote.ath_price || 0 },
    },
  };
}
async function paprikaChart(id, days) {
  const interval = days === '1' ? '1h' : '24h';
  const start = new Date(Date.now() - Number(days) * 86400000)
    .toISOString()
    .slice(0, 10);
  const rows = await paprika(
    `/tickers/${encodeURIComponent(providerCoinId(id))}/historical`,
    { start, interval, limit: Number(days) + 1 },
  );
  const prices = [];
  const marketCaps = [];
  const volumes = [];
  for (const row of Array.isArray(rows) ? rows : []) {
    const timestamp = Date.parse(row.timestamp);
    if (!Number.isFinite(timestamp)) continue;
    if (typeof row.price === 'number') prices.push([timestamp, row.price]);
    if (typeof row.market_cap === 'number') marketCaps.push([timestamp, row.market_cap]);
    if (typeof row.volume_24h === 'number') volumes.push([timestamp, row.volume_24h]);
  }
  return { prices, market_caps: marketCaps, total_volumes: volumes };
}
async function paprikaOhlc(id) {
  const rows = await paprika(
    `/coins/${encodeURIComponent(providerCoinId(id))}/ohlcv/latest`,
    { quote: 'usd' },
  );
  return (Array.isArray(rows) ? rows : [])
    .filter((row) => row && row.time_open && [row.open, row.high, row.low, row.close].every(Number.isFinite))
    .map((row) => [Date.parse(row.time_open), row.open, row.high, row.low, row.close]);
}

async function binanceOhlc(symbol, interval) {
  const { data } = await binance.get('/api/v3/klines', {
    params: { symbol: `${symbol}USDT`, interval, limit: 500 },
  });
  if (!Array.isArray(data)) throw new Error('Invalid Binance candle response.');
  return data
    .filter((row) => Array.isArray(row) && row.length >= 5)
    .map((row) => [Number(row[0]), Number(row[1]), Number(row[2]), Number(row[3]), Number(row[4])])
    .filter((row) => row.every(Number.isFinite));
}
app.get('/api/health', (_req, res) => ok(res, {
  status: 'ok',
  upstreamKeyConfigured: hasCoinGeckoKey,
  fallbackProvider: 'coinpaprika',
}));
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
    const result = await cached(
      `coins:${JSON.stringify(params)}`,
      () => withProviderFallback(
        () => cg('/coins/markets', params),
        () => paprikaMarkets(params),
      ),
      300,
    );
    ok(res, result.data, result.provider);
  } catch (error) { next(error); }
});
app.get('/api/coins/:id', async (req, res, next) => {
  if (!/^[a-z0-9-]+$/i.test(req.params.id)) return res.status(400).json({ data: null, error: 'Invalid coin ID.' });
  try {
    const result = await cached(
      `coin:${req.params.id}`,
      () => withProviderFallback(
        () => cg(`/coins/${encodeURIComponent(req.params.id)}`, { localization: false, tickers: false, market_data: true, community_data: false, developer_data: false, sparkline: true }),
        () => paprikaCoinDetails(req.params.id),
      ),
      300,
    );
    ok(res, result.data, result.provider);
  } catch (error) { next(error); }
});
app.get('/api/coins/:id/chart', async (req, res, next) => {
  const days = String(req.query.days || '7');
  if (!/^[a-z0-9-]+$/i.test(req.params.id) || !['1', '7', '30', '90', '365'].includes(days)) return res.status(400).json({ data: null, error: 'Invalid coin ID or chart range.' });
  try {
    const result = await cached(
      `chart:${req.params.id}:${days}`,
      () => withProviderFallback(
        () => cg(`/coins/${encodeURIComponent(req.params.id)}/market_chart`, { vs_currency: 'usd', days }),
        () => paprikaChart(req.params.id, days),
      ),
      600,
    );
    ok(res, result.data, result.provider);
  }
  catch (error) { next(error); }
});
app.get('/api/coins/:id/ohlc', async (req, res, next) => {
  const days = String(req.query.days || '7');
  if (!/^[a-z0-9-]+$/i.test(req.params.id) || !['1', '7', '30', '90', '365'].includes(days)) return res.status(400).json({ data: null, error: 'Invalid coin ID or OHLC range.' });
  const interval = String(req.query.interval || '');
  const symbol = String(req.query.symbol || '').toUpperCase();
  if (interval) {
    if (!new Set(['1m', '5m', '15m', '1h', '4h', '1w', '1M']).has(interval) || !/^[A-Z0-9]{2,20}$/.test(symbol)) {
      return res.status(400).json({ data: null, error: 'Invalid timeframe or symbol.' });
    }
    try {
      const rows = await cached(`binance:${symbol}USDT:${interval}`, () => binanceOhlc(symbol, interval), 15);
      if (rows.length > 1) return ok(res, rows, 'binance');
    } catch (_) {
      // Fall back to the configured broad-market providers below.
    }
  }
  try {
    const result = await cached(
      `ohlc:${req.params.id}:${days}`,
      () => withProviderFallback(
        () => cg(`/coins/${encodeURIComponent(req.params.id)}/ohlc`, { vs_currency: 'usd', days }),
        () => paprikaOhlc(req.params.id),
      ),
      600,
    );
    ok(res, result.data, result.provider);
  }
  catch (error) { next(error); }
});
app.get('/api/market/global', async (_req, res, next) => {
  try {
    const result = await cached(
      'global',
      () => withProviderFallback(() => cg('/global'), paprikaGlobal),
      300,
    );
    ok(res, result.data, result.provider);
  } catch (error) { next(error); }
});
app.get('/api/search', async (req, res, next) => {
  const query = String(req.query.q || '').trim();
  if (query.length < 1 || query.length > 100) return res.status(400).json({ data: null, error: 'Search query must contain 1â€“100 characters.' });
  try {
    const result = await cached(
      `search:${query.toLowerCase()}`,
      () => withProviderFallback(
        () => cg('/search', { query }),
        async () => {
          const response = await paprika('/search', {
            q: query,
            c: 'currencies',
            limit: 20,
          });
          return {
            coins: (response.currencies || []).map((coin) => ({
              id: appCoinId(coin.id),
              name: coin.name,
              symbol: coin.symbol,
              market_cap_rank: coin.rank,
            })),
          };
        },
      ),
      300,
    );
    ok(res, result.data, result.provider);
  } catch (error) { next(error); }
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
