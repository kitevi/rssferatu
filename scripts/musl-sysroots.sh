#!/usr/bin/env bash
# Prepare Linux musl sysroots for static amd64/arm64 release builds.
set -euo pipefail

root=${1:-${MUSL_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/rssferatu/musl}}

have_arch() {
  local arch=$1 libdir=$2
  local dir="$root/$arch/usr/lib/$libdir"
  [ -f "$dir/crt1.o" ] && [ -f "$dir/libc.a" ] && [ -f "$dir/libgcc.a" ] && [ -f "$dir/crtbeginT.o" ]
}

if have_arch linux_amd64 x86_64-linux-musl && have_arch linux_arm64 aarch64-linux-musl; then
  exit 0
fi

if ! command -v docker >/dev/null 2>&1; then
  echo "error: docker is required to fetch the musl sysroots into $root" >&2
  exit 1
fi

mkdir -p "$root"
uid=$(id -u)
gid=$(id -g)

echo "fetching musl sysroots into $root (using ubuntu:24.04 in docker)..."
docker run --rm -i -v "$root:/out" ubuntu:24.04 bash -s -- "$uid" "$gid" <<'CONTAINER'
set -euo pipefail
uid=$1
gid=$2

apt-get update -qq
apt-get install -y -qq musl-dev libgcc-13-dev >/dev/null

# The main Ubuntu archive is amd64; arm64 packages come from ubuntu-ports.
sed -i '/^Signed-By:/i Architectures: amd64' /etc/apt/sources.list.d/ubuntu.sources
cat >/etc/apt/sources.list.d/ports.sources <<'SOURCES'
Types: deb
URIs: http://ports.ubuntu.com/ubuntu-ports
Suites: noble noble-updates
Components: main universe
Architectures: arm64
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
SOURCES
dpkg --add-architecture arm64
apt-get update -qq
cd /tmp
apt-get download musl:arm64 musl-dev:arm64 libgcc-13-dev:arm64

arm=/tmp/arm64
mkdir -p "$arm"
for deb in /tmp/musl_*_arm64.deb /tmp/musl-dev_*_arm64.deb /tmp/libgcc-13-dev_*_arm64.deb; do
  dpkg-deb -x "$deb" "$arm"
done

rm -rf /out/linux_amd64 /out/linux_arm64
mkdir -p /out/linux_amd64/usr/lib /out/linux_arm64/usr/lib
cp -a /usr/lib/x86_64-linux-musl /out/linux_amd64/usr/lib/
cp -a "$arm/usr/lib/aarch64-linux-musl" /out/linux_arm64/usr/lib/

# Put the compiler runtime objects beside musl so ld.lld finds them via -B/-L.
for file in crtbeginT.o crtend.o libgcc.a libgcc_eh.a; do
  cp "/usr/lib/gcc/x86_64-linux-gnu/13/$file" "/out/linux_amd64/usr/lib/x86_64-linux-musl/$file"
  cp "$arm/usr/lib/gcc/aarch64-linux-gnu/13/$file" "/out/linux_arm64/usr/lib/aarch64-linux-musl/$file"
done

chown -R "$uid:$gid" /out/linux_amd64 /out/linux_arm64
CONTAINER
