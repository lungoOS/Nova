# Nova

Nova is a pacman fork for LungoOS/XungoOS. By default both `nova` and `pacman` run Nova.
The Arch package `pacman` still supplies libalpm, makepkg, the keyring tools
and a recovery executable. Arch Linux does not maintain or endorse Nova.

Based on [pacman v7.1.0](https://gitlab.archlinux.org/pacman/pacman/-/tree/v7.1.0).
Copyright © 2002–2006 Judd Vinet and © 2006–2025 Pacman Development Team.
See [AUTHORS](AUTHORS) for the upstream history and dated modifications,
and [TRANSLATORS](TRANSLATORS) for translation credits.

## Install on Arch Linux x86_64

Use a VM first and keep a rescue environment. Requires a working official
pacman 7.1 with libalpm 16, an initialized pacman keyring and sudo.
If you installed the older Nova build packaged as pacman, first run
`./start.sh rollback` as the same user who installed it.

```sh
git clone https://github.com/lungoOS/Nova.git
cd Nova
./start.sh check
./start.sh install
pacman -V
```

Check the signing key fingerprint independently before granting trust.
The installer locally signs this key in pacman's **system-wide** keyring.
That trust extends to packages outside the Nova repository.

```text
CC28 4716 7E57 54AB CA40  34A0 C431 4A0C 1A3F DA0D
```

The installer backs up /etc/pacman.conf as /etc/pacman.conf.before-nova,
appends a [nova] repository with required database and package signatures,
and requests a full system upgrade with nova-lungo. If interrupted after
configuration, rerun install. If you cancel before installation, remove
the marked configuration block and use `sudo pacman-key --delete` with
the fingerprint above (without spaces) to withdraw trust.

## Git access and updates

The signed package database lives in a local mirror at
`/var/lib/nova-lungo/current`. Install seeds it from this checkout.
Before a normal system database refresh, Nova fetches main over HTTPS as
the original installing user. That account needs noninteractive Git read
access to this repository. For a private repository, configure a credential
helper on Arch with read-only access. Never put tokens in pacman.conf.
Test as the installer with `GIT_TERMINAL_PROMPT=0 git ls-remote https://github.com/lungoOS/Nova.git HEAD`.
If Git is unavailable, Nova warns and keeps the last signed mirror. A local
mirror cannot supply a release it has never fetched. Run
`/usr/lib/nova-lungo/refresh` as the installing user to retry manually.
Rollback leaves this local cache in place. The mirror contains a private
Git object cache and world-readable signed package files.


```sh
sudo nova -Syu
```

The same works via `sudo pacman -Syu`. New **signed package releases** are
installed during a full upgrade. Pushing a source commit alone does not publish
a release. No background job runs. A new libalpm ABI needs a compatible Nova
release. Never force past the dependency check. Roll back first if necessary.

After an Arch pacman upgrade the ALPM hook saves the new executable in
`/usr/lib/nova-lungo/pacman-original` and atomically switches /usr/bin/pacman
back to Nova. Pacman still owns that path, so file integrity tools such as
`pacman -Qkk pacman` can report a changed file type. A skipped or failed hook
can leave the Arch executable active. Check `pacman -V` and the hook output.
After fixing the failure run `sudo /usr/lib/nova-lungo/switch activate`.
Nova uses the existing pacman.conf, database, keys, hooks and cache.

## Commands and output

These commands are included starting with `nova-lungo 7.1.0-4`.
The makepkg drop-in still defaults `PACMAN` to `/usr/bin/nova`.
Native pacman flags still work.
All commands use Arch packages and libalpm, including the `[nova]` repository.

| Command | Native equivalent |
|---|---|
| `nova install NAME`, `nova reinstall NAME` | `-S` |
| `nova remove NAME`, `nova erase NAME` | `-R` |
| `nova search TERM`, `nova show NAME`, `nova info NAME` | `-Ss`, `-Si`, `-Si` |
| `nova list [--installed]`, `nova list --upgradable`, `nova check-update` | `-Q`, `-Qu`, `-Qu` |
| `nova download NAME`, `nova clean` | `-Sw`, `-Sc` |
| `nova update`, `nova makecache`, `apt update` | `-Sy` (refresh only) |
| `nova upgrade`, `nova full-upgrade`, `dnf update` | `-Syu` |

Use `sudo` for system changes. Always run a full upgrade before installing
repository packages after `-Sy`; Arch does not support partial upgrades.
Word commands accept `-y`/`--yes`/`--assumeyes` for `--noconfirm`. For
`install` and `remove`, `-s`/`--simulate` prints targets. Use native syntax
for advanced flags. This is a subset of apt/dnf commands, with Arch semantics.

Edit `/etc/nova.conf`:

```ini
Style = pacman
AUR = yes
Pacman = yes
Apt = no
Dnf = no
```

Choose `pacman`, `apt` or `dnf` for lists, searches, package details, downloads and
transaction summaries. `NOVA_STYLE=dnf nova list bash` overrides one invocation.
Starting with `7.1.0-5`, APT displays requested packages and dependencies in
separate columns and DNF shows package details in a table. Both styles also
apply to downloads and cached installations.
Quiet package names and `--print` remain suitable for scripts.
Apply command name changes with `sudo /usr/lib/nova-lungo/switch activate`.
`Pacman = no` restores Arch's executable. Optional `apt` and `dnf` links in
`/usr/local/bin` skip existing commands. Make sure that directory is on PATH.

## Built-in AUR

Nova queries the AUR RPC directly. No separate AUR manager is required.
Install `base-devel` and `sudo` for builds. Example:

```sh
nova search hello
nova info hello
nova install hello              # also: nova -S hello
nova aur build hello            # build only, print the archive path
sudo nova install bash hello    # repository packages first, then AUR
```

With `AUR = yes`, a single plain search term of at least two characters also
queries AUR. Exact information and ordinary `-S` installs (optionally
`--needed`) prefer configured repositories, groups and providers. Use
`aur/NAME` to select AUR explicitly or `nova aur info|build|install NAME`
to bypass automatic resolution. `AUR = no` disables automatic lookups.
Simulations, unattended installs, custom roots and system upgrades do not
automatically install AUR packages. Upgrade an AUR package by installing it again.

Nova shows the recipe and its private `/tmp/nova-*/recipe` directory before
building. Review **all** files: AUR code runs with your account's permissions.
Under sudo, Nova switches to the original user for builds. `makepkg` can install
repository dependencies; install AUR-only dependencies separately first.
Nova checks the built package name and invokes `sudo nova -U` for installation.
Each AUR package is a separate transaction. Earlier installations remain if a
later build fails. Temporary recipes and archives remain for inspection.
Set `NOVA_TEST_NETWORK=1` when running `bash test/nova-cli.sh ./build/nova`
to exercise live lookup and cancellation without installing anything.

## Rollback

```sh
./start.sh rollback
/usr/bin/pacman -V
```

This removes nova-lungo, restores the most recently saved Arch executable,
removes the installer-managed repository block and withdraws trust in its key.
If the backup is missing, removal stops. Restore the official package from
a trusted rescue environment before retrying. Other upgrades remain installed.

## Source and redistribution

Nova is distributed under [GPLv3](LICENSE), without warranty. The inherited
source retains [GPLv2 or later](COPYING) notices and other per-file terms.
The CLI is built from src/nova and src/common against system libalpm.
The inherited library, utilities, translations and historical build instructions
are not part of the binary package.

[Signed packages and their corresponding source archives](repo/x86_64)
are published together. Match the filename before the .pkg.tar.zst and
.src.tar.gz suffixes. The source includes the build and installation scripts.
To rebuild, extract the source archive in a clean directory, install base-devel,
meson and ninja, then run `./start.sh build` as a regular user.
For release and test instructions see [packaging](packaging/README.md).
