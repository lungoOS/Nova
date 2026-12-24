#!/usr/bin/env bash
# Run only under fakeroot. All transactions use an empty disposable root.
set -euo pipefail
export LC_ALL=C
[[ -n ${FAKEROOTKEY:-} && $(awk '/^Uid:/{print $2}' /proc/self/status) != 0 ]]
cd "$1"
root=$(mktemp -d /tmp/nova-test.XXXXXXXX)
trap 'rm -rf -- "$root"' EXIT
mkdir -p "$root"/{etc,var/lib/pacman,var/cache/pacman/pkg}
printf '[options]\nArchitecture = auto\nLocalFileSigLevel = Optional\nHoldPkg = pacman\n' > "$root/test.conf"
args=(--root "$root" --config "$root/test.conf" --dbpath "$root/var/lib/pacman"
      --logfile "$root/test.log" --cachedir "$root/var/cache/pacman/pkg" --noscriptlet)
# Only this isolated root lacks dependencies.
transaction() {
    local exe=$1 pkg=$2
    "$exe" "${args[@]}" -Udd --noconfirm "$pkg"
}
transaction /usr/bin/pacman pacman-*.pkg.tar.zst
echo '# user settings' >> "$root/etc/pacman.conf"
cp "$root/etc/pacman.conf" "$root/expected"
cp "$root/usr/bin/pacman" "$root/expected-bin"
transaction /usr/bin/pacman build/pacman-*.pkg.tar.zst
cmp "$root/expected" "$root/etc/pacman.conf"
[[ $(readlink "$root/usr/bin/pacman") == nova ]]
"$root/usr/bin/pacman" -V | grep -F 'Nova v'
"$root/usr/bin/pacman" --config "$root/test.conf" --root "$root" -Q pacman
cmp "$root/expected-bin" "$root/usr/lib/nova-lungo/pacman-original"
transaction "$root/usr/lib/nova-lungo/pacman-original" pacman-*.pkg.tar.zst
cmp "$root/expected" "$root/etc/pacman.conf"
cmp "$root/expected-bin" "$root/usr/bin/pacman"
[[ ! -e $root/usr/bin/nova ]]
echo 'Replacement and rollback passed.'
