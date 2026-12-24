FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI += "file://0001-commando-camdmenu-and-locales.patch"
SRC_URI += "file://0002-zapit-allow-no-tuner-for-webtv.patch"
SRC_URI += "file://0001-Port-Commando-menu-headers-and-CommandoSky-VirginMed.patch"
SRC_URI += "file://0001-Enable-framebuffer-fallback-for-start.jpg-bootlogo.patch"
SRC_URI += "file://0003-Add-VPN-Manager-menu-under-System.patch"
SRC_URI:append:rpi = " file://start.jpg file://gun.mp3 file://commando.mp3 file://update_locale.py file://vpn-manager"
EXTRA_OECONF:remove:rpi = "--enable-pip"
do_configure:prepend:rpi() {
    python3 "${WORKDIR}/update_locale.py" "${S}/data/locale/english.locale"
}
do_install:append:rpi() {
    ; true
    if [ -f "${D}${bindir}/neutrino.sh" ]; then
        sed -i 's|### Starting Neutrino ###|### Starting Neutrino ###\nprintf "\\033[?25l\\033[2J\\033[H" > /dev/tty1\n[ -f /usr/share/tuxbox/neutrino/commando.mp3 ] \&\& (sleep 5; gst-launch-1.0 -q playbin uri=file:///usr/share/tuxbox/neutrino/gun.mp3 >/dev/null 2>\&1; gst-launch-1.0 -q playbin uri=file:///usr/share/tuxbox/neutrino/commando.mp3 >/dev/null 2>\&1) \&|' "${D}${bindir}/neutrino.sh"
    fi
    install -d "${D}${datadir}/tuxbox/neutrino/icons"
    install -m 0644 "${WORKDIR}/start.jpg" "${D}${datadir}/tuxbox/neutrino/icons/start.jpg"
    install -m 0755 "${WORKDIR}/gun.mp3" "${D}${datadir}/tuxbox/neutrino/gun.mp3"
    install -m 0755 "${WORKDIR}/commando.mp3" "${D}${datadir}/tuxbox/neutrino/commando.mp3"
    install -d "${D}${bindir}"
    install -m 0755 "${WORKDIR}/vpn-manager" "${D}${bindir}/vpn-manager"
    install -d "${D}${sysconfdir}/systemd/system"
    ln -sf /dev/null "${D}${sysconfdir}/systemd/system/getty@tty1.service"
}
FILES:${PN}:append:rpi = " ${sysconfdir}/systemd/system/getty@tty1.service ${datadir}/tuxbox/neutrino/icons/start.jpg ${datadir}/tuxbox/neutrino/gun.mp3 ${datadir}/tuxbox/neutrino/commando.mp3 ${bindir}/vpn-manager"
RDEPENDS:${PN}:append:rpi = " bash"
