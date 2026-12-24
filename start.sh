#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
export LC_ALL=C
die() { echo "Nova: $*" >&2; exit 1; }
(( EUID != 0 )) || die "Run as a regular user. Installation uses sudo."
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
key=CC2847167E5754ABCA4034A0C4314A0C1A3FDA0D
conf=/etc/pacman.conf
pm=/usr/bin/pacman
fallback=/usr/lib/nova-lungo/pacman-original
mode=${1:-check}
case "$mode" in
    check|install|rollback) ;;
    build) exec bash packaging/release.sh --test ;;
    *) die "Usage: ./start.sh [check|build|install|rollback]" ;;
esac
[[ $(uname -m) == x86_64 && -f $conf && ! -L $conf ]] || die "Expected Arch x86_64 and regular pacman.conf."
[[ ! -e $(pacman-conf DBPath)/db.lck ]] || die "Package database locked."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cat > "$tmp/block" <<'EOF'
# BEGIN LungoOS Nova
[nova]
SigLevel = PackageRequired DatabaseRequired TrustedOnly
Server = file:///var/lib/nova-lungo/current
# END LungoOS Nova
EOF

if [[ $mode == rollback ]]; then
    [[ -x $fallback ]] || die "No Nova backup."
    if "$fallback" -Qq nova-lungo >/dev/null 2>&1; then
        sudo "$fallback" -R nova-lungo
        [[ ! -L $pm && -x $pm ]] || die "Check /usr/bin/pacman before continuing."
        if grep -Fqx '# BEGIN LungoOS Nova' "$conf"; then
            sed -n '/^# BEGIN LungoOS Nova$/,/^# END LungoOS Nova$/p' "$conf" | cmp - "$tmp/block" ||
                die "Repository settings changed. Review pacman.conf manually."
            sudo sed -i '/^# BEGIN LungoOS Nova$/,/^# END LungoOS Nova$/d' "$conf"
            sudo pacman-key --delete "$key"
        fi
    else
        # First-generation Nova was packaged as pacman with an extra .1.
        version=$("$fallback" -Q pacman | cut -d' ' -f2)
        [[ $version == *.1 && $(readlink "$pm") == nova ]] || die "Unknown installation."
        version=${version%.1}
        orig=${XDG_DATA_HOME:-$HOME/.local/share}/nova-lungo/$version/pacman-$version-x86_64.pkg.tar.zst
        pacman-key --verify "$orig.sig" "$orig"
        [[ $("$fallback" -Qp "$orig") == "pacman $version" ]]
        sudo "$fallback" -U "$orig"
    fi
    exit 0
fi

if [[ -x $fallback && ( -L $pm || ! -e $pm ) ]]; then
    "$fallback" -Qq nova-lungo >/dev/null 2>&1 || die "Run ./start.sh rollback for the previous Nova build first."
    pm=$fallback
fi
[[ -x $pm ]] || die "Missing package manager."
"$pm" -T 'pacman>=7.1' 'libalpm.so=16-64' || die "Requires pacman 7.1 and libalpm 16."
export GNUPGHOME=$tmp
gpg --batch --import packaging/nova.gpg
fingerprints=$(gpg --batch --with-colons --list-keys | awk -F: '$1=="fpr"{print $10}')
[[ $fingerprints == "$key" ]] || die "Unexpected signing key."
gpgv --keyring "$PWD/packaging/nova.gpg" repo/x86_64/nova.db.sig repo/x86_64/nova.db
for file in repo/x86_64/*.pkg.tar.zst repo/x86_64/*.src.tar.gz; do
    gpgv --keyring "$PWD/packaging/nova.gpg" "$file.sig" "$file"
done
unset GNUPGHOME
echo "Signing fingerprint: $key"
[[ $mode == install ]] || exit 0
if ! grep -Fqx '# BEGIN LungoOS Nova' "$conf"; then
    if pacman-conf --repo-list | grep -Fxq nova; then die "Existing [nova] repository. Review manually."; fi
    { cat "$conf"; echo; cat "$tmp/block"; } > "$tmp/new"
    pacman-conf --config "$tmp/new" --repo-list | grep -Fxq nova
    echo "This grants the Nova signing key system-wide pacman trust and adds [nova]."
    read -rp "Trust this key and continue? [y/N] " answer
    [[ $answer == y || $answer == Y ]] || exit 1
    base=/var/lib/nova-lungo
    if [[ ! -e $base ]]; then
        sudo mkdir -m755 "$base"
        sudo chown "$UID" "$base"
    fi
    [[ ! -L $base && -O $base ]] || die "Unexpected mirror owner. Use the original account."
    bash packaging/refresh seed
    sudo pacman-key --add packaging/nova.gpg
    sudo pacman-key --lsign-key "$key"
    sudo cp -a --backup=numbered "$conf" "$conf.before-nova"
    { echo; cat "$tmp/block"; } | sudo tee -a "$conf" >/dev/null
else
    sed -n '/^# BEGIN LungoOS Nova$/,/^# END LungoOS Nova$/p' "$conf" | cmp - "$tmp/block"
fi
sudo "$pm" -Syu --needed nova/nova-lungo
[[ ! -e /usr/bin/pacman && ! -L /usr/bin/pacman && -x $fallback ]] || die "Check the Nova activation hook."
/usr/bin/nova -V
