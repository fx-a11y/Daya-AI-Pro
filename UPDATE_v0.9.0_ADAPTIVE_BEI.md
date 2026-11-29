# Daya AI Pro v0.9.0 — Adaptive Technical BEI

## Perubahan

- BEI Screener and BEI Backtest now call the same `evaluateBeiTechnical()` engine.
- The BEI engine can classify setups as BREAKOUT, PULLBACK, TREND, MOMENTUM, WAIT, or DATA KURANG.
- BEI technical minimum is 50 valid daily candles; EMA200 is an optional long-term confirmation and is not a hard gate.
- Backtest evaluates only the historical prefix ending at each signal candle. Entry is the next candle open.
- BEI simulation uses ATR14 stop 1.5x, target 3x ATR, maximum 15 candles, and conservative stop-first handling if stop and target are both touched in one candle. A gap below stop uses the worse opening price.
- Existing US technical strategy is kept separate in `BacktestEngine.runUs()` and remains EMA20 > EMA50 > EMA200 with RSI 50–70, 1.5 ATR stop, 3 ATR target, and 20-candle horizon.
- Version bumped to 0.9.0+11.

## Important limitations — do not overstate coverage

- This is an adaptive technical rule set, not a statistically optimized strategy. Thresholds are initial hypotheses and need out-of-sample validation.
- The current BEI Screener still requests at most 18 symbols per scan session to limit API consumption. The instrument endpoint is still requested with `limit=100`. Therefore this release does **not** claim that every BEI-listed share is scanned.
- Backtest UI still accepts one ticker per run; it is not a full-universe batch backtest.
- API history availability, request quota, suspensions, delisted symbols, adjusted corporate actions, fees, taxes, and slippage may affect results. No performance results are fabricated.
- Flutter SDK was not available in the preparation environment; `flutter analyze` and APK build were not run. Run them in GitHub Actions before installing.

## Suggested validation

1. Run `flutter pub get` and `flutter analyze`.
2. Build the debug APK using the repository workflow.
3. Test BEI symbols with different characteristics (large-cap, cyclical, high-volatility, sideways) and compare Screener signals with historical Backtest signal dates.
4. Confirm AS Backtest outputs remain unchanged for the same ticker and history.
5. Before claiming full-BEI coverage, implement documented API pagination or a licensed bulk historical-data feed, and show scanned/success/failed/unscanned counts.
6. Add fees, taxes, slippage, price-limit/gap rules, corporate-action adjustment, and point-in-time delisted universe before using returns as a deployable strategy.
