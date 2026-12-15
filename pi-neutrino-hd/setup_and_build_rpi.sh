#!/usr/bin/env bash
# ==============================================================================
# Commando 3.14 (Neutrino-HD) - Clean Ubuntu Setup & Build Script (Pi 4 / Pi 5)
# Website: https://ukcvs.org
# Repo:    https://github.com/UkCvs/commando/tree/commando-3.14
# ==============================================================================
set -euo pipefail

TARGET="${1:-pi4}"
WORKDIR="${WORKDIR:-$HOME/ukcvs-build}"
COMMANDO_DIR="$WORKDIR/commando"
BUILD_ENV_DIR="$WORKDIR/build-environment"

case "$TARGET" in
  pi4|raspberrypi4-64)
    MACHINES=("raspberrypi4-64")
    ;;
  pi5|raspberrypi5)
    MACHINES=("raspberrypi5")
    ;;
  both|all)
    MACHINES=("raspberrypi4-64" "raspberrypi5")
    ;;
  *)
    echo "Usage: $0 [pi4|pi5|both]"
    exit 1
    ;;
esac

echo "=== [1/7] Installing Ubuntu build prerequisites ==="
sudo apt-get update
sudo apt-get install -y \
  gawk wget git diffstat unzip texinfo \
  gcc g++ build-essential chrpath socat cpio \
  python3 python3-pip python3-pexpect xz-utils debianutils \
  iputils-ping python3-git python3-jinja2 python3-subunit \
  zstd lz4 file locales libacl1 curl luajit \
  gcc-multilib g++-multilib libc6-dev-i386

if ! locale -a | grep -qi "en_US.utf8"; then
  sudo locale-gen en_US.UTF-8
fi
export LANG="${LANG:-en_US.UTF-8}"
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

mkdir -p "$WORKDIR"

echo "=== [2/7] Checking out Commando 3.14 (Pi Neutrino-HD layer) ==="
if [ ! -d "$COMMANDO_DIR/.git" ]; then
  git clone -b commando-3.14 https://github.com/UkCvs/commando.git "$COMMANDO_DIR"
else
  git -C "$COMMANDO_DIR" fetch origin commando-3.14
  git -C "$COMMANDO_DIR" checkout commando-3.14
  git -C "$COMMANDO_DIR" pull --ff-only origin commando-3.14 || true
fi

echo "=== [3/7] Checking out tuxbox-neutrino build-environment ==="
if [ ! -d "$BUILD_ENV_DIR/.git" ]; then
  git clone --recurse-submodules https://github.com/tuxbox-neutrino/build-environment.git "$BUILD_ENV_DIR"
fi

echo "=== [4/7] Checking out meta-raspberrypi (kirkstone) ==="
if [ ! -d "$BUILD_ENV_DIR/meta-raspberrypi/.git" ]; then
  git clone -b kirkstone https://github.com/agherzan/meta-raspberrypi.git "$BUILD_ENV_DIR/meta-raspberrypi"
fi

cd "$BUILD_ENV_DIR"

echo "=== [5/7] Running host check & submodule sync ==="
make check
make update

echo "=== [6/7] Installing Commando 3.14 meta-local layer ==="
rm -rf "$BUILD_ENV_DIR/meta-local"
cp -a "$COMMANDO_DIR/pi-neutrino-hd/yocto-meta-local" "$BUILD_ENV_DIR/meta-local"

mkdir -p "$BUILD_ENV_DIR/builds/conf"

BBLAYERS_USER="$BUILD_ENV_DIR/builds/conf/bblayers.conf.user.inc"
touch "$BBLAYERS_USER"
if ! grep -q "meta-raspberrypi" "$BBLAYERS_USER"; then
  echo "BBLAYERS += \"$BUILD_ENV_DIR/meta-raspberrypi\"" >> "$BBLAYERS_USER"
fi
if ! grep -q "meta-local" "$BBLAYERS_USER"; then
  echo "BBLAYERS += \"$BUILD_ENV_DIR/meta-local\"" >> "$BBLAYERS_USER"
fi

for M in "${MACHINES[@]}"; do
  echo "=== [7/7] Configuring and building image for $M ==="
  make config MACHINE="$M" MACHINEBUILD="$M" || true

  LOCAL_CONF="$BUILD_ENV_DIR/builds/conf/local.conf"
  if [ -f "$LOCAL_CONF" ] && ! grep -q "UKCVS COMMANDO 3.14 RPI CONFIG" "$LOCAL_CONF"; then
    {
      echo ""
      echo "# === UKCVS COMMANDO 3.14 RPI CONFIG ==="
      cat "$BUILD_ENV_DIR/meta-local/local.conf.rpi.inc"
    } >> "$LOCAL_CONF"
  fi

  make image MACHINE="$M" MACHINEBUILD="$M"

  echo ""
  echo "Build complete for $M! Flashable SD card image(s):"
  ls -lh "$BUILD_ENV_DIR/builds/$M/tmp/deploy/images/$M/"*.wic.bz2 2>/dev/null || true
done
