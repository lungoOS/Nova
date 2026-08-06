# Nova

Nova is the native package manager for LungoOS/XungoOS, designed to manage packages, repositories, and local metadata in a secure and compatible way.
It inherits Pacman design and workflow for compatibility, while providing a clean LungoOS-native package management implementation.

## LungoOS/XungoOS package manager

Nova is intended as the official package manager for LungoOS/XungoOS, with the ability to import existing Pacman metadata and configuration during migration.
It supports native Nova configuration and repository handling while still understanding Pacman-style databases and mirror lists.

## Safe Pacman replacement

`start.sh` is a helper script that builds Nova, installs it, preserves Pacman metadata, backs up the original `pacman`, and replaces `/usr/bin/pacman` with a symlink to `/usr/bin/nova`.
This means applications invoking `pacman` will run Nova instead.

## Pacman heritage

Nova follows Pacman concepts and uses compatible package database structure where possible.
The upstream Pacman source tree is available at:

- https://gitlab.archlinux.org/pacman/pacman

## Goals

- Provide a native package manager for LungoOS/XungoOS.
- Replace `pacman` safely while preserving the installed package state.
- Reuse Pacman database metadata from `/var/lib/pacman/local` and `/var/lib/pacman/sync`.
- Preserve the original Pacman binary before switching.
- Make Nova available as both `/usr/bin/nova` and `/usr/bin/pacman` so applications using `pacman` continue to work.

## Project structure

- `lib/libalpm/` — ALPM library sources
- `src/common/` — shared helper utilities and INI parser
- `src/nova/` — `nova` frontend implementation
- `src/util/` — utility programs and test helpers
- `scripts/` — packaging and helper scripts
- `doc/` — documentation sources
- `test/` — validation and regression tests

## Build requirements

- Meson
- Ninja
- `libarchive`
- `libcurl`
- `gpgme` (optional for signature support)
- `openssl` or `nettle`

## Build and install on Arch Linux

```sh
meson setup builddir
ninja -C builddir
sudo ninja -C builddir install
```

The migration path includes:

1. Backing up the original `/usr/bin/pacman` to `/usr/bin/pacman.nova.bak`.
2. Copying installed-package metadata from `/var/lib/pacman/local` into `/var/lib/nova/local`.
3. Copying repository sync metadata from `/var/lib/pacman/sync` into `/var/lib/nova/sync`.
4. Creating a default `/etc/nova.conf`.
5. Replacing `/usr/bin/pacman` with a symlink to Nova.
6. Running `nova -Sy` to refresh the database.

> This approach keeps the original pacman binary safe and makes Nova the active package manager for all `pacman` calls.

## Usage

Run the installer as root:

```sh
sudo ./start.sh
```

To restore the original Pacman later:

```sh
sudo mv /usr/bin/pacman.nova.bak /usr/bin/pacman
```

## Notes

Nova is intended to behave like Pacman for package installation, upgrades, and removal, while preserving package metadata and providing a safe migration path.

## License

Nova is released under the GNU General Public License version 3 (GPLv3).