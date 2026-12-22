# AGENTS.md

This is a Blood package (`package.blood` + `.blood` files). Blood is early pre-alpha: no backward compatibility before 1.0.

## Find what you need from Blood

Run `blood guide` for the one-screen overview, then:

| Need | Command |
|---|---|
| Language, ownership, effects, testing, style, traps | `blood guide <topic>` (`blood guide list` shows all topics) |
| Exact stdlib signatures | `blood guide std` |
| Project tree, module deps, outline, signatures | `blood map`, `blood map --sig`, `blood map --docs` |
| One symbol: source, signature, docs, callers | `blood show SYM --sig`, `--docs`, `--callers`, `--expanded` |
| Search stdlib by name | `blood map --sig 'std.text.*'` |
| Available first-party packages | `blood guide packages` |
| CLI reference | `blood <verb> -h`, `blood --help-all` |

`blood` commands auto-sync disk edits on the default branch unless `--frozen`.

## Workflow

- Inner loop: edit, then `blood test` (checks selected tests and what they reach; skip `check`/`lint` while iterating).
- Finish gate: `blood check` and `blood lint` (plus `blood build` for binaries).
- Run an entry or script: `blood run [ENTRY | FILE.blood] [-- ARGS...]`.
- `blood test` exits `2` when no test matches.

## Core laws (full detail in `blood guide`)

1. Ownership: params borrow; pass `mut x` / `move x` at call sites; `let` is mutable by default (no `let mut`).
2. Length: `.len()`, not `.len`.
3. Failures: `fn f() -> T needs { S } fails { E }`; `?` / `??`; tests omit `fails`.
4. Effects: `provide { std.sys.Host } { ... }` at root (`std.os.Libc` is separate).
5. Syntax: `@derive(Copy)`, `continue(..)`, `pub`/`priv`, `.` not `::`, `if x is .Some(v)`, `"$x ${e}"`, tail returns.

## Project

- Package `rssferatu` (`package.blood`, entry `rssferatu.main`); code in `main.blood` or `src/*.blood`.
- Tests live in `test "..." { ... }` blocks or sibling `*_tests.blood` files.
- `.blood/` is local store state; do not edit or commit it.
