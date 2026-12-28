#!/bin/bash
# A kesz rootfs-bol bootolhato hibrid (BIOS + UEFI) Limine ISO-t keszit.
set -euo pipefail

R=${ROOTFS:-/rootfs}
I=${ISO:-/iso}
O=${OUT:-/out}
L=${LIMINE_DIR:-/limine}

mkdir -p "$I/boot/limine" "$I/EFI/BOOT" "$I/live" "$O"

# Amit a Docker futas kozben felulir, azt itt allitjuk be veglegesen.
echo act > "$R/etc/hostname"
printf '127.0.0.1 localhost\n127.0.1.1 act\n::1 localhost ip6-localhost\n' > "$R/etc/hosts"
rm -f "$R/etc/resolv.conf" 2>/dev/null && ln -s /run/NetworkManager/resolv.conf "$R/etc/resolv.conf" || true
rm -f "$R/.dockerenv" "$R/usr/sbin/policy-rc.d"

KVER=$(cd "$R/boot" && ls vmlinuz-* | sed 's/^vmlinuz-//' | sort -V | tail -n1)
echo "Kernel: $KVER"
cp "$R/boot/vmlinuz-$KVER" "$I/boot/vmlinuz"
cp "$R/boot/initrd.img-$KVER" "$I/boot/initrd.img"

mksquashfs "$R" "$I/live/filesystem.squashfs" \
    -noappend -comp zstd -Xcompression-level 15 -b 1M \
    -wildcards -e 'proc/*' 'sys/*' 'dev/*' 'run/*' 'tmp/*'

cp "$L/limine-bios.sys" "$L/limine-bios-cd.bin" "$L/limine-uefi-cd.bin" "$I/boot/limine/"
cp "$L/BOOTX64.EFI" "$I/EFI/BOOT/"
[ -f "$L/BOOTIA32.EFI" ] && cp "$L/BOOTIA32.EFI" "$I/EFI/BOOT/"

BASE="boot=live systemd.swap=0 systemd.gpt_auto=0"
CONF="$I/boot/limine/limine.conf"

entry() { # cim, extra kernel parameterek
    cat >> "$CONF" <<EOF

/$1
    protocol: linux
    path: boot():/boot/vmlinuz
    module_path: boot():/boot/initrd.img
    cmdline: $BASE $2
EOF
}

cat > "$CONF" <<'EOF'
timeout: 8
interface_branding: ACT - Advanced Computer Tool
EOF
entry "ACT - Advanced Computer Tool"              "quiet loglevel=3"
entry "ACT - Betoltes RAM-ba (az USB kihuzhato)"  "quiet loglevel=3 toram"
entry "ACT - Biztonsagos grafika (nomodeset)"     "nomodeset"
entry "ACT - Kompatibilis mod (regi/hibas gepek)" "nomodeset noapic pci=nomsi"
entry "ACT - Forensic mod (lemezek csak olvashatok)" "act.forensic=1"

if [ -f "$R/boot/memtest86+x64.bin" ]; then
    cp "$R/boot/memtest86+x64.bin" "$I/boot/"
    cat >> "$CONF" <<'EOF'

/Memtest86+ (RAM teszt)
    protocol: linux
    path: boot():/boot/memtest86+x64.bin
    if_fw_type: BIOS
EOF
fi
if [ -f "$R/boot/memtest86+x64.efi" ]; then
    cp "$R/boot/memtest86+x64.efi" "$I/boot/"
    cat >> "$CONF" <<'EOF'

/Memtest86+ (RAM teszt)
    protocol: efi
    path: boot():/boot/memtest86+x64.efi
    if_fw_type: UEFI
EOF
fi

xorriso -as mkisofs -R -r -J -iso-level 3 -V ACT_LIVE \
    -b boot/limine/limine-bios-cd.bin \
    -no-emul-boot -boot-load-size 4 -boot-info-table -hfsplus \
    -apm-block-size 2048 --efi-boot boot/limine/limine-uefi-cd.bin \
    -efi-boot-part --efi-boot-image --protective-msdos-label \
    "$I" -o "$O/act-rescue.iso"

"$L/limine" bios-install "$O/act-rescue.iso"

(cd "$O" && sha256sum act-rescue.iso > act-rescue.iso.sha256)
if [ -f "$R/usr/share/act/missing-packages.txt" ]; then
    cp "$R/usr/share/act/missing-packages.txt" "$O/missing-packages.txt"
fi
ls -lh "$O"
