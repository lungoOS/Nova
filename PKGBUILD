# SPDX-License-Identifier: GPL-3.0-only
# Run packaging/release.sh to stage a clean source tree outside the checkout.
pkgname=nova-lungo
pkgver=7.1.0
pkgrel=4
pkgdesc='Nova package manager for LungoOS, derived from pacman'
arch=(x86_64)
url=https://github.com/lungoOS/Nova
license=('GPL-3.0-only')
depends=('pacman>=7.1' 'libalpm.so=16-64' 'libarchive.so' 'glibc' 'bash' 'coreutils' 'grep' 'git' 'gnupg' 'util-linux' 'diffutils' 'curl' 'json-c')
makedepends=('meson' 'ninja')
optdepends=('base-devel: AUR builds' 'sudo: AUR installation')
backup=('etc/nova.conf')
install=nova.install
options=(!debug)
source=(nova.tar.gz)
sha256sums=('@SOURCE@')

build() {
    meson setup build --prefix=/usr --buildtype=release --wrap-mode=nodownload
    meson compile -C build
}

check() {
    export NOVA_STYLE=pacman
    ./build/nova -V | grep -F 'Pacman Development Team'
    local reference=/usr/lib/nova-lungo/pacman-original
    [[ -x $reference ]] || reference=/usr/bin/pacman
    "$reference" -Q > expected
    ./build/nova -Q > actual
    cmp expected actual
    bash test/nova-cli.sh ./build/nova
}

package() {
    DESTDIR="$pkgdir" meson install -C build --no-rebuild
    install -Dm644 packaging/nova.conf "$pkgdir/etc/nova.conf"
    install -Dm644 packaging/makepkg.conf "$pkgdir/etc/makepkg.conf.d/nova-lungo.conf"
    install -Dm755 packaging/refresh "$pkgdir/usr/lib/nova-lungo/refresh"
    install -Dm644 packaging/nova.gpg "$pkgdir/usr/lib/nova-lungo/nova.gpg"
    install -Dm755 packaging/switch "$pkgdir/usr/lib/nova-lungo/switch"
    install -Dm644 packaging/guard.hook "$pkgdir/usr/share/libalpm/hooks/01-nova-guard.hook"
    install -Dm644 packaging/nova.hook "$pkgdir/usr/share/libalpm/hooks/99-nova.hook"
}
