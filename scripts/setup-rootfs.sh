#!/bin/bash
# A Docker "rootfs" stage-ben fut.  Hasznalat: setup-rootfs.sh packages|configure
set -euo pipefail
B=/tmp/act-build
export DEBIAN_FRONTEND=noninteractive

read_list() { sed -e 's/#.*//' "$1" | tr -s ' \t' '\n' | sed '/^$/d'; }

packages() {
    local suite=${DEBIAN_SUITE:-trixie}
    rm -f /etc/apt/sources.list /etc/apt/sources.list.d/*
    cat > /etc/apt/sources.list.d/debian.sources <<EOF
Types: deb
URIs: http://deb.debian.org/debian
Suites: $suite $suite-updates
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb
URIs: http://security.debian.org/debian-security
Suites: $suite-security
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF
    apt-get update

    debconf-set-selections <<'EOF'
keyboard-configuration keyboard-configuration/layoutcode string hu
keyboard-configuration keyboard-configuration/modelcode string pc105
console-setup console-setup/charmap47 select UTF-8
wireshark-common wireshark-common/install-setuid boolean false
EOF

    # Kotelezo csomagok: ha barmelyik hianyzik, a build megall.
    apt-get install -y --no-install-recommends $(read_list $B/packages/core.list)

    # Extra csomagok: ami nincs meg a tarolokban, azt kihagyjuk es naplozzuk.
    mkdir -p /usr/share/act
    local missing=/usr/share/act/missing-packages.txt
    : > "$missing"
    local pkg available=()
    for pkg in $(read_list $B/packages/extra.list); do
        if apt-cache policy "$pkg" 2>/dev/null | grep -Eq 'Candidate: [^(]'; then
            available+=("$pkg")
        else
            echo "$pkg (nincs a tarolokban)" >> "$missing"
        fi
    done
    if ! apt-get install -y --no-install-recommends "${available[@]}"; then
        echo "A csoportos telepites nem sikerult, egyesevel folytatom..."
        for pkg in "${available[@]}"; do
            apt-get install -y --no-install-recommends "$pkg" \
                || echo "$pkg (telepitesi hiba)" >> "$missing"
        done
    fi
    echo "--- Kihagyott csomagok ---"; cat "$missing"
}

configure() {
    cp -r --no-preserve=mode,ownership $B/overlay/. /
    chown -R root:root /etc/act /usr/local/lib/act /usr/local/bin /etc/udev/rules.d /etc/systemd/system

    # Windowson szerkesztett fajlok CRLF sorvegeit eltavolitjuk.
    local f
    while IFS= read -r -d '' f; do
        sed -i 's/\r$//' "/${f#./}"
    done < <(cd $B/overlay && find . -type f -print0)
    chmod 0755 /usr/local/bin/* /usr/local/lib/act/*

    local n
    for n in acut apaste aclip; do ln -sf acopy "/usr/local/bin/$n"; done

    # Nyelv, billentyuzet, konzol betutipus (a magyar o'/u' miatt Lat2).
    sed -i -e 's/^# *\(en_US.UTF-8 UTF-8\)/\1/' -e 's/^# *\(hu_HU.UTF-8 UTF-8\)/\1/' /etc/locale.gen
    locale-gen
    echo 'LANG=hu_HU.UTF-8' > /etc/default/locale
    cat > /etc/default/keyboard <<'EOF'
XKBMODEL="pc105"
XKBLAYOUT="hu"
XKBVARIANT=""
XKBOPTIONS=""
BACKSPACE="guess"
EOF
    cat > /etc/default/console-setup <<'EOF'
ACTIVE_CONSOLES="/dev/tty[1-6]"
CHARMAP="UTF-8"
CODESET="Lat2"
FONTFACE="Terminus"
FONTSIZE="8x16"
EOF

    cat >> /root/.bashrc <<'EOF'

# ACT shell
. /usr/local/lib/act/shellrc
EOF
    : > /etc/motd

    # Halozat: NetworkManager fut, SSH es egyeb szolgaltatasok alapbol kikapcsolva.
    systemctl enable NetworkManager.service 2>/dev/null || true
    local s
    for s in ssh.service clamav-freshclam.service smartmontools.service nmbd.service smbd.service; do
        systemctl disable "$s" 2>/dev/null || true
    done

    # Mento rendszer: ne nyuljon magatol a lemezekhez.
    mkdir -p /etc/systemd/system-generators /etc/mdadm
    ln -sf /dev/null /etc/systemd/system-generators/systemd-gpt-auto-generator
    printf 'DEVICE partitions containers\nAUTO -all\n' > /etc/mdadm/mdadm.conf

    mkdir -p /etc/initramfs-tools/conf.d
    echo 'RESUME=none' > /etc/initramfs-tools/conf.d/resume
    local k
    for k in /boot/vmlinuz-*; do
        k=${k#/boot/vmlinuz-}
        if [ -f "/boot/initrd.img-$k" ]; then update-initramfs -u -k "$k"
        else update-initramfs -c -k "$k"; fi
    done

    # SSH: ne keruljenek az ISO-ba kulcsok; az elso inditaskor keszulnek.
    rm -f /etc/ssh/ssh_host_*
    mkdir -p /etc/systemd/system/ssh.service.d
    printf '[Service]\nExecStartPre=\nExecStartPre=/usr/bin/ssh-keygen -A\nExecStartPre=/usr/sbin/sshd -t\n' \
        > /etc/systemd/system/ssh.service.d/keys.conf

    : > /etc/machine-id
    rm -f /var/lib/dbus/machine-id
    mkdir -p /var/lib/dbus && ln -sf /etc/machine-id /var/lib/dbus/machine-id

    apt-get clean
    rm -rf /var/lib/apt/lists/* /var/log/*.log /var/cache/man/* $B
}

case "${1:-}" in
    packages)  packages ;;
    configure) configure ;;
    *) echo "Hasznalat: $0 packages|configure" >&2; exit 2 ;;
esac
