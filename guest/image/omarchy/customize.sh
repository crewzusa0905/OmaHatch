#!/bin/bash
# Chrooted customization hook run by guest/image/build-image.sh to pre-bake
# Omarchy Linux (aarch64) into disk.img so first boot needs no package download.
set -euo pipefail

export LANG=en_US.UTF-8
/usr/lib/underlay/setup-omarchy --system-only

# Stop gpg-agent so /mnt unmounts cleanly when build-image.sh finishes.
gpgconf --homedir /etc/pacman.d/gnupg --kill all 2>/dev/null || true

# Seal per-machine state so each cloned VM generates its own identity on first boot.
: >/etc/machine-id
rm -f /var/lib/systemd/random-seed /etc/ssh/ssh_host_*
rm -rf /var/cache/pacman/pkg/* /root/.cache /var/tmp/*
