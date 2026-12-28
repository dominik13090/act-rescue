# ACT – Advanced Computer Tool

Bootolható USB mentőrendszer Windows, Linux és macOS gépek hibáihoz.
**Limine** bootloader, **Debian 13** alapú Linux kernel, BIOS és UEFI (x86_64).
Indítás után CLI (ACT shell) fogad. Nincs asztali környezet: a `gui` egy-egy alkalmazást
futtat teljes képernyőn, a **Ctrl+Esc** visszavisz a shellbe.

> **Állapot:** ez a forráskód és a build rendszer. Az ISO-t még senki nem építette meg
> és nem bootolta. Az első build és boot a teszt; először virtuális gépben (VirtualBox,
> QEMU) próbáld ki, ne az éles adatokat tartalmazó gépen.

## Windows: a legegyszerűbb út (nem kell WSL2, Docker, Git, sem telepítés)
1. Csomagold ki a zipet egy mappába (ne a zipből futtasd).
2. Dupla kattintás: **`build.bat`**. A build a GitHub ingyenes szerverén fut.
   - Letölti a hordozható GitHub CLI-t a `tools` mappába.
   - Bejelentkezés a böngészőben (ingyenes fiók kell); a jelszót a script nem látja.
   - Jóváhagyás után létrehoz egy **publikus** repót, feltölti a projektet, buildel,
     és letölti az `out\act-rescue.iso`-t. Hiba esetén `build-error.txt` készül.
3. **`burn.bat`** (admin jogot kér): kiválasztod a meghajtó számát, beírod: `TORLES`.
   Bármilyen ISO-t rá is húzhatsz.

Ha a SmartScreen megállítja: További információ → Futtatás mindenképpen.
A `.bat` / `.ps1` fájlokat még nem futtatta senki Windowson.

## Más módok az ISO elkészítésére

### Csak böngészővel (bármilyen gépről)
1. Hozz létre egy új, **publikus** GitHub repót.
2. Töltsd fel a kicsomagolt tartalmat (Add file → Upload files). Ha a `.github` mappa
   kimarad: Add file → Create new file, név: `.github/workflows/build-iso.yml`.
3. Actions → **ACT ISO build** → Run workflow, a végén töltsd le az `act-rescue-iso`-t.

### Helyben, Dockerrel (nehéz, nem kötelező)
Windowson a `build-docker.bat` telepíti a WSL2-t és a Docker Desktopot (kb. 25 GB hely).
Ha már van Docker:

    docker build --platform linux/amd64 --output type=local,dest=out .

A build után a `missing-packages.txt` mutatja a kihagyott csomagokat; bootolás után
az `act doctor` a hiányzó eszközöket.

## 2. USB-re írás (legalább 8 GB ajánlott, a pendrive tartalma törlődik)
- **Rufus:** válaszd a **DD Image** módot (ISO mód nem jó).
- **balenaEtcher:** Flash from file → USB → Flash.
- **Linux:** `sudo dd if=act-rescue.iso of=/dev/sdX bs=4M status=progress oflag=sync`
  (az `sdX` a pendrive; ellenőrizd `lsblk`-val).

## 3. Bootolás
- Boot menü: általában F12 (Dell, Lenovo), F9 (HP), F8 (ASUS), F11 (MSI), Option (Intel Mac).
- **Secure Bootot ki kell kapcsolni** (a Limine itt nincs aláírva).
- ⚠️ **BitLocker:** a Secure Boot átállítása előtt legyen meg a helyreállító kulcs
  (account.microsoft.com/devices/recoverykey), mert a Windows bekérheti.

Boot menüpontok: normál, RAM-ba töltés, biztonságos grafika, kompatibilis mód,
forensic (lemezek csak olvashatók), Memtest86+.

## 4. Használat

| Parancs | Mire jó |
|---|---|
| `act`, `act menu`, `act guide` | eszközlista, menü, hibakereső útmutató |
| `diskpart` | Windows-szerű partíciókezelő (`--dry-run` csak kiírja, mit tenne) |
| `smart` | S.M.A.R.T. összefoglaló, önteszt |
| `clone` | hibás lemez klónozása / képfájl (ddrescue) |
| `testdisk`, `photorec`, `foremost` | partíció- és fájlmentés |
| `winfix` | jelszó, UEFI boot, MBR, NTFS, BitLocker, mentés, törölt fájlok, naplók |
| `macfix` | APFS / HFS+ csatolás, FileVault, mentés, DMG |
| `linuxfix` | chroot, GRUB, jelszó, initramfs, fsck, LUKS, LVM, RAID, btrfs |
| `acopy` `acut` `apaste` `aclip` | fájl vágólap |
| `datasave` | hibatűrő másolás naplóval |
| `gui` | alkalmazásindító (GParted, Firefox, fájlkezelő stb.), Ctrl+Esc a kilépés |
| `nmtui`, `share` | Wi-Fi, Windows/Samba megosztás |
| `nwipe` | biztonságos törlés (**mindent töröl**) |
| `kb us` | billentyűzet váltás (alapból magyar) |

A rendszer RAM-ból fut: a naplók (`/root/act-logs`) újraindításkor elvesznek, ha nem
másolod külső lemezre. A shell üzenetei ékezet nélküliek, hogy minden konzolon olvashatók legyenek.

## Korlátok
- **Windows:** `bootrec`, `sfc`, `DISM`, `chkdsk` Linuxról nem futtatható; ezekhez Windows
  telepítő USB kell. Microsoft-fiók jelszava nem állítható vissza.
- **APFS:** csak olvasás/mentés. Az `apfs-fuse` forrásból fordul; ha nem sikerül, az
  `act doctor` jelzi.
- **Mac:** Apple Silicon gépen ez az USB nem indul. T2-es Intel Macen engedélyezni kell a
  külső bootot, és a belső SSD / billentyűzet nem biztos, hogy működik.
- **Forensic mód** szoftveres írásvédelem, nem hardveres write blocker.
- Jelszó- és lemezeszközöket csak saját, vagy engedéllyel kezelt gépen használj.

## Testreszabás
- Új csomag: `packages/extra.list`
- Saját script: `overlay/usr/local/bin/`
- Boot menü: `scripts/mkiso.sh`
- Limine verzió: `Dockerfile` → `LIMINE_VERSION`
