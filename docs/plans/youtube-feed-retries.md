# Retry flaky feeds, especially YouTube 503s

## Outcome

rssferatu currently treats any HTTP response as "answered": one `503 Service Unavailable`
sets `answered = now`, so `is_due` waits the full hourly `feeds_every` before asking again.
YouTube's feed server fails in streaks of minutes with 503 (and 404/500), and a first start
asks all 82 YouTube feeds in one 6-wide burst. One bad burst leaves every YouTube feed
marked "Not loading" for an hour.

Intended behavior:

- Every feed fetch retries transient failures inside the same round using Blood's HTTP retry
  helper: up to 4 total attempts, exponential backoff capped at 1s / 2s / 4s with full jitter
  seeded from the feed address, `Retry-After` respected, and a 20s deadline per feed so a
  round cannot hang. Retryable statuses are the library table: 408, 425, 429, 500, 502, 503,
  504, plus transient network errors. A 404 is not retried inside the round.
- Any failed ask is tried again once after 10 minutes (the next reading round), then at the
  normal hourly interval without exponential growth. A success resets the failure state.
  This also gives YouTube's flaky 404s a quick second chance.
- YouTube feed fetches run at most 2 at a time; other feeds keep 6 at a time.
- Existing behavior stays: entries of a failed feed are kept, the problem text is unchanged,
  conditional ETag / Last-Modified headers are still sent, and nothing cache-busts the URL.
- No new settings and no OPML changes.

Acceptance criteria:

- A 503 feed makes 4 requests in one round and still shows `HTTP 503 Service Unavailable` if
  all fail.
- A 404 feed makes 1 request in that round.
- After one failure the feed is not due immediately, is due after 10 minutes, and after a
  second failure waits the normal hour; a success resets both counters.
- A `Retry-After: 3` response sleeps at least 3s per retry (at least 9s over 3 retries).
- A mixed YouTube / non-YouTube list asks every due feed once and stores each result on the
  right feed.
- `make verify` passes and the README describes the retry cadence.

## Approach

Files: `src/reader.blood`, `src/reader_tests.blood`, `README.md`.

1. `src/reader.blood`:
   - Add constants `YOUTUBE_FETCHES_AT_ONCE = 2`, `RETRY_ATTEMPTS = 4`,
     `RETRY_BASE_MS = 1_000`, `RETRY_MAX_MS = 8_000`, `RETRY_DEADLINE_MS = 20_000`,
     `QUICK_RETRY_SECONDS = 600`.
   - Add `failures: u64 = 0` and `failed_at: Option<std.time.Timestamp> = .None` to `Feed`
     (in memory only, like the rest of `Feed`).
   - `is_due`: `failures == 0` keeps the existing `answered` + `every` rule; `failures == 1`
     waits `QUICK_RETRY_SECONDS` from `failed_at`; `failures >= 2` waits `every` from
     `failed_at`.
   - `retry_config(feed)` builds `http.RetryConfig.backoff(http.BackoffOptions { .. })` with
     the constants, `deadline_ms: .Some(RETRY_DEADLINE_MS)`, `jitter: true`,
     `respect_retry_after: true`, and `seed: std.hash.xxh64(std.bytes.of_str(feed.source.url), 0u64)`.
   - `ask` needs `std.sys.Clock` and calls `http.execute_with_retry_and_redirects(request,
     retry_config(feed), http.RedirectConfig {})` instead of `http.execute_with_redirects`.
     Every failure path increments `failures` and sets `failed_at = .Some(now)`; every success
     path (304 and parsed document) resets them to 0 / `.None`.
   - Add `fetch_address(feed)` (`rewritten ?? url`) and use it in `request_for` and in
     `ask_due` to split due feeds into YouTube (`starts_with(YOUTUBE)`) and the rest. Ask the
     rest with `for_n_bounded(..., FETCHES_AT_ONCE)` and YouTube with
     `for_n_bounded(..., YOUTUBE_FETCHES_AT_ONCE)`, then write each result back to its original
     index. Keep the cancellation check before writing results back, so a cancelled round
     still leaves the feeds untouched.
2. `src/reader_tests.blood`: update the unreachable-server test for the 10-minute quick retry,
   and add tests for 503 retries, 404 single attempt, quick-then-hourly cadence, Retry-After,
   and a mixed YouTube / non-YouTube list.
3. `README.md`: say that a failed feed is retried after 10 minutes and then hourly, and that
   YouTube feeds are asked two at a time.

## Decisions

- **Use Blood's built-in retry helper, not a hand-written loop.** `pkg/http` already has
  `execute_with_retry_and_redirects`, `RetryConfig.backoff`, `is_retryable_status`,
  `Retry-After` parsing (delta seconds and HTTP date), cancellation checks, and deadline
  handling. A scratch probe in `/tmp/retry_probe` confirmed: 503 with 4 attempts makes 4
  requests and returns the last 503 response; 404 makes 1 request; `Retry-After: 3` with 3
  retries advances `Clock.Test` by at least 9s; `std.hash.xxh64(std.bytes.of_str(url), 0)`
  compiles and seeds jitter deterministically per URL.
- **4 attempts, 1s base, 8s cap, 20s deadline.** FreshRSS's YouTube extension retries up to 6
  times; feedreader retries a single failure after ~15 minutes. Four attempts bridge short
  blips without multiplying load during multi-minute outages, and the 20s deadline bounds a
  feed's worst case below the existing 30s per-request timeout. Full jitter with a per-URL
  seed spreads retries across the 82 YouTube feeds.
- **One 10-minute quick retry, then hourly, no exponential doubling.** Matches feedreader's
  YouTube fix (issue #19) and FreshRSS's `Retry-After` handling without adding persistent
  state. A feed that has never loaded is due immediately; a feed whose rules or rewrite change
  still starts fresh through `follow`.
- **`Retry-After` is honored inside the round only.** YouTube sends no `Retry-After`; a hint
  longer than the remaining 20s deadline makes the helper stop retrying and return the last
  response, which the 10-minute quick retry then handles. Persisting a server-supplied
  retry time across rounds would need a new timestamp and parsing the error headers; deferred.
- **YouTube concurrency 2, others 6.** The FreshRSS maintainer hypothesized request volume
  (issue #8808), and the user has 82 YouTube feeds; 2 at a time keeps the burst small while
  still finishing a normal round in seconds.
- **Generic policy, not YouTube-only.** 5xx/429/408/425 retries help any flaky feed and avoid
  URL special cases; the 10-minute quick retry covers YouTube's flaky 404s without retrying
  404 inside a round.
- **Assumption / unverified:** the concurrency cap cannot be observed with `http.Client.Stub`
  because stub replies have no latency; the test covers result alignment, and the cap is
  checked by the two `for_n_bounded` bounds and manual review. No fallback scraping of
  YouTube channel pages (the FreshRSS extension does this); it is a larger, brittle change.

## Boundaries

- No OPML URL rewriting (`channel_id` -> `playlist_id`), no proxy, no API key, no new setting.
- No persisted failure state: a restart still asks every feed again.
- No YouTube channel-page fallback, no domain-wide `Retry-After` pause, no cache-busting.
- No changes to `main.blood`, `store.blood`, `page.blood`, or the database schema.

## Verification

- `blood test src/reader.blood --show-output`:
  - 503 stub: 4 requests in round 1; problem text `HTTP 503 Service Unavailable`; immediate
    round 2 asks 0 more; after 10 minutes round 3 asks 4 more; after 10 more minutes round 4
    asks 0; after enough time for the hourly wait, a 200 succeeds and clears the problem;
    after that the feed waits the normal hour.
  - 404 stub: 1 request in round 1, then recovers after 10 minutes.
  - `Retry-After: 3` stub: 4 requests and `std.sys.Clock.Test.reading() >= 9_000_000_000`.
  - Unreachable server: 4 attempts in round 1, then recovers after the 10-minute advance.
  - Mixed list of YouTube and other feeds: all 3 requested once, all entries on the page.
  - Existing tests for hourly cadence, rules, rewrites, storage, channel names, and shutdown
    stay green.
- `make verify` (check, lint, all tests). No `main.blood` change, so no binary build is needed.

## Docs

- `README.md` "Feeds" section: update the polling paragraph to name the 10-minute retry, the
  hourly fallback, and the YouTube two-at-a-time pacing.

## Recovery

All new fields are in-memory only; there is no migration or irreversible write. Reverting the
commit restores the previous one-request-per-round behavior.
