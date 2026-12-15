do_install:append() {
    # Generate SSH host keys at build time if not present (never commit private keys to git)
    install -d ${D}${sysconfdir}/ssh
    if [ ! -f "${D}${sysconfdir}/ssh/ssh_host_ed25519_key" ]; then
        ssh-keygen -t ed25519 -f "${D}${sysconfdir}/ssh/ssh_host_ed25519_key" -N ""
        ssh-keygen -t rsa -b 2048 -f "${D}${sysconfdir}/ssh/ssh_host_rsa_key" -N ""
        ssh-keygen -t ecdsa -f "${D}${sysconfdir}/ssh/ssh_host_ecdsa_key" -N ""
    fi
}
