# Publishing Nova

1. Bump pkgrel in PKGBUILD for each new build of the same version. For a new
   version update pkgver, meson.build and nova-config.h, then reset pkgrel to 1.
2. Update the dated change notices and AUTHORS. Stage the reviewed source.
3. On Arch x86_64 with base-devel, meson, ninja and git, run
   `bash packaging/release.sh --sign` with GNUPGHOME pointing to the private
   release keyring outside the checkout. Only trusted maintainers sign releases.
4. Run `./start.sh check`, then `bash test/replacement.sh /path/to/pacman.pkg.tar.zst`
   with a signed official archive and adjacent .sig. This uses a user namespace
   and temporary root. The empty test system skips dependency resolution.
5. Commit repo/x86_64 together with the staged source to main. Keep previous
   package, source and signature pairs available. The database points only
   to the latest build. Verify the signed mirror from a fresh authenticated clone.

The public key in nova.gpg verifies packages, sources and the database.
Never commit secret keys. Key rotation needs a separately authenticated
fingerprint and a trust update on each installation.
