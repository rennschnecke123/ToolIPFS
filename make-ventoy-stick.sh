#!/usr/bin/env bash
# make-ventoy-stick.sh – erzeugt EINEN bootfähigen Ventoy-Stick mit Linux Mint 19.3,
# 80 % persistentem Speicher und vorinstalliertem ripfsd-System.
#
# Was passiert:
#   1. Mint-19.3-ISO wird in den aktuellen Ordner geladen, falls sie fehlt
#   2. Ventoy wird auf den Stick installiert, ISO kopiert
#   3. 80 % des Sticks werden als Persistenz (casper-rw) reserviert
#   4. ripfsd.sh, Installer und Cronjob-Vorlage werden in die Persistenz gelegt
#   5. Beim ersten Login in Mint startet automatisch die Installation
#      (Tor, ipfs, songrec, alle Programme, Cronjob, ipfs-init) und danach ripfsd.sh
#
# Nutzung: ./make-ventoy-stick.sh [/dev/sdX]
#   Optional: MINT_VERSION=22.3 EDITION=cinnamon|mate|xfce  (Standard: 19.3 / cinnamon)
# Alle benötigten Dateien stecken in diesem Script (Archiv am Ende der Datei).
set -euo pipefail

EDITION="${EDITION:-cinnamon}"          # cinnamon | mate | xfce
MINT_VERSION="${MINT_VERSION:-19.3}"    # z. B. MINT_VERSION=22.3 für das aktuelle Mint
ISO="linuxmint-${MINT_VERSION}-${EDITION}-64bit.iso"
PERSIST_PERCENT=80
WORKDIR="$PWD"
MIRRORS=(
  "https://mirrors.edge.kernel.org/linuxmint/stable/${MINT_VERSION}"
  "https://mirror.seas.harvard.edu/linuxmint/stable/${MINT_VERSION}"
  "https://mirror.csclub.uwaterloo.ca/linuxmint/stable/${MINT_VERSION}"
  "https://mirrors.layeronline.com/linuxmint/stable/${MINT_VERSION}"
)
SELF="$(readlink -f "$0")"

if [[ $EUID -ne 0 ]]; then exec sudo -E bash "$SELF" "$@"; fi
die() { echo "FEHLER: $*" >&2; exit 1; }

for c in curl tar lsblk mkfs.ext4 mount umount blockdev dd base64 awk; do
  command -v "$c" >/dev/null || die "'$c' fehlt (apt install curl e2fsprogs util-linux exfat-fuse exfatprogs)"
done

TMP="$(mktemp -d)"; MNT="$TMP/mnt"; PMNT="$TMP/p"
cleanup() {
  mountpoint -q "$PMNT" 2>/dev/null && umount "$PMNT" || true
  mountpoint -q "$MNT"  2>/dev/null && umount "$MNT"  || true
  rm -rf "$TMP"
}
trap cleanup EXIT

# --- eingebettetes Archiv auspacken (ripfsd.sh, install-ripfsd.sh, crontab-neu.txt) ---
N="$(awk '/^__PAYLOAD__$/{print NR+1; exit}' "$SELF")"
[[ -n "$N" ]] || die "Archiv im Script nicht gefunden"
mkdir -p "$TMP/payload"
tail -n +"$N" "$SELF" | base64 -d | tar -xz -C "$TMP/payload" || die "Eingebettetes Archiv defekt"
for f in ripfsd.sh install-ripfsd.sh crontab-neu.txt; do [[ -s "$TMP/payload/$f" ]] || die "$f fehlt im Archiv"; done

# --- Stick auswählen ---
DEV="${1:-}"
if [[ -z "$DEV" ]]; then
  echo "Wechseldatenträger:"
  lsblk -dpno NAME,SIZE,MODEL,TRAN,RM | awk '$NF==1 || /usb/'
  echo
  read -rp "Ziel-Stick (z. B. /dev/sdb): " DEV
fi
[[ -b "$DEV" ]] || die "$DEV ist kein Blockgerät"
[[ "$(lsblk -dno TYPE "$DEV")" == "disk" ]] || die "$DEV ist keine ganze Platte (keine Partition angeben)"
ROOT_DISK="$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" 2>/dev/null | head -1 || true)"
[[ "/dev/$ROOT_DISK" != "$DEV" ]] || die "$DEV ist die Systemplatte!"

SIZE_MB=$(( $(blockdev --getsize64 "$DEV") / 1024 / 1024 ))
PERSIST_MB=$(( SIZE_MB * PERSIST_PERCENT / 100 ))

echo
lsblk -po NAME,SIZE,MODEL,TRAN,MOUNTPOINT "$DEV"
echo
echo ">>> ALLE DATEN auf $DEV (${SIZE_MB} MB) werden GELÖSCHT."
echo ">>> Persistenz: ${PERSIST_MB} MB (${PERSIST_PERCENT} %)"
read -rp "Zur Bestätigung '$DEV' eintippen: " CONFIRM
[[ "$CONFIRM" == "$DEV" ]] || die "Abgebrochen."

# --- Mint-ISO laden, falls nicht vorhanden ---
if [[ ! -s "$WORKDIR/$ISO" ]]; then
  echo ">>> Lade $ISO ..."
  ok=0
  for m in "${MIRRORS[@]}"; do
    if curl -fL -C - --retry 3 -o "$WORKDIR/$ISO" "$m/$ISO"; then
      ok=1; curl -fsSL "$m/sha256sum.txt" -o "$TMP/sha256.txt" 2>/dev/null || true; break
    fi
  done
  [[ $ok -eq 1 ]] || die "ISO-Download von allen Spiegeln fehlgeschlagen"
  if [[ -s "$TMP/sha256.txt" ]]; then
    exp="$(grep "$ISO" "$TMP/sha256.txt" | awk '{print $1}' || true)"
    if [[ -n "$exp" ]]; then
      act="$(sha256sum "$WORKDIR/$ISO" | awk '{print $1}')"
      [[ "$exp" == "$act" ]] || { rm -f "$WORKDIR/$ISO"; die "SHA256 stimmt nicht – ISO gelöscht"; }
      echo ">>> Prüfsumme OK"
    fi
  fi
else
  echo ">>> $ISO bereits vorhanden."
fi
ISO_MB=$(( $(stat -c %s "$WORKDIR/$ISO") / 1024 / 1024 ))
(( SIZE_MB - PERSIST_MB - 100 > ISO_MB )) || \
  die "Stick zu klein: ISO (${ISO_MB} MB) + ${PERSIST_PERCENT} % Persistenz passen nicht (mind. ~12 GB nötig)."

# --- Ventoy laden und installieren ---
echo ">>> Ermittle neueste Ventoy-Version ..."
VER="$(curl -fsSL https://api.github.com/repos/ventoy/Ventoy/releases/latest \
      | grep -m1 '"tag_name"' | sed -E 's/.*"v([^"]+)".*/\1/')"
[[ -n "$VER" ]] || die "Ventoy-Version nicht ermittelbar"
TGZ="ventoy-${VER}-linux.tar.gz"
[[ -s "$WORKDIR/$TGZ" ]] || curl -fL -o "$WORKDIR/$TGZ" "https://github.com/ventoy/Ventoy/releases/download/v${VER}/${TGZ}"
tar -xzf "$WORKDIR/$TGZ" -C "$TMP"

echo ">>> Installiere Ventoy $VER auf $DEV ..."
umount "${DEV}"?* 2>/dev/null || true
( cd "$TMP/ventoy-${VER}" && printf 'y\ny\n' | bash ./Ventoy2Disk.sh -I "$DEV" )
sleep 3
partprobe "$DEV" 2>/dev/null || true
udevadm settle 2>/dev/null || true

PART1="${DEV}1"; [[ "$DEV" =~ [0-9]$ ]] && PART1="${DEV}p1"
[[ -b "$PART1" ]] || die "Datenpartition $PART1 nicht gefunden"

mkdir -p "$MNT"
mount "$PART1" "$MNT" || die "Mounten fehlgeschlagen (exFAT-Treiber? apt install exfatprogs exfat-fuse)"

# --- ISO + Persistenz ---
echo ">>> Kopiere ISO ..."
cp --no-preserve=ownership "$WORKDIR/$ISO" "$MNT/$ISO"

echo ">>> Erstelle Persistenz-Datei (${PERSIST_MB} MB) ..."
mkdir -p "$MNT/persistence" "$MNT/ventoy"
dd if=/dev/zero of="$MNT/persistence/mint.dat" bs=1M count="$PERSIST_MB" status=progress conv=fsync
mkfs.ext4 -F -q -L casper-rw "$MNT/persistence/mint.dat"

cat > "$MNT/ventoy/ventoy.json" <<EOF
{
  "persistence": [
    {
      "image": "/$ISO",
      "backend": "/persistence/mint.dat"
    }
  ]
}
EOF

# --- ripfsd-System in die Persistenz legen ---
echo ">>> Lege ripfsd, Installer und Autostart in die Persistenz ..."
mkdir -p "$PMNT"
mount -o loop "$MNT/persistence/mint.dat" "$PMNT" || die "Persistenz-Image konnte nicht gemountet werden"

install -D -m 755 "$TMP/payload/ripfsd.sh"         "$PMNT/usr/local/bin/ripfsd.sh"
install -D -m 755 "$TMP/payload/install-ripfsd.sh" "$PMNT/usr/local/bin/install-ripfsd.sh"
install -D -m 644 "$TMP/payload/crontab-neu.txt"   "$PMNT/usr/local/bin/crontab-neu.txt"

cat > "$PMNT/usr/local/bin/ripfsd-autostart.sh" <<'EOF'
#!/bin/bash
# Beim Login: Erstinstallation (einmalig), danach ripfsd.sh im Hintergrund starten.
M="$HOME/.config/ripfsd/installed"
LOG="$HOME/ripfsd-install.log"
if [ ! -e "$M" ]; then
	command -v notify-send >/dev/null && notify-send "ripfsd" "Erstinstallation läuft (Log: $LOG) – braucht Internet."
	NO_SUDOERS=1 bash /usr/local/bin/install-ripfsd.sh </dev/null >> "$LOG" 2>&1
	command -v notify-send >/dev/null && { [ -e "$M" ] && notify-send "ripfsd" "Installation abgeschlossen." || notify-send "ripfsd" "Installation fehlgeschlagen – siehe $LOG"; }
fi
if [ -e "$M" ]; then
	mkdir -p "$HOME/.ipfs/music/logs"
	nohup /bin/ripfsd.sh >> "$HOME/.ipfs/music/logs/ripfsd-boot.log" 2>&1 &
fi
EOF
chmod 755 "$PMNT/usr/local/bin/ripfsd-autostart.sh"

mkdir -p "$PMNT/etc/xdg/autostart"
cat > "$PMNT/etc/xdg/autostart/ripfsd-autostart.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=ripfsd
Comment=ripfsd Erstinstallation und Start
Exec=/usr/local/bin/ripfsd-autostart.sh
Terminal=false
X-GNOME-Autostart-enabled=true
EOF
chmod 644 "$PMNT/etc/xdg/autostart/ripfsd-autostart.desktop"
sync
umount "$PMNT"

# Kopie der Dateien auch lesbar auf der Datenpartition
mkdir -p "$MNT/ripfsd"
cp "$TMP/payload/"* "$MNT/ripfsd/"

sync
umount "$MNT"

echo
echo ">>> Fertig. Vom Stick booten, Mint wählen und im Ventoy-Menü"
echo "    'Boot in normal mode' (mit Persistenz) starten."
echo ">>> Beim ersten Login installiert sich ripfsd automatisch (Internet nötig),"
echo "    Fortschritt: ~/ripfsd-install.log"
exit 0
__PAYLOAD__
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
