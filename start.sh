#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "This installer must be run as root. Use sudo ./start.sh"
  exit 1
fi

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$REPO_DIR/build"
PACMAN_CONF="${PACMAN_CONF:-/etc/pacman.conf}"
PACMAN_D_DIR="${PACMAN_D_DIR:-/etc/pacman.d}"
PACMAN_DB="${PACMAN_DB:-/var/lib/pacman}"
NOVA_CONFIG_DIR="${NOVA_CONFIG_DIR:-/etc/nova.d}"
NOVA_CONF_PATH="${NOVA_CONF_PATH:-/etc/nova.conf}"
NOVA_DB="${NOVA_DB:-/var/lib/nova}"
NOVA_CACHE_DIR="${NOVA_CACHE_DIR:-/var/cache/nova/pkg}"
NOVA_LOG_FILE="${NOVA_LOG_FILE:-/var/log/nova.log}"
NOVA_GPG_DIR="${NOVA_GPG_DIR:-$NOVA_CONFIG_DIR/gnupg}"

copy_pacman_config() {
  mkdir -p "$NOVA_CONFIG_DIR"

  if [[ -r "$PACMAN_CONF" ]]; then
    cp -a "$PACMAN_CONF" "$NOVA_CONFIG_DIR/pacman.conf"
    echo "Copied $PACMAN_CONF -> $NOVA_CONFIG_DIR/pacman.conf"

    if grep -qE '^[[:space:]]*Include[[:space:]]*=.*pacman.d' "$NOVA_CONFIG_DIR/pacman.conf" 2>/dev/null; then
      sed -i "s|/etc/pacman.d/|$NOVA_CONFIG_DIR/pacman.d/|g" "$NOVA_CONFIG_DIR/pacman.conf"
      echo "Rewrote pacman.conf Include paths to $NOVA_CONFIG_DIR/pacman.d"
    fi
  fi

  if [[ -d "$PACMAN_D_DIR" ]]; then
    mkdir -p "$NOVA_CONFIG_DIR/pacman.d"
    cp -a "$PACMAN_D_DIR/"* "$NOVA_CONFIG_DIR/pacman.d/" 2>/dev/null || true
    echo "Copied $PACMAN_D_DIR -> $NOVA_CONFIG_DIR/pacman.d"
  fi
}

copy_pacman_database() {
  mkdir -p "$NOVA_DB"
  if [[ -d "$PACMAN_DB" ]]; then
    rm -rf "$NOVA_DB/pacman"
    cp -a "$PACMAN_DB" "$NOVA_DB/pacman"
    echo "Copied $PACMAN_DB -> $NOVA_DB/pacman"
  fi
}

write_nova_conf() {
  mkdir -p "$(dirname "$NOVA_CONF_PATH")"

  cat > "$NOVA_CONF_PATH" <<EOF
[options]
RootDir = /
DBPath = $NOVA_DB/
CacheDir = $NOVA_CACHE_DIR/
LogFile = $NOVA_LOG_FILE
GPGDir = $NOVA_GPG_DIR/
HoldPkg = nova glibc
Architecture = auto
SigLevel = Never

Include = $NOVA_CONFIG_DIR/pacman.conf
EOF

  echo "Created Nova config at $NOVA_CONF_PATH"
}

copy_pacman_config
copy_pacman_database

rm -rf "$BUILD_DIR"
meson setup "$BUILD_DIR" "$REPO_DIR"
ninja -C "$BUILD_DIR"
ninja -C "$BUILD_DIR" install

mkdir -p "$NOVA_DB" "$NOVA_CACHE_DIR" "$NOVA_GPG_DIR"

write_nova_conf

nova -Sy

echo "Nova is installed and now usable as /usr/bin/nova"
echo "Nova now reuses Pacman config and mirror list from $PACMAN_CONF and $PACMAN_D_DIR."
