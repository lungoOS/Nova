# Generated inputs are staged by start.sh in a private build directory.
pkgname=pacman
pkgver=@VERSION@
pkgrel=@RELEASE@.1
pkgdesc='Nova package manager for LungoOS, derived from pacman'
arch=(x86_64)
url=https://github.com/lungoOS/Nova
license=('GPL-3.0-only' 'GPL-2.0-or-later')
provides=("nova-lungo=$pkgver-$pkgrel")
options=(!strip !debug !lto !zipman !purge)
source=(pacman.pkg.tar.zst nova.tar)
noextract=(pacman.pkg.tar.zst)
sha256sums=('@HASH@' '@SOURCE@')

# Preserve distribution-specific dependencies, sonames and .pacnew handling.
while IFS= read -r line; do
    case "$line" in
        'depend = '*) depends+=("${line#* = }") ;;
        'optdepend = '*) optdepends+=("${line#* = }") ;;
        'backup = '*) backup+=("${line#* = }") ;;
        'provides = '*) provides+=("${line#* = }") ;;
    esac
done < "$startdir/metadata"

build() {
    meson setup build --prefix=/usr --buildtype=release --wrap-mode=nodownload
    meson compile -C build
}

check() {
    ./build/nova -V | grep -F 'Pacman Development Team'
    /usr/bin/pacman -Q > expected
    ./build/nova -Q > actual
    test -s expected && cmp expected actual
}

package() {
    bsdtar -xf pacman.pkg.tar.zst -C "$pkgdir" etc usr var
    install -d "$pkgdir/usr/lib/nova-lungo"
    mv "$pkgdir/usr/bin/pacman" "$pkgdir/usr/lib/nova-lungo/pacman-original"
    DESTDIR="$pkgdir" meson install -C build --no-rebuild
    ln -s nova "$pkgdir/usr/bin/pacman"
}
