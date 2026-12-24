# SPDX-License-Identifier: GPL-3.0-only
# Run packaging/release.sh to stage a clean source tree outside the checkout.
pkgname=nova-lungo
pkgver=7.1.0
pkgrel=3
pkgdesc='Nova package manager for LungoOS, derived from pacman'
arch=(x86_64)
url=https://github.com/lungoOS/Nova
license=('GPL-3.0-only')
depends=('pacman>=7.1' 'libalpm.so=16-64' 'libarchive.so' 'glibc' 'bash' 'coreutils' 'grep' 'git' 'gnupg' 'util-linux' 'diffutils')
makedepends=('meson' 'ninja')
install=nova.install
options=(!debug)
source=(nova.tar.gz)
sha256sums=('@SOURCE@')

build() {
    meson setup build --prefix=/usr --buildtype=release --wrap-mode=nodownload
    meson compile -C build
}

check() {
    ./build/nova -V | grep -F 'Pacman Development Team'
    local reference=/usr/bin/pacman
    if [[ -x /usr/lib/nova-lungo/pacman-original ]]; then
        reference=/usr/lib/nova-lungo/pacman-original
    fi
    "$reference" -Q > expected
    ./build/nova -Q > actual
    cmp expected actual
}

package() {
    DESTDIR="$pkgdir" meson install -C build --no-rebuild
    install -Dm644 packaging/makepkg.conf "$pkgdir/etc/makepkg.conf.d/nova-lungo.conf"
    install -Dm755 packaging/refresh "$pkgdir/usr/lib/nova-lungo/refresh"
    install -Dm644 packaging/nova.gpg "$pkgdir/usr/lib/nova-lungo/nova.gpg"
    install -Dm755 packaging/switch "$pkgdir/usr/lib/nova-lungo/switch"
    install -Dm644 packaging/guard.hook "$pkgdir/usr/share/libalpm/hooks/01-nova-guard.hook"
    install -Dm644 packaging/nova.hook "$pkgdir/usr/share/libalpm/hooks/99-nova.hook"
}
