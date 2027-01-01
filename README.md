<p align="center">
  <img src="icon.svg" alt="rssferatu: a bat over a blood moon" width="160">
</p>

<h1 align="center">rssferatu</h1>

<p align="center"><em>The opinionated RSS reader that refused to stay dead.</em></p>

**rssferatu** is one binary, one `rssferatu.toml`, and one OPML file. That's the whole app.

No plugins. No themes. No accounts. No cloud. Your feeds belong in a file you can read, and you will like it that way.

> **Status:** alive, and feeding. It reads your feeds, applies their filter rules, serves what's left on `127.0.0.1:8080`, keeps your bookmarks, and updates itself from GitHub releases.

## Install

Download a tarball for Linux (`amd64` or `arm64`) from the [releases page](https://github.com/kitevi/rssferatu/releases), then:

```sh
tar -xzf rssferatu_*_linux_amd64.tar.gz
./rssferatu
```

## Feeds

Put your feeds in `rssferatu.opml` beside the binary. An export from another reader works. Plain `http://` addresses work too, but nothing protects what they send.

To add one by hand, copy the example at the end of the list. It is only a comment, and rssferatu puts it back when it is missing. Nothing else in the list is ever changed.

The page lists titles, sources, dates and times, newest first and 100 at a time, with a divider naming the time span every 12 hours. No article text and no images. With bookmarks on, one small inline script keeps your place when you press a star. Feeds go by their name in the list, except YouTube playlists called "Videos": those go by their channel.

The list is read again every 10 minutes, and each feed is asked for news every hour. A server that fails is tried a few times at once, again 10 minutes later, and then hourly; YouTube feeds are asked two at a time so a long list does not hit YouTube all at once. When a YouTube feed keeps failing, rssferatu also tries the channel's or playlist's web page once. That page goes back much further than the feed, so only videos above the ones already known count as new, and those for members only are skipped. New ones arrive without a description or exact publish time until the feed server answers again. Break the file and the last good list stays in use, while the page says what is wrong.

Every entry is kept in `rssferatu.sqlite`, beside the binary, until 90 days after it left its feed. So you also find what came and went while you weren't looking. With 120 feeds, the file levels off at about 16 MB.

Entries without a date get the day they were first seen here. Those a feed already had when it was first read stay hidden, because nobody knows how old they are.

## Filters

[Miniflux's filtering rules][feed rules] work here too. They are attributes of a feed in `rssferatu.opml`, and a Miniflux export already has them:

```xml
<outline text="A band" xmlUrl="https://example.com/feed.xml"
         miniflux:blockFilterEntryRules="EntryTitle=(?i)\blive\b&#10;EntryDate=max-age:30d"/>
```

| Attribute | Miniflux's documentation |
| --- | --- |
| `miniflux:blocklistRules` | [Regex-Based Blocking Filters][feed rules] |
| `miniflux:keeplistRules` | [Regex-Based Keep Filters][feed rules] |
| `miniflux:blockFilterEntryRules` | [Entry Blocking Rules][entry rules] |
| `miniflux:keepFilterEntryRules` | [Entry Allow Rules][entry rules] |

The [fields][format], [date patterns], [processing order] and [examples] described there apply here too, except that:

- In XML, the line break between two rules is `&#10;`, and `<`, `&` and `"` are `&lt;`, `&amp;` and `&quot;`.
- There are no global rules, and Miniflux does not export its own. Repeat them on each feed.
- `max-age` takes whole days, hours, minutes and seconds, but nothing smaller. They can be combined: `1d12h`.
- A changed rule applies as soon as the list is read again, and to everything stored: entries you have already seen can go, and dropped ones come back.
- `EntryDate` is the date on the page. For an entry without one, that is the day it was first seen.
- A feed with a broken rule shows no entries. It is listed as not loading, with the reason.
- Rewrite and scraper rules are ignored, so `EntryContent` is always the text in the feed itself.

Patterns follow the same [RE2 syntax], except for these:

| Pattern | Here |
| --- | --- |
| `\w` `\d` `\s` `\b` | Not limited to ASCII: `\w` matches `é`, and `\s` matches a non-breaking space. |
| `{` | Only starts a repetition such as `{2,3}`. For the character, write `\{`. |
| `[` inside `[...]` | Starts a set within the set. For the character, write `\[`. |
| `&&` `--` `~~` inside `[...]` | Combine sets, as in `[a-z&&[^aeiou]]`. For the character, write it once. |
| `\<` `\>` | The start and the end of a word. For the characters, leave out the `\`. |
| `\Q...\E` `\123` | Not supported. Put `\` before each special character, and write `\x53` for a character code. |

[feed rules]: https://github.com/miniflux/v2/blob/main/docs/rules.md#feed-filtering-rules
[entry rules]: https://github.com/miniflux/v2/blob/main/docs/rules.md#entry-filtering-rules
[format]: https://github.com/miniflux/v2/blob/main/docs/rules.md#format
[date patterns]: https://github.com/miniflux/v2/blob/main/docs/rules.md#date-patterns
[processing order]: https://github.com/miniflux/v2/blob/main/docs/rules.md#processing-order
[examples]: https://github.com/miniflux/v2/blob/main/docs/rules.md#examples
[RE2 syntax]: https://github.com/google/re2/wiki/Syntax

## Bookmarks

Choose a passphrase in `rssferatu.toml`, restart, and every entry gets a ☆:

```toml
passphrase = "..."  # at least 6 characters, above any [rewrite]
```

The news stays open to everyone who can reach the page, with its ★ marks. Making or removing bookmarks, and the bookmarks page itself, takes the passphrase, once per browser. After that, a browser stays unlocked unless it stays away for 400 days. A new passphrase locks them all.

You don't have to press Enter: the passphrase is sent as soon as it is complete, by a small script in here. For that, the page tells everyone how many characters it has, so don't choose a common word. Ten wrong tries spend the allowance; it refills at 10 tries an hour, one every 6 minutes, and nobody can try again while it is empty. Browsers that are already unlocked don't notice.

Bookmarks are listed oldest entry first, and stay until you remove them, whatever becomes of the entry, its feed or your filters. A removed one can be put back for ten minutes. They live in `rssferatu.sqlite`, so back it up.

rssferatu only answers on the machine it runs on. If you put a proxy in front of it to read elsewhere, use one with `https://`, or others can read the passphrase on its way. If others have accounts on that machine, `chmod 700` the folder, because the passphrase and your bookmarks are in it.

## Configure

Drop `rssferatu.toml` beside the binary. Everything in it is optional:

```toml
port = 8080         # 1-65535
self_update = true
passphrase = "..."  # at least 6 characters, turns on bookmarks

[rewrite]
"https://example.com/" = "http://example.com:8080/"
```

Unknown settings are an error. Opinions are strict here. `port` and `passphrase` are read when it starts, the others while it runs.

`[rewrite]` fetches feeds from somewhere else than `rssferatu.opml` says: where an address starts with the left side, the right side takes its place. If several match, the longest wins. The list itself stays as it is, so you can drop in a fresh export at any time. Changes apply when the list is read again. The new address has to be a public one: Blood refuses private ones such as `127.0.0.1`.

The main use is for servers that Blood cannot talk to yet, because its `https://` only does TLS 1.3 with X25519 or P-256 keys. Their feeds are listed as not loading, with `tls handshake` in the reason. If such a server also answers over plain `http://`, without sending you back to `https://`, fetch its feeds that way until Blood catches up. Anyone on the way can read those requests, so don't do it for addresses with a password or key in them.

## Self-update

Release builds check GitHub every 10 minutes, verify the new binary against `checksums.txt`, swap it in (keeping `rssferatu.bak`), and restart into it. Turn it off in the TOML, or override it on the command line:

```sh
./rssferatu --self-update=false
./rssferatu --self-update-interval=1h
./rssferatu --self-update-timeout=30s
```

`GITHUB_TOKEN` is honored if GitHub gets grumpy. Local dev builds (`make build`) never update themselves.

## Build

Requires [Blood](https://github.com/anomalyco/blood).

```sh
make build     # build ./rssferatu
make test      # run the tests
make verify    # check, lint and test
make release   # publish a release from main
```

---

RSS + Nosferatu. It's alive. It bites.
