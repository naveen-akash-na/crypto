# Crypto Market Research

A Flutter market research app with a small Express backend. Coin prices, market statistics, search results, trends, and historical chart points come from CoinGecko through the backend. A CoinGecko Demo API key is needed for upstream data access; the key stays in the backend environment and is never sent to Flutter.

## Architecture

```text
lib/
├── colors/          # Shared application colors
├── constants/       # Flutter backend URL and timeouts
├── controllers/     # GetX market, detail, statistics, and watchlist state
├── displaySize/     # Existing SizeConfig responsive sizing helpers
├── models/          # Coin, market, and chart response models
├── repositories/    # Data mapping between API service and controllers
├── screens/         # Markets, coin details, statistics, and watchlist
├── services/        # Dio API client and SharedPreferences storage
├── utils/           # Currency and number formatting
└── widgets/         # Reusable tiles, charts, loading, error, and empty states
chart/standalone_chart/ # Reusable interactive trading chart from the supplied ZIP

backend/
├── server.js        # Express API, input validation, cache, and error mapping
├── .env.example     # Backend configuration template
└── test/            # Node built-in test runner checks
```

The Markets screen paginates in 50 coin pages. Search is debounced. Gainer/loser filtering and sorting apply to the coins currently loaded in the app. Pull to refresh requests the current market page again. Foreground market refresh runs every two minutes and is stopped when the app is backgrounded.

## Backend setup

1. Install Node.js 20 or newer.
2. In `backend/`, run `npm install`.
3. Copy `.env.example` to `.env` and set `COINGECKO_API_KEY` to a CoinGecko Demo API key.
4. Run `npm start` (or `npm run dev` while developing).
5. Check `http://localhost:3000/api/health`.

`COINGECKO_BASE_URL`, `PORT`, `CORS_ORIGINS`, and `CACHE_TTL_SECONDS` can also be configured in `backend/.env`. The example allows all origins for local development; restrict `CORS_ORIGINS` before deploying. Cache entries are shared across identical in-flight requests, which prevents duplicate upstream calls. A 429 response is returned with a retry hint when CoinGecko rate-limits the backend.

## Flutter setup

From the project root:

```bash
flutter pub get
flutter run -d windows --dart-define=API_BASE_URL=http://localhost:3000
```

For the Android emulator, run with:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

For a physical Android device, use the development computer's LAN address, for example `--dart-define=API_BASE_URL=http://192.168.1.20:3000`; both devices must be on the same network and the computer firewall must allow the backend port. For local web use `http://localhost:3000` and include the app origin in `CORS_ORIGINS`.

`API_BASE_URL` is a compile-time Flutter define. The default is `http://localhost:3000`, suitable for Windows desktop and local web development.

## API

All successful responses use `{ "data": ..., "error": null }`. Errors use `{ "data": null, "error": "..." }`.

| Route | Purpose |
| --- | --- |
| `GET /api/health` | Backend health and whether an upstream key is configured |
| `GET /api/coins?page=1&limit=50&currency=usd` | Market page with 24-hour change and seven-day sparkline |
| `GET /api/coins?ids=bitcoin,ethereum` | Market data for selected coin IDs |
| `GET /api/coins/:id` | Coin metadata and market data |
| `GET /api/coins/:id/chart?days=7` | Historical market chart data (`1`, `7`, `30`, `90`, `365` days) |
| `GET /api/coins/:id/ohlc?days=7` | Historical OHLC candle data for the interactive trading chart |
| `GET /api/market/global` | Global market cap, volume, active coin count, and dominance |
| `GET /api/search?q=bitcoin` | CoinGecko search matches |
| `GET /api/trending` | CoinGecko trending search results |

## Verification

```bash
flutter analyze
flutter test
cd backend
npm test
```

## Known limits

- Live data needs a valid CoinGecko Demo API key and an available network connection.
- The free upstream plan imposes request limits; cached requests reduce repeated calls but do not remove plan limits.
- CoinGecko OHLC candles use provider-selected granularity: 30-minute samples for 1–2 days, 4-hour samples for 3–30 days, and 4-day samples for longer windows.
- Price charts show the historical samples returned by CoinGecko's market chart endpoint; the sample spacing depends on the requested period and provider plan.
- Prices are displayed in USD. Currency selection and offline persistence of market data are not implemented.
- Android permits cleartext traffic for the local HTTP development backend. Use an HTTPS backend and tighten that platform setting before publishing a release.
- No trading, wallet, login, or user account features are included.
