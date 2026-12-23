# rssferatu — local build and release helpers.
#
#   make build            Build ./rssferatu with the current commit in its version line
#   make run              Build and run ./rssferatu (ARGS=... passes arguments)
#   make install          Install ./rssferatu into ~/bin (BINDIR=... overrides)
#   make test             Run the test suite
#   make check            Check the package
#   make lint             Lint the package
#   make verify           Run check, lint and test
#   make sysroots         Download the Linux musl sysroots used for release builds
#   make release-build    Build release tarballs and checksums in dist/ (no publish)
#   make release          Test, build and publish a release on GitHub
#   make clean            Remove ./rssferatu and dist/

BLOOD_BIN ?= blood
ENTRY := rssferatu.main
PROGRAM := rssferatu
BINDIR ?= $(HOME)/bin
DIST ?= dist
BUILD_PROFILE ?= --release
MUSL_CACHE ?= $(if $(XDG_CACHE_HOME),$(XDG_CACHE_HOME),$(HOME)/.cache)/rssferatu/musl

.PHONY: all build run install deps test check lint verify clean sysroots release-build release help

all: build

deps:
	$(BLOOD_BIN) pkg fetch

# Local builds stay versioned as dev, but record the commit they came from.
build: deps
	@set -eu; \
	backup=$$(mktemp); \
	cp src/build_info.blood "$$backup"; \
	trap 'mv "$$backup" src/build_info.blood' EXIT; \
	commit=$$(git rev-parse --short HEAD 2>/dev/null || echo unknown); \
	if [ "$$commit" != unknown ] && [ -n "$$(git status --porcelain)" ]; then commit="$$commit-dirty"; fi; \
	committed=$$(git show --no-patch --format=%cs HEAD 2>/dev/null || echo unknown); \
	built=$$(date -u +%F); \
	{ \
		echo 'namespace rssferatu'; \
		echo; \
		echo 'priv const VERSION: str = "dev"'; \
		echo "priv const COMMIT: str = \"$$commit\""; \
		echo "priv const COMMIT_DATE: str = \"$$committed\""; \
		echo "priv const BUILD_DATE: str = \"$$built\""; \
	} > src/build_info.blood; \
	$(BLOOD_BIN) build $(ENTRY) $(BUILD_PROFILE) -o $(PROGRAM); \
	./$(PROGRAM) --version

run: build
	./$(PROGRAM) $(ARGS)

install: build
	install -d "$(DESTDIR)$(BINDIR)"
	install -m 755 $(PROGRAM) "$(DESTDIR)$(BINDIR)/$(PROGRAM)"

test: deps
	$(BLOOD_BIN) test

check: deps
	$(BLOOD_BIN) check

lint: deps
	$(BLOOD_BIN) lint

verify: check lint test

sysroots:
	@bash scripts/musl-sysroots.sh "$(MUSL_CACHE)"

release-build:
	@DIST="$(DIST)" MUSL_CACHE="$(MUSL_CACHE)" BLOOD_BIN="$(BLOOD_BIN)" bash scripts/release.sh --no-publish

release:
	@DIST="$(DIST)" MUSL_CACHE="$(MUSL_CACHE)" BLOOD_BIN="$(BLOOD_BIN)" bash scripts/release.sh

clean:
	rm -f $(PROGRAM)
	rm -rf $(DIST)

help:
	@sed -n 's/^#   //p' $(firstword $(MAKEFILE_LIST))
