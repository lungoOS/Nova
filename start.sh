#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
export LC_ALL=C
die() { echo "Nova: $*" >&2; exit 1; }
(( EUID != 0 )) || die "Run as a regular user. Only installation uses sudo."
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
pm=/usr/bin/pacman
fallback=/usr/lib/nova-lungo/pacman-original
mode=${1:-check}
case "$mode" in
    check|build|install|rollback) ;;
    *) die "Usage: ./start.sh [check|build|install|rollback]" ;;
esac
[[ $(uname -m) == x86_64 ]] || die "Requires Arch x86_64 with pacman."
if [[ $mode == rollback ]]; then
    [[ -x $fallback && $("$fallback" -Qqo "$fallback") == pacman ]] || die "No Nova installation."
    pm=$fallback
    version=$("$pm" -Q pacman | cut -d' ' -f2)
    [[ $version == *.1 && $(readlink /usr/bin/pacman) == nova ]] || die "Unexpected installation."
    version=${version%.1}
else
    [[ ! -L $pm && $("$pm" -Qqo "$pm") == pacman ]] || die "Expected the original /usr/bin/pacman."
    version=$("$pm" -Q pacman | cut -d' ' -f2)
fi
[[ $version =~ ^7\.1\.[0-9a-zA-Z.]+-[0-9]+$ ]] || die "Unsupported version: $version"
[[ ! -e $(pacman-conf DBPath)/db.lck ]] || die "Package database locked."
cache=${XDG_DATA_HOME:-$HOME/.local/share}/nova-lungo/$version
[[ $cache == /* ]] || die "Expected absolute cache path."
mkdir -p -m 700 "$cache"
original=$cache/pacman-$version-x86_64.pkg.tar.zst
verify() {
    pacman-key --verify "$original.sig" "$original" || die "Untrusted pacman package."
    [[ $("$pm" -Qp "$original") == "pacman $version" ]] || die "Wrong rollback package."
}
if [[ $mode == rollback ]]; then
    verify
    exec sudo "$pm" -U "$original"
fi
for tool in meson ninja makepkg gcc pkg-config fakeroot bsdtar curl; do
    command -v "$tool" >/dev/null || die "Missing $tool"
done
pkg-config --exists 'libalpm >= 16' 'libalpm < 17' libarchive || die "Requires libalpm 16 and libarchive."
info=$("$pm" -Sp --print-format '%v %h %g %l' core/pacman)
[[ $info != *$'\n'* ]] || die "Unexpected dependency changes."
read -r remote hash sig url <<< "$info"
[[ $remote == "$version" && $hash =~ ^[a-f0-9]{64}$ && $url == https://* ]] ||
    die "Expected matching core/pacman and HTTPS mirror. Check your full system upgrade."
tmp=$(mktemp -d /tmp/nova.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
if [[ ! -f $original ]]; then
    curl -fLSs --proto '=https' "$url" -o "$tmp/original"
    echo "$hash  $tmp/original" | sha256sum -c -
    printf '%s' "$sig" | base64 -d > "$tmp/original.sig"
    pacman-key --verify "$tmp/original.sig" "$tmp/original"
    install -m644 "$tmp/original" "$original"
    install -m644 "$tmp/original.sig" "$original.sig"
fi
echo "$hash  $original" | sha256sum -c -
verify
echo "Rollback package: $original"
[[ $mode != check ]] || exit 0
cp "$original" "$tmp/pacman.pkg.tar.zst"
bsdtar -xOf "$tmp/pacman.pkg.tar.zst" .PKGINFO > "$tmp/metadata"
grep -Fxq 'provides = libalpm.so=16-64' "$tmp/metadata" || die "Unsupported ABI."
bsdtar -tf "$tmp/pacman.pkg.tar.zst" > "$tmp/files"
if grep -Ev '^(etc/|usr/|var/|\.(PKGINFO|BUILDINFO|MTREE)$)' "$tmp/files"; then
    die "Unexpected package layout."
fi
bsdtar -cf "$tmp/nova.tar" meson.build nova-config.h src/common src/nova AUTHORS COPYING LICENSE TRANSLATORS
source_hash=$(sha256sum "$tmp/nova.tar" | cut -d' ' -f1)
sed -e "s/@VERSION@/${version%-*}/" -e "s/@RELEASE@/${version##*-}/" \
    -e "s/@HASH@/$hash/" -e "s/@SOURCE@/$source_hash/" PKGBUILD > "$tmp/PKGBUILD"
script=$PWD/test/replacement.sh
cd "$tmp"
export PKGDEST=$tmp SRCDEST=$tmp BUILDDIR=$tmp PKGEXT=.pkg.tar.zst
makepkg --check
pkg=$tmp/pacman-$version.1-x86_64.pkg.tar.zst
[[ $("$pm" -Qp "$pkg") == "pacman $version.1" ]] || die "Unexpected build output."
mkdir -p "$tmp/trial/build"
ln "$tmp/pacman.pkg.tar.zst" "$tmp/trial/${original##*/}"
ln "$pkg" "$tmp/trial/build/${pkg##*/}"
fakeroot bash "$script" "$tmp/trial"
if [[ $mode == build ]]; then
    mkdir -p "$cache/build"
    install -m644 "$pkg" "$cache/build/"
    echo "Built $cache/build/${pkg##*/}"
else
    [[ $("$pm" -Q pacman) == "pacman $version" ]] || die "pacman changed during build."
    verify
    sudo "$pm" -U "$pkg"
    /usr/bin/nova -Q pacman
    /usr/bin/nova -V
fi
