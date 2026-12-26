# OPML test fixture

`feeds.opml` is a 22-feed subset of a real Miniflux export (124 feeds),
keeping one entry for every feed type and OPML variant found in the original.
Each outline and the `<head>` are copied verbatim; only the feed list is
shortened. All entries keep `type="rss"`, as Miniflux wrote them, even for
Atom feeds.

The original export contained only RSS 2.0 and Atom 1.0 feeds. There were no
RSS 1.0/RDF, JSON Feed, or other formats.

## Feed types

| Case | Feed | Notes |
|---|---|---|
| RSS 2.0, plain minimal | A Closer Listen recommendations | No namespaces; title/link/guid/description/pubDate on every item; outline has `description` |
| RSS 2.0, optional item description | Bernardo Vecchia Stein / Daniel Sidhion | 13 of 36 items have no `<description>` |
| RSS 2.0, no item guid | { Mario Zechner } | Items omit `<guid>` |
| RSS 2.0, no item link, ISO-8859-1 | Still Drinking | XML declaration says `ISO-8859-1`; items omit `<link>` |
| RSS 2.0 + `atom:link` | cosmic-cow | `xmlns:atom` present, items have no extra fields |
| RSS 2.0 + `dc:creator` | Arch Linux: Recent news updates | `dc:creator` on items |
| RSS 2.0 + `dc:creator` + `category` | This Week in Rust | |
| RSS 2.0, rich WordPress | Kill Six Billion Demons | `content:encoded`, `comments`, `slash:comments`, `wfw:commentRss`, `category` |
| RSS 2.0, WordPress.com + Media RSS | The Untranslated | `com-wordpress:feed-additions:1:post-id`, `media:content`, `category`, `comments`, `wfw:commentRss` |
| RSS 2.0, Media RSS | PrismML News | `media:content` and `media:thumbnail`, Webflow generator |
| RSS 2.0, Substack/podcast | Tone Glow | `itunes` namespace, `enclosure`, `content:encoded`, channel `image`/`lastBuildDate` |
| RSS 2.0, custom plugin namespace + enclosure | Comics – StoneToss | `toocheke.com/rss` namespace (`comicscout_thumbnail`, `featured_image`), image `enclosure` |
| RSS 2.0, Mastodon | Shodan | `webfeeds` namespace, `media:content`, items omit `<title>`, `guid` is a permalink |
| RSS 2.0, undated items | Made in Abyss - Releases on MangaUpdates | Items only have `title` and `description`; no item dates, no `link`/`guid`, no channel date |
| RSS 2.0, empty channel | Recommendations \| a closer listen | Zero items, channel has `lastBuildDate` and `atom:link` |
| Atom 1.0 blog | Armin Ronacher's Thoughts and Writings | Entries have `author`, `content`, `id`, `link`, `published`, `updated` |
| Atom 1.0 YouTube channel | april clucks | `yt:videoId`, `yt:channelId`, `media:group`; ISO 8601 dates |
| Atom 1.0 YouTube playlist | Basic Logic | `yt:playlistId` at feed level; outline `htmlUrl` equals `xmlUrl` |
| Atom 1.0 empty YouTube channel | The Dulce Base Files | Zero entries; channel `<published>` only |

Partial-field cases are ordinary RSS 2.0 item shapes rather than separate
feed formats; they are included because parsers must tolerate missing tags.

## OPML outline variants

| Variant | Feed | Notes |
|---|---|---|
| `description` attribute | A Closer Listen recommendations, PrismML News, { Mario Zechner } | |
| `miniflux:ignoreHTTPCache` | Forest Anon | Also carry `miniflux:userAgent` |
| `miniflux:userAgent` | Forest Anon | Full browser UA string |
| `miniflux:keeplistRules` | Tone Glow, Shodan | Contains regex-style rule text |
| `miniflux:blocklistRules` | TheCenteredTarnished | |
| `miniflux:keepFilterEntryRules` | Videos (playlist `UULFqFzWxSCi39LnW1JKFR3efg`) | |
| `htmlUrl` equals `xmlUrl` | Basic Logic, Videos | Miniflux writes the feed URL as `htmlUrl` for playlists |

All feeds sit inside the single group outline `text="_"`.

## Hash-flooding guids

`hash_flood_guids.txt` holds 30,000 distinct 10-character strings precomputed
so that Blood's fixed, unseeded `str` hash sends all of them to the same hash
table bucket group. Feeds supplying guids like these turn `std.Map`/`std.Set`
operations into linear probe-chain walks; the merge and feed-parser tests read
it to check that feed-chosen keys are indexed by ordered trees instead.
