<p align="center">
  <img src="icon.svg" alt="rssferatu: a bat over a blood moon" width="160">
</p>

<h1 align="center">rssferatu</h1>

<p align="center"><em>The opinionated RSS reader that refused to stay dead.</em></p>

**rssferatu** is one binary, one `rssferatu.toml`, and one OPML file. That's the whole app.

No plugins. No themes. No accounts. No cloud. Your feeds belong in a file you can read, and you will like it that way.

> **Status:** alive, barely. It reads your feeds, serves them as one page on `127.0.0.1:8080`, and updates itself from GitHub releases.

## Install

Download a tarball for Linux (`amd64` or `arm64`) from the [releases page](https://github.com/kitevi/rssferatu/releases), then:

```sh
tar -xzf rssferatu_*_linux_amd64.tar.gz
./rssferatu
```

## Feeds

Put your feeds in `rssferatu.opml` beside the binary. An export from another reader works, but extras such as Miniflux's filter rules are ignored. Plain `http://` addresses work too, but nothing protects what they send.

The page lists titles, sources and dates, newest first. No article text, no images, no scripts. Feeds go by their name in the list, except YouTube playlists called "Videos": those go by their channel.

The list is read again every 10 minutes, and each feed is asked for news every hour. Break the file and the last good list stays in use, while the page says what is wrong.

Entries without a date get the day they were first seen here. Those a feed already had when it was first read stay hidden, because nobody knows how old they are. `rssferatu.sqlite`, beside the binary, remembers this across restarts and forgets an entry 90 days after it left its feed.

## Configure

Drop `rssferatu.toml` beside the binary. Both settings are optional:

```toml
port = 8080         # 1-65535
self_update = true
```

Unknown settings are an error. Opinions are strict here.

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
