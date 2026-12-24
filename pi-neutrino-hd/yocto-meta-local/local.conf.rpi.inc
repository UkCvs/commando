# TUXBOX_IMAGE_VERSION = "${TUXBOX_IMAGE_BASE_VERSION}.${TUXBOX_IMAGE_PATCH_VERSION}"

# Raspberry Pi Neutrino target
NEUTRINO_BOXTYPE = "generic"
NEUTRINO_BOXMODEL = "raspi"

PREFERRED_PROVIDER_virtual/kernel:rpi = "linux-raspberrypi"
IMAGE_FSTYPES:append:rpi = " wic.bz2 wic.bmap"
DEPENDS:remove:pn-libstb-hal:rpi = "glew freeglut"
DISTRO_FEATURES:append:rpi = " opengl"
BBMASK:append:rpi = " oe-alliance/meta-oe/recipes-graphics/mesa/mesa_%.bbappend oe-alliance/meta-oe/recipes-connectivity/libnss-llmnr/libnss-llmnr_0.10.bb"
TUXBOX_MASK_KODI = "1"
PARALLEL_MAKEINST:pn-openssl = "-j1"
GI_DATA_ENABLED:pn-avahi = "False"


# Set known root password (tuxbox) for SSH login
IMAGE_FEATURES:remove = "allow-empty-password empty-root-password"
INHERIT += "extrausers"
EXTRA_USERS_PARAMS = "usermod -p '\$1\$7o6Y1FUU\$VtN3Q16yJxvqWl3dcsp5N1' root;"

# Use vc4-fkms-v3d + gpu_mem=128 on Pi 4 so DispmanX (libraspi) works out of the box
VC4DTBO:raspberrypi4-64 = "vc4-fkms-v3d"
GPU_MEM:raspberrypi4-64 = "128"
RPI_EXTRA_CONFIG:append:raspberrypi4-64 = "\nhdmi_force_hotplug=1\ndtparam=audio=on\n"
IMAGE_INSTALL:append:rpi = " kernel-modules alsa-utils openvpn wireguard-tools glib-networking ca-certificates"
RRECOMMENDS:remove:pn-wireguard-tools:rpi = "wireguard-module"

# Quiet fullscreen boot for Raspberry Pi (no kernel/getty text on tty1)
DISABLE_RPI_BOOT_LOGO:rpi = "1"
CMDLINE:append:rpi = " rw quiet loglevel=0 vt.global_cursor_default=0 console=tty3 systemd.show_status=false rd.systemd.show_status=false"
