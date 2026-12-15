# Commando 3.14 — Raspberry Pi 4 / Pi 5 Neutrino-HD Port

This branch (`commando-3.14`) preserves the original Commando 16.0 tree intact while adding the Raspberry Pi 4 / Pi 5 Yocto layer and Neutrino-HD customizations under `pi-neutrino-hd/`.

## Contents

- `yocto-meta-local/` — Yocto `meta-local` layer for Raspberry Pi (`raspberrypi4-64` / `raspberrypi5`):
  - `local.conf.rpi.inc` — Raspberry Pi Yocto build configuration (quiet/fullscreen boot, audio, GStreamer/networking/certificates).
  - `recipes-neutrino/libstb-hal/` — GStreamer `playbin` + DispmanX YUV420 sink (`raspi_dispmanx_sink.inc`), `v4l2h264dec` rank override for clean `avdec_h264` decoding, solid black DispmanX masking layer, and `ShowPicture()` fallback for `start.jpg`.
  - `recipes-neutrino/neutrino/` — Commando 16.0 `1280x720` HD boot splash (`start.jpg`), `gun.mp3` + `commando.mp3` boot audio with `sleep 5;` sync in `neutrino.sh`, Commando menu headers (`.head`), `CommandoSky` / `CommandoSkyHD` / `VirginMedia` themes, English `sysinfo.cfg` & `/etc/image-version`, and no-tuner WebTV/IPTV support.
  - `recipes-connectivity/openssh/` — OpenSSH configuration fixes for first boot.
- `patches/` — Combined source diffs against upstream:
  - `tuxbox-neutrino-commando.patch` (against `tuxbox-neutrino/neutrino` `master`)
  - `neutrino-ddt-commando.patch` (against `Duckbox-Developers/neutrino-ddt` `master`)

## Privacy / Sanitization

No personal LAN IPs, IPTV M3U/XML playlists, or VPN credentials are included in this branch.
