#!/bin/bash
# Kozos fuggvenyek az ACT eszkozokhoz.
if [ -t 1 ]; then
    R=$'\e[1;31m'; G=$'\e[1;32m'; Y=$'\e[1;33m'; C=$'\e[1;36m'; N=$'\e[0m'
else
    R=; G=; Y=; C=; N=
fi
ACT_LOG=${ACT_LOG:-/root/act-logs}

info() { echo "${C}::${N} $*"; }
ok()   { echo "${G}OK${N} $*"; }
warn() { echo "${Y}FIGYELEM:${N} $*" >&2; }
die()  { echo "${R}HIBA:${N} $*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "hianyzik: $1  (lasd: act doctor)"; }
need_root() { [ "$(id -u)" -eq 0 ] || die "root jog kell"; }
need_dev() { [ -n "${1:-}" ] || die "adj meg eszkozt, pl. /dev/sda2"; [ -b "$1" ] || die "nem blokkeszkoz: $1"; }

ask() { local a; read -r -p "$1 " a; printf '%s' "$a"; }
yesno() { local a; read -r -p "$1 [i/N] " a; [[ $a =~ ^[iIyY] ]]; }

# Az eszkoz alatti fizikai lemez(ek): /dev/sda2 -> /dev/sda
disks_of() {
    lsblk -nrspo NAME,TYPE "$1" 2>/dev/null | awk '$2=="disk"{print $1}' | sort -u
}

# Lemezek, amelyekrol az ACT maga fut.
boot_disks() {
    local src dev
    {
        src=$(findmnt -nro SOURCE /run/live/medium 2>/dev/null) && [ -b "$src" ] && disks_of "$src"
        while read -r dev; do disks_of "$dev"; done < <(blkid -t LABEL=ACT_LIVE -o device 2>/dev/null)
    } | sort -u
}

is_boot_disk() {
    local d b
    for d in $(disks_of "$1"); do
        for b in $(boot_disks); do [ "$d" = "$b" ] && return 0; done
    done
    return 1
}

# Igaz, ha az eszkoz vagy barmely alatta levo resz hasznalatban van.
in_use() {
    lsblk -nrpo MOUNTPOINTS "$1" 2>/dev/null | grep -q . && return 0
    [ "$(lsblk -nrpo NAME "$1" 2>/dev/null | wc -l)" -gt 1 ] &&
        lsblk -nrpo TYPE "$1" 2>/dev/null | grep -Eq '^(crypt|lvm|raid.*)$' && return 0
    return 1
}

# Felulirasi vedelem: a felhasznalonak be kell gepelnie az eszkoz nevet.
confirm_destroy() {
    local dev=$1 what=${2:-"MINDEN ADAT elveszhet"}
    need_dev "$dev"
    is_boot_disk "$dev" && die "$dev az ACT boot USB-je, ezt nem irom felul."
    in_use "$dev" && die "$dev hasznalatban van (csatolva / megnyitva). Elobb valaszd le."
    echo
    lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL,MODEL,SERIAL "$dev"
    echo
    warn "$what: $dev"
    local a; a=$(ask "A folytatashoz gepeld be pontosan: $dev >")
    [ "$a" = "$dev" ] || die "megszakitva."
}

# Kis/nagybetu-fuggetlen utvonalkereses (NTFS): ci_path /mnt/win Windows/System32
ci_path() {
    local cur=$1 part next
    local IFS=/
    for part in $2; do
        next=$(find "$cur" -maxdepth 1 -mindepth 1 -iname "$part" -print -quit 2>/dev/null)
        [ -n "$next" ] || return 1
        cur=$next
    done
    printf '%s\n' "$cur"
}

mounted_at() { findmnt -nro TARGET --source "$1" 2>/dev/null | head -n1; }

# A celmappa nem lehet a forrasal azonos fizikai lemezen (torolt adatot felulirna),
# es nem lehet a RAM-ban (ujrainditaskor elveszne).
check_dest() {
    local srcdev=$1 dest=$2 ddev d s
    mkdir -p "$dest" || die "nem hozhato letre: $dest"
    ddev=$(findmnt -nro SOURCE -T "$dest" 2>/dev/null); ddev=${ddev%%[*}
    if [ ! -b "$ddev" ]; then
        warn "A cel ($dest) nem kulso lemezen van (RAM vagy halozat)."
        yesno "Biztosan ide mentsunk?" || die "megszakitva."
        return 0
    fi
    for d in $(disks_of "$ddev"); do
        for s in $(disks_of "$srcdev"); do
            [ "$d" = "$s" ] && die "a cel ugyanazon a lemezen van ($d), mint a forras. Hasznalj masik lemezt."
        done
    done
}
