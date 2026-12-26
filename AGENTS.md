# AGENTS.md

rssferatu is an RSS reader in one binary: it fetches feeds, keeps the entries in SQLite and serves them as HTML. It is written in **Blood**, a young language that you do not know. It looks like Rust and is not, so never write it from memory: every answer is one `blood` command away.

## Working here

1. Before your first edit, run `blood guide`, `blood guide language` and `blood guide traps`.
2. Pick the file from the table and read it whole. They are short.
3. Put a test in its `*_tests.blood`, then edit.
4. Run `blood test src/FILE.blood` until it passes. It takes seconds, and covers the file and its callers. `cached` tests have passed before, and nothing they use has changed since.
5. Finish with `make verify`: check, lint and all tests. `blood check` alone proves little, because tests and builds refuse code that it accepts. No test reaches `main.blood`: if you changed that, also run `blood build -o /tmp/rssferatu`.

Run these commands plainly. Their output is short, and wrapped in `timeout` or `$?` checks they may be refused.

| To change | Edit in `src/` |
|---|---|
| When feeds are asked, fetching, "not loading" | `reader` |
| Turning RSS and Atom into entries; their dates | `feed`; `date` |
| The feed list; its filter rules | `opml`; `rules` |
| The database: storing, merging, bookmarks, lists | `store` |
| Routes, forms, headers; passphrase and cookie | `web`; `gate` |
| HTML, CSS, inline scripts | `page` |
| `rssferatu.toml`; command-line flags | `settings`; `options` |
| Updates from GitHub releases; version numbers | `self_update`; `version` |
| Start, shutdown, restart | `../main` |

There are no imports: every `priv fn` can be called by its bare name from every file. Shared helpers: `one_line`, `web_address`, `attribute`, `parse_digits`, `two`, `unix_seconds`, `log_line`, `path_beside_program`.

Before you change a signature or a struct, `blood show NAME --callers` lists what depends on it, tests included. Give a new parameter or field a default, as in `size: u64 = 100`, and none of that has to change.

## Looking things up

| You want | Run |
|---|---|
| The methods of a type | `blood map 'std.Vec.*' --sig`, likewise for `Option` or `BTreeMap`; those of `str` are in `'std.text.*'` |
| A function, by part of its name | `blood map 'std.*split*' --sig` |
| A function, by what it does | `blood map 'std.*' --docs \| grep -i percent` |
| One item | `blood show std.text.split_once --docs` for signature and docs, `blood show merge` for source; a wrong name gets you near matches |
| A package: `html`, `http`, `xml`, `toml`, `bsqlite`, `regex`, `tar`, `cli` | `blood map 'http.*Cookie*' --sig` |
| More about the language | `blood guide ownership`, `effects` (`needs`, `fails`, `provide`) or `testing` |

Never run `blood map` without a pattern or a file: it prints up to half a million characters. `blood guide std` is only an everyday selection, so what it lacks may still exist.

## When code is refused

- Fix the first refusal that gives a reason, the way its `hint:` says. The rest often says "same as above".
- `unbound_name` and `dot_call`: there is no such thing. Look it up instead of guessing again.
- `no method` on `[str; 3]`: an array literal is not a `Vec` until you say so, as in `let names: Vec<str> = ["a", "b"]`.
- `?` on an `Option` only works in a function that returns one. Elsewhere: `x ?? fallback`, `x ?? return`, `x ?? continue`.

## Rules

- Look in std and the packages before you write a helper. The less code of our own, the better.
- Everything in a feed comes from a stranger:
  - Use it as a key only in `std.BTreeMap` and `std.BTreeSet`. `Map` and `Set` can be flooded with colliding keys.
  - Put it into HTML only through `html"…${text}…"`, which escapes it. `raw_trusted` is for our own constants.
  - Check before you index or slice it. A trap ends the whole program, and `s[a..b]` traps in the middle of a character.
  - Keep work on it far from quadratic, above all while the state mutex is held: every page waits for that.
- Do not touch `.blood/` (a local store), `src/build_info.blood` (the build writes it), or `rssferatu` and `rssferatu.*` in the root (someone's running copy and their data). A build without `-o` replaces that program.
