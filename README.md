# Nova

Nova is an independent LungoOS/XungoOS fork of [pacman 7.1.0](https://gitlab.archlinux.org/pacman/pacman/-/tree/v7.1.0).
It contains pacman source code by Judd Vinet (2002–2006), the Pacman Development Team
(2006–2025) and other [contributors](AUTHORS). Arch Linux does not maintain this fork.

## Replace pacman on Arch Linux x86_64

Both `/usr/bin/nova` and `/usr/bin/pacman` run Nova after installation.
The local package keeps the name `pacman` and adds a .1 release suffix and
a versioned `nova-lungo` provision. This keeps backup file tracking and dependencies intact.
**A newer official pacman package will replace Nova on a normal upgrade.**
Keep security updates enabled. Review and rebuild Nova against the new release before switching again.

Use a disposable VM first. Keep a working rescue environment and system backup.
Start with a working official pacman 7.1.x with integer pkgrel, libalpm 16,
a current Arch keyring and a matching core/pacman version on an HTTPS mirror.
Install prerequisites as part of a full upgrade if needed.

```sh
sudo /usr/bin/pacman -Syu --needed base-devel meson ninja
./start.sh check
./start.sh build
./start.sh install
/usr/bin/pacman -V
```

Run the script as your regular user. Without arguments it runs only the preflight.
The check downloads and verifies the matching official archive against the local
sync database and trusted signing keys. Build creates a local package without
installing it. Install repeats the build and asks sudo to run pacman -U.
Review the transaction before confirming. Expect only a pacman upgrade.
The local package is unsigned by default. If local signatures are mandatory,
use your trusted package signing setup and install the signed build manually.
Do not weaken signature policy.

The build compares installed package lists, then tests replacement and rollback
under fakeroot in a temporary root. The test skips dependencies and scriptlets
only inside the empty test root. It cannot test your system hooks or power loss.
The installer uses the existing pacman configuration, database, keyring, hooks
and cache. It never imports a separate Nova database. If an earlier installer
changed package state separately, reconcile it before switching.

## Rollback

Keep the original signed archive and its .sig in
`$XDG_DATA_HOME/nova-lungo/<version>/` (default `~/.local/share/nova-lungo/<version>/`).
Use the same account and data directory as during installation.

```sh
./start.sh rollback
/usr/bin/pacman -V
```

Rollback uses `/usr/lib/nova-lungo/pacman-original` to reinstall the verified
official package. It does not undo unrelated package transactions.
If Nova fails, the original CLI is available at that path while the local package
is installed. It still needs working system libraries and a readable database.

## Source and licensing

The supported Meson target builds the Nova CLI against the system libalpm.
The package includes the original Arch tools, libraries and configuration from
the signed archive. The legacy library, scripts, documentation, translations and
experimental AUR helper in this repository are not built. Missing repository
targets fail normally. Review AUR recipes separately.

Nova is distributed under [GPLv3](LICENSE). Inherited pacman source retains its
[GPLv2 or later](COPYING) notices and other per-file terms. See [AUTHORS](AUTHORS)
and [TRANSLATORS](TRANSLATORS). This workflow builds locally. Before distributing
binaries, provide corresponding source for the exact build, including the matching
[Arch packaging sources](https://gitlab.archlinux.org/archlinux/packaging/packages/pacman)
and upstream sources for bundled tools and libraries.
