# Offline sync

Make the tide chart work without a connection, for beaches with no signal.

## Steps

1. **Cache forecasts.** Keep the next 7 days per saved beach in IndexedDB.
2. **Sync on reconnect.** Refresh stale beaches when the app comes back online.
3. **Show freshness.** Label the chart "Updated 2 h ago" when offline.

## Done when

- [x] The chart renders from the cache in airplane mode
- [x] A stale forecast refreshes within 5 s of reconnecting
- [ ] The freshness label is translated

> Tides change slowly: a 6-hour-old forecast is still good enough to plan a swim.
