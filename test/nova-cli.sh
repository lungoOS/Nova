#!/usr/bin/bash
set -euo pipefail
export NOVA_STYLE=pacman LC_ALL=C
nova=${1:-nova}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
"$nova" -Q >"$tmp/expected"
"$nova" list --installed >"$tmp/actual"
cmp "$tmp/expected" "$tmp/actual"
NOVA_STYLE=apt "$nova" -Qi bash | grep '^Package: bash$'
NOVA_STYLE=dnf "$nova" list bash | grep '^bash\..*@System$'
NOVA_STYLE=apt "$nova" list -q bash | grep '^bash$'
if "$nova" install --unsupported bash || "$nova" unknown-command; then
    exit 1
fi
if "$nova" aur info ../invalid || "$nova" aur build --version; then
    exit 1
fi
if [[ ${NOVA_TEST_NETWORK:-0} == 1 ]]; then
    "$nova" info hello | grep '^aur/hello '
    "$nova" search hello | grep '^aur/hello '
    "$nova" install --simulate bash >"$tmp/actual"
    "$nova" -Sp bash >"$tmp/expected"
    cmp "$tmp/expected" "$tmp/actual"
    "$nova" install hello </dev/null >"$tmp/preview" && exit 1
    grep -F 'Build with makepkg' "$tmp/preview"
fi
