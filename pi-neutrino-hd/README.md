# Commando 3.14 — Raspberry Pi 4 & Pi 5 Neutrino-HD

Official UKCVS Community Project: **https://ukcvs.org**  
Source Branch: **https://github.com/UkCvs/commando/tree/commando-3.14**

This branch (`commando-3.14`) keeps the original Commando 16.0 tree untouched while providing the **Raspberry Pi 4 / Pi 5 Neutrino-HD** Yocto build layer and Commando customizations under `pi-neutrino-hd/`.

---

## What's Included

- **Boot Experience**: Native `1280x720` HD Commando 16.0 splash screen (`start.jpg`) synced with classic `gun.mp3` + `commando.mp3` boot audio and quiet fullscreen boot (no console text behind Neutrino).
- **Commando Look & Feel**: Ported Commando menu headers (`.head`), `CommandoSky` / `CommandoSkyHD` / `VirginMedia` themes, English `sysinfo.cfg`, and `/etc/image-version`.
- **Raspberry Pi Video & Audio**: `libstb-hal` GStreamer `playbin` + DispmanX YUV420 sink (`raspi_dispmanx_sink.inc`), `avdec_h264` software decode stability, and solid black DispmanX masking layer.
- **IPTV / WebTV Ready**: `zapit` patched to boot cleanly without a hardware DVB tuner, plus `openvpn`, `glib-networking`, and `ca-certificates` included in the image.
- **SSH Access Out of the Box**: Fixed first-boot OpenSSH keygen with default credentials `root` / `tuxbox`.
- **Privacy Clean**: Zero personal LAN IPs, IPTV M3U playlists, or VPN credentials are included.

---

## Numpty's Guide: Clean Ubuntu Build (Pi 4 & Pi 5)

Follow either the **1-Command Automated Script** below (easiest), or the **Step-by-Step Manual Guide** if you want to run each step yourself.

### Host Requirements

- **OS**: Clean **Ubuntu 22.04 LTS** (or Ubuntu 20.04 LTS / Windows WSL2 `Ubuntu-22.04`)
- **Disk Space**: At least **80 GB** free (100 GB+ recommended if building both Pi 4 and Pi 5)
- **RAM**: **8 GB+** (16 GB recommended, or add an 8 GB swapfile on smaller VMs)
- **Note for Windows WSL2**: Do **not** build inside `/mnt/c/...` — always build inside your Linux home directory (`~/...`), otherwise Yocto builds will fail or run very slowly.

---

### Option A: Fully Automated Setup & Build Script (Recommended)

On a fresh Ubuntu install, run:

```bash
curl -fsSL https://raw.githubusercontent.com/UkCvs/commando/commando-3.14/pi-neutrino-hd/setup_and_build_rpi.sh -o setup_and_build_rpi.sh
chmod +x setup_and_build_rpi.sh

# Build for Raspberry Pi 4 (64-bit):
./setup_and_build_rpi.sh pi4

# Or build for Raspberry Pi 5:
./setup_and_build_rpi.sh pi5

# Or build both Pi 4 and Pi 5:
./setup_and_build_rpi.sh both
```

The script installs all Ubuntu packages, configures `en_US.UTF-8` locales, clones `commando` (`commando-3.14`), `build-environment`, and `meta-raspberrypi` (`kirkstone`), installs `meta-local` and `local.conf.rpi.inc`, and runs the full Yocto image build.

---

### Option B: Step-by-Step Manual Guide

#### 1. Install All Required Ubuntu Packages (Single Command)

```bash
sudo apt-get update && sudo apt-get install -y \
  gawk wget git diffstat unzip texinfo \
  gcc g++ build-essential chrpath socat cpio \
  python3 python3-pip python3-pexpect xz-utils debianutils \
  iputils-ping python3-git python3-jinja2 python3-subunit \
  zstd lz4 file locales libacl1 curl luajit \
  gcc-multilib g++-multilib libc6-dev-i386
```

Ensure `en_US.UTF-8` locale is generated (required by Yocto):

```bash
sudo locale-gen en_US.UTF-8
export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8
```

#### 2. Check Out the Repositories

```bash
mkdir -p ~/ukcvs-build && cd ~/ukcvs-build

# 1) Commando 3.14 (contains the Pi Neutrino-HD meta-local layer & patches)
git clone -b commando-3.14 https://github.com/UkCvs/commando.git

# 2) Tuxbox-OS Yocto build environment
git clone --recurse-submodules https://github.com/tuxbox-neutrino/build-environment.git

# 3) Raspberry Pi BSP layer (kirkstone branch)
git clone -b kirkstone https://github.com/agherzan/meta-raspberrypi.git build-environment/meta-raspberrypi
```

#### 3. Check Host Tools & Sync Submodules

```bash
cd ~/ukcvs-build/build-environment
make check
make update
```

#### 4. Install the Commando 3.14 `meta-local` Layer

```bash
rm -rf ~/ukcvs-build/build-environment/meta-local
cp -a ~/ukcvs-build/commando/pi-neutrino-hd/yocto-meta-local ~/ukcvs-build/build-environment/meta-local

mkdir -p ~/ukcvs-build/build-environment/builds/conf
cat <<EOF > ~/ukcvs-build/build-environment/builds/conf/bblayers.conf.user.inc
BBLAYERS += "$HOME/ukcvs-build/build-environment/meta-raspberrypi"
BBLAYERS += "$HOME/ukcvs-build/build-environment/meta-local"
EOF
```

#### 5. Configure & Build for Raspberry Pi 4 or Pi 5

For **Raspberry Pi 4 (64-bit)**:

```bash
cd ~/ukcvs-build/build-environment
make config MACHINE=raspberrypi4-64 MACHINEBUILD=raspberrypi4-64
cat meta-local/local.conf.rpi.inc >> builds/conf/local.conf
make image MACHINE=raspberrypi4-64 MACHINEBUILD=raspberrypi4-64
```

For **Raspberry Pi 5**:

```bash
cd ~/ukcvs-build/build-environment
make config MACHINE=raspberrypi5 MACHINEBUILD=raspberrypi5
# (If you haven't appended local.conf.rpi.inc yet:)
cat meta-local/local.conf.rpi.inc >> builds/conf/local.conf
make image MACHINE=raspberrypi5 MACHINEBUILD=raspberrypi5
```

> **Tip**: The very first build downloads and compiles the full cross-toolchain and Linux kernel, so it takes 1–3 hours depending on CPU/internet speed. Subsequent builds use `sstate-cache` and finish in minutes.

---

## Flashing the SD Card Image

When the build completes, your flashable `.wic.bz2` image is located at:

- **Pi 4**: `~/ukcvs-build/build-environment/builds/raspberrypi4-64/tmp/deploy/images/raspberrypi4-64/*.wic.bz2`
- **Pi 5**: `~/ukcvs-build/build-environment/builds/raspberrypi5/tmp/deploy/images/raspberrypi5/*.wic.bz2`

You can flash the `.wic.bz2` file directly (without decompressing) using **Raspberry Pi Imager** (*Use custom*) or **Balena Etcher**, or from Linux:

```bash
bzcat <image>.wic.bz2 | sudo dd of=/dev/sdX bs=4M status=progress conv=fsync
```

### Default Login

- **SSH**: `root` / `tuxbox`
- **yWeb Web UI**: `http://<pi-ip>/`

---

## Repository Structure (`pi-neutrino-hd/`)

- `setup_and_build_rpi.sh` — All-in-one Ubuntu setup & Yocto build script (`pi4`, `pi5`, or `both`)
- `yocto-meta-local/` — Yocto `meta-local` layer (`local.conf.rpi.inc`, `libstb-hal` recipes, `neutrino` recipes, HD `start.jpg`, `gun.mp3`, `commando.mp3`, Commando themes/locales/patches, OpenSSH fix)
- `patches/` — Combined source diffs (`tuxbox-neutrino-commando.patch`, `neutrino-ddt-commando.patch`)
