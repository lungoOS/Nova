#!/usr/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
[[ $EUID != 0 ]]
out=$PWD/repo/x86_64
key=CC2847167E5754ABCA4034A0C4314A0C1A3FDA0D
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
if [[ -d .git || -f .git ]]; then
    git diff --quiet -- . ':!repo' || { echo "Stage source changes first." >&2; exit 1; }
    git archive --format=tar.gz "$(git write-tree)" -- . ':!repo' > "$stage/nova.tar.gz"
else
    # Rebuild from the extracted corresponding source archive.
    [[ ${1:-} == --test ]]
    bsdtar -czf "$stage/nova.tar.gz" --exclude ./repo .
fi
hash=$(sha256sum "$stage/nova.tar.gz" | cut -d' ' -f1)
sed "s/@SOURCE@/$hash/" PKGBUILD > "$stage/PKGBUILD"
cp packaging/nova.install "$stage"
cd "$stage"
export PKGDEST=$stage SRCDEST=$stage BUILDDIR=$stage PKGEXT=.pkg.tar.zst
export PACKAGER="Nova LungoOS package releases"
makepkg --check --nosign
pkg=$(basename nova-lungo-*.pkg.tar.zst)
[[ -f $pkg ]]
if [[ ${1:-} == --test ]]; then
    echo "Build and package list checks passed."
    exit 0
fi
[[ ${1:-} == --sign && -n ${GNUPGHOME:-} ]]
src=${pkg%.pkg.tar.zst}.src.tar.gz
cp nova.tar.gz "$src"
for file in "$pkg" "$src"; do
    gpg --batch -u "$key" --detach-sign "$file"
done
repo-add -s -k "$key" nova.db.tar.gz "$pkg"
for file in "$pkg" "$src" nova.db; do
    gpgv --keyring "$out/../../packaging/nova.gpg" "$file.sig" "$file"
    install -Dm644 "$file" "$out/$file"
    install -Dm644 "$file.sig" "$out/$file.sig"
done
echo "Review and commit repo/x86_64 with its corresponding source."
