#!/usr/bin/env bash
# Build (and optionally publish) a timestamped rssferatu release.
set -euo pipefail

cd "$(dirname "$0")/.."

publish=1
for arg in "$@"; do
  case "$arg" in
    --no-publish) publish=0 ;;
    -h|--help) echo "usage: scripts/release.sh [--no-publish]"; exit 0 ;;
    *) echo "error: unknown argument: $arg" >&2; exit 2 ;;
  esac
done

program=rssferatu
entry=rssferatu.main
dist=${DIST:-dist}
blood_bin=${BLOOD_BIN:-blood}
musl_cache=${MUSL_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/rssferatu/musl}
build_info=src/build_info.blood

die() { echo "error: $*" >&2; exit 1; }

if [ "$publish" -eq 1 ]; then
  branch=$(git symbolic-ref --quiet --short HEAD || true)
  if [ "$branch" != main ]; then
    die "releases are made from main, not from ${branch:-detached HEAD}."
  fi
  if [ -n "$(git status --porcelain)" ]; then
    die "working tree is not clean; commit or stash changes first."
  fi
  sha=$(git rev-parse HEAD)
  remote_sha=$(git ls-remote origin refs/heads/main | cut -f1)
  if [ "$sha" != "$remote_sha" ]; then
    die "main is not pushed (local $sha, origin/main ${remote_sha:-missing}). Push first."
  fi
  command -v gh >/dev/null 2>&1 || die "gh is required to publish a release."
  gh auth status >/dev/null 2>&1 || die "gh is not authenticated; run 'gh auth login'."
else
  sha=$(git rev-parse HEAD)
fi

if [ -n "${VERSION:-}" ]; then
  version=$VERSION
else
  read -r year month day hour minute second <<<"$(date -u +'%Y %m %d %H %M %S')"
  version="$year.$((10#$month * 100 + 10#$day)).$((10#$hour * 10000 + 10#$minute * 100 + 10#$second))"
fi
if ! [[ "$version" =~ ^[1-9][0-9]*\.[1-9][0-9]*\.(0|[1-9][0-9]*)$ ]]; then
  die "$version is not a MAJOR.MINOR.PATCH version."
fi
if [ "$publish" -eq 1 ] && gh release view "$version" >/dev/null 2>&1; then
  die "release $version already exists. Start a new run."
fi

backup=$(mktemp)
cp "$build_info" "$backup"
trap 'mv "$backup" "$build_info"' EXIT

commit=$(git rev-parse --short HEAD)
if [ -n "$(git status --porcelain)" ]; then commit="$commit-dirty"; fi
commit_date=$(git show --no-patch --format=%cs HEAD)
build_date=$(date -u +%F)
cat > "$build_info" <<EOF
namespace rssferatu

priv const VERSION: str = "$version"
priv const COMMIT: str = "$commit"
priv const COMMIT_DATE: str = "$commit_date"
priv const BUILD_DATE: str = "$build_date"
EOF

"$blood_bin" pkg fetch
"$blood_bin" test
bash scripts/musl-sysroots.sh "$musl_cache"

rm -rf "$dist"
mkdir -p "$dist"

host_arch=$(uname -m)
case "$host_arch" in
  x86_64|amd64) host_cpu=amd64 ;;
  aarch64|arm64) host_cpu=arm64 ;;
esac

for spec in "amd64 x86_64-unknown-linux-musl" "arm64 aarch64-unknown-linux-musl"; do
  read -r arch triple <<<"$spec"
  stage="$dist/$arch"
  mkdir -p "$stage"
  echo "building $program $version for linux_$arch..."
  BLOOD_CPU=generic BLOOD_MUSL_SYSROOT="$musl_cache/linux_$arch" \
    "$blood_bin" build "$entry" --release --target "$triple" -o "$stage/$program"
  if [ "$arch" = "$host_cpu" ]; then
    "$stage/$program" --version | tee /dev/stderr | grep -F "$program $version (" >/dev/null
  fi
  tar -C "$stage" -czf "$dist/${program}_${version}_linux_${arch}.tar.gz" "$program"
done

(cd "$dist" && sha256sum ${program}_*.tar.gz >checksums.txt)
printf '%s\n' "$version" > "$dist/VERSION"

if [ "$publish" -eq 0 ]; then
  echo "artifacts written to $dist/ (not published):"
  ls -lh "$dist"
  exit 0
fi

gh release create "$version" "$dist"/${program}_*.tar.gz "$dist/checksums.txt" \
  --target "$sha" --title "$version" --generate-notes --latest

gh release list --exclude-drafts --exclude-pre-releases --limit 100 --json tagName,publishedAt \
  --jq 'sort_by(.publishedAt) | reverse | .[3:][].tagName' |
  while read -r tag; do
    [ -n "$tag" ] || continue
    gh release delete "$tag" --cleanup-tag --yes || echo "warning: could not delete release $tag" >&2
  done
