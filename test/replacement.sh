#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Run as an ordinary Arch user. Argument: official pacman archive with .sig.
set -euo pipefail
export LC_ALL=C
if [[ $EUID != 0 ]]; then
    pacman-key --verify "$1.sig" "$1"
    exec unshare -Ur bash "$0" "$1"
fi
[[ $(awk 'NR==1 {print $2}' /proc/self/uid_map) != 0 ]] || exit 1
archive=$(realpath "$1")
cd "$(dirname "$0")/.."
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
mkdir -p "$root"/{etc,tmp,dev,usr/bin,usr/lib,var/lib/pacman,var/cache/pacman/pkg,keys}
ln -s usr/bin "$root/bin"
ln -s usr/lib "$root/lib"
ln -s usr/lib "$root/lib64"
touch "$root/dev/null"
for name in bash mv cp rm mktemp ln install grep readlink; do
    cp -L "/usr/bin/$name" "$root/usr/bin/"
done
ln -s bash "$root/bin/sh"
pm=/usr/bin/pacman
if [[ -x /usr/lib/nova-lungo/pacman-original ]]; then pm=/usr/lib/nova-lungo/pacman-original; fi
latest=$(ls -v repo/x86_64/*.pkg.tar.zst | tail -1)
gpgv --keyring "$PWD/packaging/nova.gpg" "$latest.sig" "$latest"
bsdtar -xOf "$latest" usr/bin/nova > "$root/test-nova"
chmod 755 "$root/test-nova"
ldd "$root"/usr/bin/* "$pm" "$root/test-nova" | awk '$3 ~ /^\// {print $3} $1 ~ /^\// && $2 ~ /^\(/ {print $1}' |
    sort -u | while read -r lib; do cp -L "$lib" "$root/usr/lib/"; done
chmod 700 "$root/keys"
export GNUPGHOME=$root/keys
gpg --batch --no-default-keyring --keyring "$root/keys/pubring.gpg" --import packaging/nova.gpg
echo CC2847167E5754ABCA4034A0C4314A0C1A3FDA0D:6: | gpg --import-ownertrust
gpg --check-trustdb
cat > "$root/test.conf" <<EOF
[options]
Architecture = auto
LocalFileSigLevel = Optional
[nova]
SigLevel = Required TrustedOnly
Server = file://$PWD/repo/x86_64
EOF
args=(--root "$root" --config "$root/test.conf" --dbpath "$root/var/lib/pacman"
      --logfile "$root/test.log" --cachedir "$root/var/cache/pacman/pkg"
      --gpgdir "$root/keys" --noconfirm)
# The temporary root lacks the rest of the distribution.
cp "$archive" "$root/original.pkg.tar.zst"
rm -f "$root"/usr/lib/libalpm.so*
"$pm" "${args[@]}" -Udd "$root/original.pkg.tar.zst"
echo '# user settings' >> "$root/etc/pacman.conf"
cp "$root/etc/pacman.conf" "$root/expected"
cp "$root/usr/bin/pacman" "$root/expected-bin"
"$pm" "${args[@]}" -Syudd nova-lungo
check_nova() {
    cmp "$root/expected" "$root/etc/pacman.conf"
    [[ $(readlink "$root/usr/bin/pacman") == nova ]]
    (unset PACMAN; source "$root/etc/makepkg.conf.d/nova-lungo.conf"; [[ $PACMAN == /usr/bin/nova ]])
    "$root/usr/bin/nova" -V | grep -F 'Nova v'
    cmp "$root/expected-bin" "$root/usr/lib/nova-lungo/pacman-original"
}
check_nova
# Simulate 7.1.0-3 without the compatibility link.
rm "$root/usr/bin/pacman"
localdb=$root/var/lib/pacman/local
dir=$(echo "$localdb"/nova-lungo-*)
sed -i '/^%VERSION%$/{n;s/.*/1.0-1/;}' "$dir/desc"
mv "$dir" "$localdb/nova-lungo-1.0-1"
"$root/usr/bin/nova" "${args[@]}" -Syudd
[[ ! -e $localdb/nova-lungo-1.0-1 ]]
check_nova
"$root/usr/bin/nova" "${args[@]}" -Udd "$root/original.pkg.tar.zst"
check_nova
mv "$root/usr/lib/nova-lungo/pacman-original" "$root/hidden"
if "$root/usr/bin/nova" "${args[@]}" -Rdd nova-lungo; then
    echo "Removal guard failed" >&2
    exit 1
fi
mv "$root/hidden" "$root/usr/lib/nova-lungo/pacman-original"
"$root/usr/lib/nova-lungo/pacman-original" "${args[@]}" -Rdd nova-lungo
cmp "$root/expected" "$root/etc/pacman.conf"
cmp "$root/expected-bin" "$root/usr/bin/pacman"
[[ ! -e $root/usr/bin/nova && ! -e $root/etc/makepkg.conf.d/nova-lungo.conf ]]
echo 'Signed upgrade, pacman reinstallation and rollback passed.'
