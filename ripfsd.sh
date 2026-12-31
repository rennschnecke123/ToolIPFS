#!/bin/bash
#######################################################################
# ripfsd.sh - ersetzt crontab + 1.sh ... 9.sh + symbolizer + mergeMP4
#             + makeMonochromMP4 + web2ipfs in EINEM Script.
#
# Start (crontab):   @reboot mkdir -p "$HOME/.ipfs/music/logs" && /bin/ripfsd.sh >> "$HOME/.ipfs/music/logs/ripfsd-boot.log" 2>&1
# Logs:              ~/.ipfs/music/logs/*.log   (alles andere Temporäre: /tmp/ripfsd-<uid>/)
#
# Aufruf von Hand:
#   ripfsd.sh                      Daemon starten (Standard)
#   ripfsd.sh symbolizer <von> <nach> [modus] [timeout]
#   ripfsd.sh mergemp4 [dateien...]
#   ripfsd.sh monochrome           mp4 im aktuellen Ordner -> monochrom
#   ripfsd.sh web2ipfs <url|site> [--silent] [--mirror]   Webseite spiegeln (Grenzen: mirrorLevel/MaxGB/MaxHours);
#                                  --mirror: IPNS dieses Knotens, /tmp/lastId.txt und ipfs-urls-local.html aktualisieren
#   ripfsd.sh job <funktionsname>  einen Job einmal ausführen (Test)
#   ripfsd.sh rebuild              (backup2ipfs) Dateien aus ./ipfs-urls.txt per ipfs get holen
#   ripfsd.sh move                 (backup2ipfs) ~/.ipfs/music/.import in IPFS ablegen + Website bauen
#   ripfsd.sh cid <datei>          IPFS-CID einer Datei ermitteln (ipfs add --only-hash)
#   ripfsd.sh migrate-urls         vorhandene ipfs-urls.txt auf "<cid>;<pfad>" kürzen (läuft auch beim Booten)
#   ripfsd.sh version              lokale Version anzeigen
#   ripfsd.sh volume [0-100|+N|-N]  Lautstärke setzen/ändern/anzeigen (Mixer sofort, sonst digital ab nächstem Titel)
#   ripfsd.sh audio-autoconf       funktionierende Audio-Einstellungen suchen und in ripfs.conf eintragen
#   ripfsd.sh audio-test           Soundkarte/Geräte für mpg123 testen (Diagnose)
#   ripfsd.sh update               sofort mit GitHub vergleichen (ignoriert updateInterval)
#   ripfsd.sh setup                Programme (tor, ffmpeg, cdparanoia, handbrake, mpg123, ipfs, samba) installieren,
#                                  tor/ipfs/samba prüfen, Samba-Freigabe "ToolIPFS" einrichten
#   ripfsd.sh ytdlp-update         yt-dlp (und ggf. deno) von GitHub installieren bzw. aktualisieren
#
# Konfiguration (ripfs.conf, Format "schluessel:wert"), zusätzlich zu den
# bisherigen Schlüsseln:
#   gatewayLAN:1          Gateway auf 0.0.0.0 statt 127.0.0.1 (Standard: nur lokal)
#   worldWritable:1       chmod 777 statt ug+rwX,o+rX (Standard: kein 777)
#   maxFriendBytes:<n>    Größenlimit je Freund beim Sync (Standard 5 GiB)
#   mirrorURL:<url>       einmalige Spiegelung einer Webseite -> IPNS dieses Knotens (nur bei Automatik aus und restartEngine 0/leer)
#   mirrorLevel:10  mirrorMaxGB:10  mirrorMaxHours:5   Grenzen der Spiegelung (leer = Standard, 0 = unbegrenzt)
#   key:<name>  group:<text>   geheimes Unterverzeichnis für das verbreitete Archiv; group (Text) hat Vorrang, key = md5(group)
#   fetchListHiddenDirs:0 YouTube-Liste: nur sichtbare symbolische Ordner in data/live/ (0, Standard) oder auch reale/versteckte (1)
#   importRetries:3       Wiederholungen für fehlgeschlagene Importe (import-failed/), 0 = keine
#   importRetryMinutes:60 Wartezeit vor jeder Wiederholung
#   updateInterval:<h>    Version mit GitHub vergleichen und bei neuerer Version aktualisieren:
#                         0 = aus, 1 = stündlich, 24 = täglich (Standard)
#   updateRepo:<owner/repo>  updateBranch:main  updateFile:ripfsd.sh
#   Die laufende Version steht zur Information in ~/.ipfs/music/version.txt
#   duckdnsToken:<token>  DuckDNS-Update alle 15 Minuten; Token und Domain müssen gesetzt sein, sonst
#   duckdnsDomain:<name>  wird DuckDNS nicht genutzt (Standard). Domain ohne ".duckdns.org", mehrere mit Komma
#              GitHub-Token (nur für private Repos) in ~/.config/ripfsd/github.token (chmod 600)
#######################################################################

# WICHTIG: bei jeder Änderung im Repo diese Version erhöhen, sonst wird nicht aktualisiert!
RIPFSD_VERSION=1.12.32
SELF=$(readlink -f "${BASH_SOURCE[0]}")

export PATH="$HOME/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/games:/usr/local/games:/snap/bin"

MUSIC="$HOME/.ipfs/music"
CONF="$MUSIC/ripfs.conf"
IPFS=$(command -v ipfs || echo /usr/local/bin/ipfs)
RUN="${TMPDIR:-/tmp}/ripfsd-$(id -u)"        # Locks, Marken, Temporäres - nur für diesen Benutzer
LOGDIR="$MUSIC/logs"                          # alle *.log-Dateien
JS_CID_DEFAULT=QmQ5qc6HsXVf4YDnayvJZKGt5rLzMccrqiLvjrYyX6YXFK
NOTES_CID_DEFAULT=QmbLg6fcvzD4RR9tLgz6qSqac5JYrz1JT5ZC3DGgpKU3fQ
ICON_CID_DEFAULT=QmSjJjEgjXUXGWWPWy19MQHapATexnHGVhS95SqcqS9HKH

CID_RE='^(Qm[1-9A-HJ-NP-Za-km-z]{44}|b[a-z2-7]{50,})$'
PEER_RE='^(12D3Koo[1-9A-HJ-NP-Za-km-z]{40,}|Qm[1-9A-HJ-NP-Za-km-z]{44})$'

F_START="$MUSIC/ipfs-urls.delete-this-file-2-START-AUTOMATION"
F_STOP="$MUSIC/ipfs-urls.delete-this-file-2-STOP-AUTOMATION"
F_SYNC="$MUSIC/.ipfs-urls.delete-this-file-to-sync"
F_YT="$MUSIC/.ipfs-urls.delete-this-file-to-download-from-youtube"
F_ROT_LIST="$MUSIC/ipfs-urls.delete-this-file-to-rotate-fetching-list"
F_ROT_DATA="$MUSIC/ipfs-urls.delete-this-file-to-rotate-data"
F_SNAP="$MUSIC/ipfs-urls.delete-this-file-2-make-server-snapshot"
SEARCH="$MUSIC/ipfs-urls-import-searchlist.txt"
LIST="$MUSIC/ipfs-urls-list.txt"
YTDLP="$HOME/.local/bin/yt-dlp"              # von GitHub installiert und aktuell gehalten (job_ytdlp)
DENO="$HOME/.local/bin/deno"                 # JavaScript-Laufzeit für yt-dlp (YouTube), falls keine andere vorhanden ist
FR="$MUSIC/friends"                          # alles zu Freunden: friends.txt, archive/ (früher friends-archive), global/ (früher global-archive)
FR_LIST="$FR/friends.txt"
FR_ARCH="$FR/archive"
FR_GLOBAL="$FR/global"
OPT="$MUSIC/optical"                         # CDs/, DVDs/ (und .DVDs/ als Arbeitsordner)
TOOLS="$MUSIC/tools"                         # 10s-slices, concat-mp4, convert-2-*, files2dir, mp4-to-jpg, mp4-to-monochrome
EXP="$MUSIC/export"; X_IN="$EXP/input"; X_OUT="$EXP/output"            # früher export / exported
DATA="$MUSIC/data"; D_LIVE="$DATA/live"; D_ONLINE="$DATA/online"; D_OFFLINE="$DATA/offline"   # früher data / data-archive-online / data-archive-offline

#######################################################################
# Hilfsfunktionen
#######################################################################
log() { printf '%s %s\n' "$(date '+%F %T')" "$*"; }

# Wert eines Schlüssels aus ripfs.conf ("schluessel:wert")
cfgv() { sed -n "s/^[[:space:]]*$1[[:space:]]*:[[:space:]]*\([^[:space:]#]*\).*/\1/p" "$CONF" 2>/dev/null | head -n1; }
cfg()  { [ "$(cfgv "$1")" = "$2" ]; }

# Rohwert eines Schlüssels (ganze Zeile nach dem Doppelpunkt, mit Leerzeichen und '#', ohne Rand-Leerzeichen)
cfgraw() { sed -n "s/^[[:space:]]*$1[[:space:]]*:[[:space:]]*//p" "$CONF" 2>/dev/null | head -n1 | sed 's/[[:space:]]*$//'; }

# Geheimes, nirgends verlinktes Unterverzeichnis für das verbreitete Archiv (archive.txt, friends.txt):
# group gesetzt -> key = md5 des Textes (group hat Vorrang); sonst key; beides leer -> kein Unterverzeichnis.
# Ausgabe: der Schlüssel (evtl. leer), Rückgabe 1 bei ungültigem Schlüssel (nur A-Za-z0-9._- , 1-128 Zeichen)
archive_key() {
	local g k; g=$(cfgraw group)
	if [ -n "$g" ]; then k=$(printf '%s' "$g" | md5sum | cut -d' ' -f1); else k=$(cfgraw key); fi
	[ -z "$k" ] && return 0
	[[ $k =~ ^[A-Za-z0-9._-]{1,128}$ && $k != . && $k != .. ]] || return 1
	# group gesetzt: den abgeleiteten Schlüssel auch als key in die ripfs.conf schreiben (nur bei Änderung)
	if [ -n "$g" ] && [ "$(cfgraw key)" != "$k" ]; then set_conf key "$k" && log "key aus group abgeleitet und in ripfs.conf eingetragen: $k" >&2; fi
	printf '%s' "$k"
}

# CID aus ripfs.conf (Schlüssel $1), sonst Standard $2; Schlüssel vorhanden aber leer = deaktiviert
conf_cid() {
	local v
	if grep -qE "^[[:space:]]*$1[[:space:]]*:" "$CONF" 2>/dev/null; then
		v=$(cfgv "$1"); [ -n "$v" ] || return 1
		valid_cid "$v" || { log "$1 in ripfs.conf ist keine gültige CID - ignoriert" >&2; return 1; }
		printf '%s\n' "$v"
	else
		printf '%s\n' "$2"
	fi
}
js_cid()    { conf_cid jsCid "$JS_CID_DEFAULT"; }
notes_cid() { conf_cid notesCid "$NOTES_CID_DEFAULT"; }
icon_cid()  { conf_cid iconCid "$ICON_CID_DEFAULT"; }

valid_cid()  { [[ ${1:-} =~ $CID_RE ]]; }
valid_peer() { [[ ${1:-} =~ $PEER_RE ]]; }

automation_on() { [ ! -e "$F_START" ]; }       # Datei vorhanden = Automatik AUS
import_flag()   { [ -n "$(find "$MUSIC" -maxdepth 1 -name 'ipfs-urls.IMPORT-*' -print -quit 2>/dev/null)" ]; }
recent()        { [ -n "$(find "$1" -type f -mmin "-$2" -print -quit 2>/dev/null)" ]; }   # Datei jünger als N Min.
old_exists()    { [ -n "$(find "$1" -type f -mmin "+$2" -print -quit 2>/dev/null)" ]; }   # Datei älter als N Min.
used_pct()      { df "$HOME/.ipfs" | tail -1 | awk '{print $5}' | tr -dc '0-9'; }
safe_name()     { printf '%s' "$1" | tr -c 'A-Za-z0-9._ -' '_' | sed 's/^\.*//'; }

# Leere Dateien/Ordner ab Tiefe 2 im Musikordner löschen - außer den festen Ordnern der Struktur
# (friends/, optical/CDs, optical/DVDs, export/input, export/output, data/live|online|offline, tools/<Werkzeugordner>)
prune_empty() {
	local a=(-not -path "$FR/*") d
	for d in "$OPT/CDs" "$OPT/DVDs" "$X_IN" "$X_OUT" "$D_LIVE" "$D_ONLINE" "$D_OFFLINE"; do a+=(-not -path "$d"); done
	for d in 10s-slices concat-mp4 convert-2-3d convert-2-mp3 convert-2-mp4 convert-2-x265 files2dir mp4-to-jpg mp4-to-monochrome; do a+=(-not -path "$TOOLS/$d"); done
	find "$MUSIC" -mindepth 2 -empty "${a[@]}" -delete 2>/dev/null
}

# Ordner $1 nach $2 verschieben (liegt $2 schon vor: Inhalt zusammenführen, nichts überschreiben)
mv_dir() {
	local old=$1 new=$2
	[ -d "$old" ] || return 0
	mkdir -p "$(dirname "$new")"
	log "Umzug: ${old#$MUSIC/} -> ${new#$MUSIC/}"
	if [ -e "$new" ]; then find "$old" -mindepth 1 -maxdepth 1 -exec mv -n {} "$new/" \; && rmdir "$old" 2>/dev/null
	else mv -n -- "$old" "$new"; fi
}

# Umzug der Ordner in die neue Struktur: optical/, tools/, export/{input,output}, data/{live,online,offline}
migrate_layout() {
	local n
	mv_dir "$MUSIC/CDs" "$OPT/CDs"; mv_dir "$MUSIC/DVDs" "$OPT/DVDs"; mv_dir "$MUSIC/.DVDs" "$OPT/.DVDs"
	for n in 10s-slices concat-mp4 convert-2-3d convert-2-mp3 convert-2-mp4 convert-2-x265 files2dir mp4-to-jpg mp4-to-monochrome; do
		mv_dir "$MUSIC/$n" "$TOOLS/$n"
	done
	# export -> export/input (der alte Ordner heißt wie der neue Oberordner: über einen Zwischennamen)
	[ -d "$MUSIC/.export.migrating" ] && [ ! -e "$X_IN" ] && { mkdir -p "$EXP"; mv -n -- "$MUSIC/.export.migrating" "$X_IN"; }
	if [ -d "$EXP" ] && [ ! -e "$X_IN" ] && [ ! -e "$X_OUT" ]; then
		log "Umzug: export -> export/input"
		mv -n -- "$EXP" "$MUSIC/.export.migrating" && mkdir -p "$EXP" && mv -n -- "$MUSIC/.export.migrating" "$X_IN"
	fi
	mv_dir "$MUSIC/exported" "$X_OUT"
	# data -> data/live (ebenso über einen Zwischennamen)
	[ -d "$MUSIC/.data.migrating" ] && [ ! -e "$D_LIVE" ] && { mkdir -p "$DATA"; mv -n -- "$MUSIC/.data.migrating" "$D_LIVE"; }
	if [ -d "$DATA" ] && [ ! -e "$D_LIVE" ] && [ ! -e "$D_ONLINE" ] && [ ! -e "$D_OFFLINE" ]; then
		log "Umzug: data -> data/live"
		mv -n -- "$DATA" "$MUSIC/.data.migrating" && mkdir -p "$DATA" && mv -n -- "$MUSIC/.data.migrating" "$D_LIVE"
	fi
	mv_dir "$MUSIC/data-archive-online" "$D_ONLINE"; mv_dir "$MUSIC/data-archive-offline" "$D_OFFLINE"
}

# Default-ripfs.conf anlegen, falls sie fehlt (bestehende Dateien werden nie angefasst)
ensure_conf() {
	[ -e "$CONF" ] && return 0
	mkdir -p "$(dirname "$CONF")" || return 1
	cat > "$CONF.tmp" <<'RIPFS_CONF_EOF'
# ripfs.conf - one setting per line as "key:value"; lines starting with # are comments.

# ======================================================================
# Operation
# ======================================================================

# connect to the global ipfs network (0:no, 1:yes)
ipfs_online_at_startup:1

# start the automatic import at startup (0:no, 1:yes)
start_rips_at_startup:0

# start the automation again when enough disk space is free (usage <= maxSpace) (0:no, 1:yes)
restartEngine:1

# max usage of the disk in percent (1-100); above it the automation is stopped and
# unused ipfs data is cleaned up. Empty or 0 (or a missing config): the automation is
# stopped, nothing else happens.
maxSpace:95

# let the ipfs gateway listen on the LAN too (0:localhost only, 1:LAN)
gatewayLAN:1

# at every start: install missing programs (tor, ffmpeg, cdparanoia, handbrake, mpg123, ipfs, samba, ...)
# and make sure that tor, ipfs and samba are running (needs sudo -n; 0:no, 1:yes)
ensureSystem:1

# samba share "ToolIPFS": the music folder with anonymous (guest) access (0:no, 1:yes)
sambaShare:1

# anonymous users may also write into the share (0:read only, 1:read and write)
sambaGuestWrite:1

# make files world-writable, chmod 777 (0:no: ug+rwX,o+rX; 1:yes)
worldWritable:1

# CID of the javascript files pinned at startup and protected from the cleanup
# (empty value: nothing is pinned)
jsCid:QmQ5qc6HsXVf4YDnayvJZKGt5rLzMccrqiLvjrYyX6YXFK

# ======================================================================
# Dynamic DNS
# ======================================================================

# DuckDNS: the IP address of the domain below is updated every 15 minutes.
# Token or domain empty: DuckDNS is not used.
duckdnsToken:

# DuckDNS domain without ".duckdns.org" (several domains: comma separated)
duckdnsDomain:

# ======================================================================
# Import
# ======================================================================

# use the optical drive (CD/DVD) (0:no, 1:yes)
useOptical:0

# import DVDs after reading (0:no, 1:yes)
autoimport_DVD:1

# import audio CDs after reading (0:no import, 1:import, 2:recognize + import)
autoimport_CD:1

# start the camera (motion) at startup (0:no, 1:yes)
cam_on_at_startup:0

# import the results of the camera (0:no, 1:yes)
autoimport_CAM:1

# import recognized mp3 files (0:no, 1:yes)
importShazam:0

# hand exported data over to the song recognition (0:no, 1:yes)
moveExported:0

# days after which files that the song recognition could not identify (folder mp3-unknown) are deleted
# (empty or 0: never delete; a missing key means 3)
unknownKeepDays:3

# create an mp3 sampler from random songs (0:no, 1:yes)
createMp3Sampler:0

# during the import: create an mp3 from every imported mp4 (0:no, 1:yes)
convertMp4ToMp3:0

# during the import: combine the picture slideshow (show-*.mp4) with the mp3 files into output-show.mp4,
# i.e. put sound to the pictures (0:no, 1:yes)
makeOutputShow:0

# CID of toolipfs.png (cover of the sampler); fetched from ipfs when
# ~/.ipfs/music/toolipfs.png is missing (empty value: never fetch)
notesCid:QmbLg6fcvzD4RR9tLgz6qSqac5JYrz1JT5ZC3DGgpKU3fQ

# list of searches to fetch from YouTube, built from the search lists in ~/.ipfs/music/data:
# 0: only the visible symbolic folders (default), 1: also the real, hidden folders (.<md5>)
fetchListHiddenDirs:0

# failed imports (folder import-failed): number of automatic retries (0: never retry)
importRetries:3

# minutes to wait before each retry
importRetryMinutes:60

# ======================================================================
# YouTube download (gentle: search via ytsearch, pauses between requests and videos)
# ======================================================================

# number of search hits (= max. downloads) per search term
ytHits:10

# pause between requests in seconds
ytSleepRequests:30

# pause between two videos in seconds: random between ytSleepInterval and ytMaxSleepInterval
ytSleepInterval:90
ytMaxSleepInterval:180

# yt-dlp player client (tv, web_safari, mweb, ...); empty (recommended): yt-dlp chooses its own clients.
# "android" is blocked by YouTube (SABR: no formats) - if a set client delivers no formats, the download is
# repeated once with the default clients.
ytPlayerClient:

# yt-dlp is installed from GitHub (~/.local/bin/yt-dlp, SHA-256 checked) and kept up to date.
# check for a newer version every N hours (0: only install when missing, never update)
ytdlpUpdateHours:24

# YouTube needs a JavaScript runtime for yt-dlp: install deno from GitHub when no deno/bun/node>=20/qjs
# is available (0:no, 1:yes)
ytdlpDeno:1

# ======================================================================
# Friends and sharing
# ======================================================================

# get random friends when the friends list is empty (0:no, 1:yes)
randomFriends:1

# get new friends from existing friends and share your list to extend the network (0:no, 1:yes)
shareFriends:1

# share the archive data (0:no, 1:yes)
shareData:1

# optional secret sub directory (not linked anywhere) of the published site in which the archive
# (archive.txt, friends.txt) is shared. Empty: the files are in the main directory.
# Friends only find the archive when they use the same key. Allowed: A-Za-z0-9._- (max. 128)
key:

# optional group / text phrase (primary): when set, key is the md5 of exactly this text
# (without line break); the key above is overwritten with it in this file
group:

# sync friends daily (0:no, 1:yes)
dailySyncFriends:1

# handle data from friends: 0: do nothing; 1: import; 2: export; 3: link to archive
handleFriendsData:0

# max size of data per friend in bytes (0: no limit)
maxFriendBytes:5368709120

# delete data which is already stored at friends when disk space is low (0:no, 1:yes)
cleanFriendsData:0

# ======================================================================
# Website and snapshot
# ======================================================================

# show the archive on the website (0:no, 1:yes)
showArchiveOnline:1

# automatic snapshot (0:no; 1:auto; 2:auto + clean)
autoSnapshot:0

# one-time mirror of a website into ipfs (http/https URL; without protocol https, then http is tried).
# The exact address is the entry point of the IPNS name. It runs when this value is not empty,
# the automation is stopped (file ipfs-urls.delete-this-file-2-START-AUTOMATION exists) and
# restartEngine is 0 or empty. The page is mirrored with "ripfsd.sh web2ipfs <url> --mirror": the IPNS name
# of this node is set to its CID, /tmp/lastId.txt and ipfs-urls-local.html are updated and this value is cleared.
mirrorURL:

# limits of that mirror (empty: the default; 0: no limit)
# maximum link depth from the given address
mirrorLevel:10
# maximum amount of data to download in GB
mirrorMaxGB:10
# maximum duration in hours (what has been downloaded until then is still published)
mirrorMaxHours:5

# CID of icon.png (favicon of the website). Fetched from ipfs when ~/.ipfs/music/icon.png
# is missing, stored in ipfs when it is not there yet (empty value: no icon)
iconCid:QmSjJjEgjXUXGWWPWy19MQHapATexnHGVhS95SqcqS9HKH

# ======================================================================
# Music player
# ======================================================================

# play random music (0:no, 1:yes)
playRandomMusic:1

# fill the random list automatically (0:no, 1:yes)
fillRandomList:1

# audio output module of mpg123 (alsa, pulse, oss, ...); empty: mpg123 chooses itself
audioOutput:

# audio device of mpg123, e.g. plughw:1,0 (empty: system default);
# find a working one with: ripfsd.sh audio-test
audioDevice:

# run mpg123 with sudo (0:no, 1:yes)
playerSudo:1

# digital volume of mpg123 in percent, applies from the next song
# (empty: unchanged = 100 %, 0: mute). Change it with: ripfsd.sh volume 60
audioVolume:

# live control of the digital volume while a song is playing (0:no, 1:yes).
# 1: mpg123 runs in remote mode and takes "ripfsd.sh volume 40" / "+5" / "-5" immediately (also from
# desktop keyboard shortcuts). Experimental; if playback breaks set it back to 0.
audioRemote:0

# ALSA mixer control that is set before every song, e.g. Master or PCM (empty: the mixer is not touched).
# Needs alsa-utils (amixer). If set, "ripfsd.sh volume" changes this mixer instead (takes effect at once).
mixerControl:

# volume of that mixer control in percent (1-100)
mixerVolume:

# sound card number for the mixer (empty: default card)
mixerCard:

# ======================================================================
# Updates (GitHub)
# ======================================================================

# check for a newer ripfsd.sh on GitHub every N hours (0: off, 1: every hour, 24: daily).
# If GitHub has a higher version (RIPFSD_VERSION in the script header), the script is
# downloaded, checked, backed up and replaced.
updateInterval:24

# repository as owner/repo (https://github.com/<owner>/<repo>)
updateRepo:rennschnecke123/ToolIPFS

# branch and path of the script inside the repository
updateBranch:main
updateFile:ripfsd.sh

# Private repository: store a GitHub token in ~/.config/ripfsd/github.token (chmod 600).
# Remember to raise RIPFSD_VERSION in the script with every change you push.
RIPFS_CONF_EOF
	mv -n -- "$CONF.tmp" "$CONF" && {
		fix_perms "$CONF"
		rm -f "$F_STOP"                       # Config fehlte komplett: Automatik stoppen
		log "ripfs.conf fehlte - Default angelegt, Automatik gestoppt: $CONF"
		mkdir -p "$LOGDIR"
		( audio_autoconf_apply >> "$LOGDIR/audio_autoconf.log" 2>&1 & ) 200>&-     # funktionierende Audio-Einstellungen suchen
	}
}

fix_perms() {
	if cfg worldWritable 1; then chmod -R 777 "$1" 2>/dev/null
	else chmod -R ug+rwX,o+rX "$1" 2>/dev/null; fi
}

# Nach jedem Job: alle Einträge der betroffenen Ordner korrigieren, die sich seit dem Jobstart
# geändert haben (ctime, erfasst auch mv/rename). Sudo-Fallback für root-eigene Dateien.
fix_perms_since() {
	local s=$1 d mode=ug+rwX,o+rX; shift
	cfg worldWritable 1 && mode=777
	for d in "$@"; do
		[ -e "$d" ] || continue
		find "$d" -not -type l -cnewer "$s" -exec chmod "$mode" {} + 2>/dev/null \
		|| find "$d" -not -type l -cnewer "$s" -exec sudo -n chmod "$mode" {} + 2>/dev/null
	done
	return 0
}

# Welche Ordner/Dateien ein Job verändern kann (Schlüssel = Jobname in tick/run)
declare -A JOB_DIRS=(
	[fill_random]="$MUSIC/randomPlay"
	[archive]="$D_ONLINE:$D_LIVE"
	[push_list]="$LIST"
	[files2dir]="$TOOLS/files2dir"
	[publish_id]="$MUSIC/ripfs-id.txt"
	[recognize]="$MUSIC/mp3-out:$MUSIC/mp3-unknown:$MUSIC/mp3-in"
	[unknown_cleanup]="$MUSIC/mp3-unknown"
	[mark_import]="$MUSIC/import:$D_LIVE"
	[cam_import]="$MUSIC/import"
	[clean_filenames]="$MUSIC/clean-filenames"
	[slices]="$TOOLS/10s-slices"
	[concat_mp4]="$TOOLS/concat-mp4"
	[data2web]="$MUSIC/data2web"
	[friends]="$FR:$MUSIC/import:$X_IN:$D_ONLINE"
	[friends_reset]="$FR_ARCH"
	[autofriends]="$FR"
	[random_friends]="$FR"
	[create_all]="$MUSIC/import"
	[monochrome]="$TOOLS/mp4-to-monochrome"
	[convert_3d]="$TOOLS/convert-2-3d"
	[convert_x265]="$TOOLS/convert-2-x265"
	[convert_mp3]="$TOOLS/convert-2-mp3"
	[convert_mp4]="$TOOLS/convert-2-mp4"
	[snapshot]="$MUSIC/snapshot"
	[backup]="$MUSIC/data-backups"
	[snapshot_import]="$MUSIC/snapshot-import"
	[import_shazam]="$MUSIC/import:$MUSIC/mp3-out"
	[dvd]="$OPT/DVDs"
	[cd]="$OPT/CDs"
	[dvd_move]="$MUSIC/import:$OPT/DVDs"
	[cd_move]="$MUSIC/import:$MUSIC/mp3-in:$OPT/CDs"
	[move_exported]="$MUSIC/mp3-in:$X_OUT"
	[export]="$X_OUT:$X_IN"
	[space]="$MUSIC/delete-from-ipfs"
	[list_build]="$LIST"
	[list_rotate]="$MUSIC/import"
	[from_yt]="$LIST:$SEARCH"
	[yt_fetch]="$MUSIC/.import:$SEARCH"
	[import_prepare]="$MUSIC/.import"
	[stop_button]="$F_START:$F_STOP:$F_ROT_LIST:$F_ROT_DATA"
	[motion_start]="$MUSIC/START-MOTION"
	[motion_stop]="$MUSIC/STOP-MOTION"
	[motion_init]="$MUSIC/START-MOTION:$MUSIC/STOP-MOTION"
	[nosync]="$MUSIC/ipfs-urls.nosync"
	[links_data]="$D_LIVE"
	[links_archive]="$D_ONLINE"
	[update]="$MUSIC/script-backups:$MUSIC/.update-last-check"
	[ytdlp]="$MUSIC/.ytdlp-last-check"
	[mirror]="$MUSIC/ipfs-urls-local.html"
	[fetch_notes]="$MUSIC/toolipfs.png"
	[fetch_js]="$MUSIC/toolipfs.js"
	[fetch_icon]="$MUSIC/icon.png"
	[stage1]="$MUSIC/.import:$SEARCH"
	[retry_failed]="$MUSIC/.import:$SEARCH:$MUSIC/import-failed"
	[import_run]="$MUSIC"
	[mp4jpg]="$TOOLS/mp4-to-jpg"
)

# Befehl ausführen, danach fix_perms_since auf die Ordner des Jobs ($1 = Schlüssel in JOB_DIRS)
perm_job() {
	local n=$1 s="$RUN/stamp.$1" rc dirs=(); shift
	touch -d '1 second ago' "$s"
	"$@"; rc=$?
	IFS=: read -ra dirs <<< "${JOB_DIRS[$n]:-}"
	[ "${#dirs[@]}" -gt 0 ] && fix_perms_since "$s" "${dirs[@]}"
	return $rc
}

urlenc() {
	local s=$1 i c out=
	for ((i=0; i<${#s}; i++)); do
		c=${s:i:1}
		case $c in [A-Za-z0-9._~+-]) out+=$c ;; *) out+=$(printf '%%%02X' "'$c") ;; esac
	done
	printf '%s' "$out"
}

# alle Dateien unter $2 in den Ordner $1 verschieben, ohne etwas zu überschreiben
flatten_into() {
	local t=$1 root=$2 f b dest n
	find "$root" -type f -print0 | while IFS= read -r -d '' f; do
		[ "$(dirname "$f")" = "$t" ] && continue
		b=$(basename "$f"); dest="$t/$b"; n=1
		if [ "$b" = ipfs-urls.txt ] && [ -e "$dest" ]; then rm -f -- "$f"; continue; fi  # schon zusammengeführt
		while [ -e "$dest" ]; do dest="$t/${n}_$b"; n=$((n+1)); done
		mv -n -- "$f" "$dest"
	done
}

disc_present() {
	cfg useOptical 1 || return 1          # useOptical:0 in ripfs.conf = Laufwerk nicht anfassen
	[ -b /dev/sr0 ] || return 1
	command -v udevadm >/dev/null 2>&1 || return 0
	udevadm info -q property -n /dev/sr0 2>/dev/null | grep -q '^ID_CDROM_MEDIA=1'
}

# m3u-Zeilen nur erlauben, wenn sie http(s) oder lokale Dateien unter MUSIC sind
m3u_filter() { grep -E "^(#|https?://|$MUSIC/)" | grep -v '\.\./'; }

#######################################################################
# Eingebettete Werkzeuge
#######################################################################

# ---- symbolizer (läuft immer in eigener Subshell: exit beendet nur ihn) ----
symbolizer() (

#############################################
# syntax:
# symbolizer <from> <to> [mode] [timeout]
#
# possible override modes
# - archive
# - rsync
# - snap
# - rebuild
#
#############################################
# by R.Rusch, Berlin 2020
# Contact: https://keybase.io/reinerrusch
#############################################


from=$1
to=$2
omode=$3
timeout=$4
mode=""
restricted=0

FREETO=$(df $to | tail -1 | awk '{print $5}' | cut -d'%' -f1)
FREEFROM=$(df $from | tail -1 | awk '{print $5}' | cut -d'%' -f1)

if [ "$omode" != "" ] && [ "$omode" != "archive" ] && [ "$omode" != "rsync" ] && [ "$omode" != "snap" ] && [ "$omode" != "rebuild" ] && [ "$omode" != "safe" ] && [ "$omode" != "blackhole" ] && [ "$omode" != "justLink" ] && [ "$omode" != "alternate" ];
then
	echo "unknown mode $omode"
	exit 0
fi

if [ "$timeout" == "" ];
then
	timeout=3600
fi



if [ "$from" == "" ] || [ "$to" == "" ];
then
	echo ""
	echo "Syntax:"
	echo "symbolizer <from> <to> [mode] [timeout]"
	echo ""
	echo "possible override modes:"
	echo "- archive"
	echo "- rsync"
	echo "- snap"
	echo "- rebuild"
	echo "- safe"
	echo "- blackhole"
	echo "- justLink"
	echo "- alternate"


        exit 0
else
        from=$(readlink -f "$from")
        to=$(readlink -f "$to")
        echo "$from -> $to"
        if [ "$from" = "/" ] || [ "$to" = "/" ]; then echo "refusing to work on /" >&2; exit 1; fi
fi


# Test if available
if [ ! -d "$from" ]; then
    echo "$from doesn't exist or isn't a directory"
    exit 1
fi
if [ ! -d "$to" ]; then
    echo "$to doesn't exist or isn't a directory"
    exit 1
fi

if [ "$omode" == "safe" ];
then
	restricted=1
	omode="safe"
	mode="safe"
fi

if [ "$omode" == "" ];
then
	omode="default";
	mode="default";

fi


if [ "$omode" == "alternate" ];
then
	if [ "$FREEFROM" -lt "80" ] && [ "$FREETO" -lt "80" ];
	then
		mode="rsync"
	else
		if [ "$FREETO" -lt "90" ];
		then
			mode='archive'
		else			
			mode='snap'
		fi
	fi
fi

if [ ! -e "$from"/.archive ] && [ ! -e "$from"/.snap ] && [ "$omode" == "safe" ];
then
	if [ ! -e "$from"/.rebuild ];
	then
        	touch "$from"/.archive >/dev/null 2>&1
	        touch "$from"/.snap >/dev/null 2>&1
	else
		rm "$from"/.rebuild >/dev/null 2>&1
	fi
fi


# modes
if [ "$omode" == "safe" ];
then
	#archive
	if [ -e "$from"/.archive ] && [ ! -e "$from"/.snap ];
	then
		mode="archive"
	fi

	#rsync
        if [ -e "$from"/.archive ] && [ -e "$from"/.snap ];
        then
		mode="rsync"
	fi
	
	#snap
        if [ ! -e "$from"/.archive ] && [ -e "$from"/.snap ];
        then
		mode="snap"
	fi

	#rebuild
        if [ ! -e "$from"/.archive ] && [ ! -e "$from"/.snap ] && [ -e "$from"/.rebuild ];
        then
		mode="rebuild"
        fi
else 
	if [ "$mode" == "" ];
	then
		mode="$omode"
	fi
fi


# do it!


# remove garbage
find "$from"/ -xtype l -delete >/dev/null 2>&1 &


# status file
#echo "Mode: " $mode > "$from"/.syncStatus
#echo "Job startet: " $(date) >> "$from"/.syncStatus



# rebuild mode
if [ "$mode" == "rebuild" ] && [ "$restricted" -eq "0" ];
then
	echo "Mode: rebuild"
	if [ "$omode" == "" ];
	then
		touch "$from"/.archive >/dev/null 2>&1
	touch "$from"/.snap >/dev/null 2>&1
	fi
	find "$from" -type l -print -exec cp "{}" "{}.tmp" \; -exec mv "{}.tmp" "{}" \; 
	# status file
#	echo "Job finished: " $(date) >> "$from"/.syncStatus
	exit 0
fi
	
# snap mode
if [ "$mode" == "snap" ] && [ $restricted -eq 0 ];
then
	echo "Mode: snap"
	# Schutz: leere/nicht eingehängte Quelle würde das Ziel per --delete leeren
	if [ -z "$(find "$from" -mindepth 1 -not -name '.*' -print -quit)" ]; then
		echo "snap: source $from is empty/not mounted - abort (no --delete)" >&2
		exit 1
	fi
	rsync -rP --size-only --safe-links --delete --max-delete="${SYMBOLIZER_MAX_DELETE:-500}" "$from"/ "$to"/ || { echo "snap: rsync failed" >&2; exit 1; }
	rm "$from"/.snap >/dev/null 2>&1
	# status file
#	echo "Job finished: " $(date) >> "$from"/.syncStatus
	exit 0
fi
        
	
# archive mode
if [ "$mode" == "archive" ];
then
	echo "Mode: archive"
	timeout -k $timeout -s 9 $timeout rsync -rP --size-only --safe-links --size-only --remove-source-files "$from"/* "$to"/ 
	cp -vans  "$to"/* "$from"/ 
	# status file
#	echo "Job finished: " $(date) >> "$from"/.syncStatus
	exit 0
fi
	
# rsync mode	
if [ "$mode" == "rsync" ];
then
	echo "Mode: rsync"
	rsync -rP --size-only --safe-links --size-only "$from"/* "$to"/ 
	# status file
#	echo "Job finished: " $(date) >> "$from"/.syncStatus
	exit 0
fi

# blackhole mode
if [ "$mode" == "blackhole" ];
then
        echo "Mode: blackhole"
	find "$from" -type l -delete >/dev/null 2>&1
        rsync -rP --size-only --safe-links --size-only --remove-source-files "$from"/* "$to"/
	find "$from" -type d -mindepth 1 -empty -delete >/dev/null 2>&1
        # status file
#        echo "Job finished: " $(date) >> "$from"/.syncStatus
        exit 0
fi

# justLink mode  
if [ "$mode" == "justLink" ];
then
        echo "Mode: justLink"
        cp -vans  "$to"/* "$from"/ 
        # status file
#        echo "Job finished: " $(date) >> "$from"/.syncStatus
        exit 0
fi

# default mode
if [ "$mode" == "default" ];
then
	echo "Step 1"
        echo "Mode: rsync"
#	echo "Step 1" >> "$from"/.syncStatus
#	echo "Mode: rsync" >> "$from"/.syncStatus
        rsync -rP --size-only --safe-links --size-only "$from"/* "$to"/
#	echo "Step 1 finished: " $(date) >> "$from"/.syncStatus
	echo "Step 2"
	echo "Mode: archive"
#	echo "Step 2" >> "$from"/.syncStatus
#        echo "Mode: archive" >> "$from"/.syncStatus
	timeout -k $timeout -s 9 $timeout rsync -rP --size-only --safe-links --size-only --remove-source-files "$from"/* "$to"/
        cp -vans  "$to"/* "$from"/ 
#	echo "Step 2 finished: " $(date) >> "$from"/.syncStatus

        exit 0
fi
)

# ---- mergeMP4.sh ----
# Fingerabdruck einer Datei (Video + Audio) mit EINEM ffprobe-Aufruf
function _fingerprint() {
  ffprobe -v error \
    -show_entries stream=codec_type,codec_name,width,height,r_frame_rate,pix_fmt,sample_aspect_ratio,sample_rate,channels \
    -of compact=p=0 "$1" 2>/dev/null </dev/null |
    awk '/codec_type=video/ && !v {print; v=1} /codec_type=audio/ && !a {print; a=1}' | sort
}
export -f _fingerprint

# Pfad für concat-Liste absolut machen und maskieren
function _concat_line() {
  local f="$1"
  case "$f" in
    /*) ;;
    *) f="$PWD/$f" ;;
  esac
  printf "file '%s'\n" "${f//\'/\'\\\'\'}"
}

_mergemp4_impl() {
  local copy_mode="auto"
  local target_w="" target_h="" target_fps=""

  # Flags an beliebiger Stelle erlauben: --copy, --encode, --width N, --height N, --fps N
  local args=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --copy) copy_mode=1; shift ;;
      --encode) copy_mode=0; shift ;;
      --width) target_w="${2:-}"; shift 2 ;;
      --height) target_h="${2:-}"; shift 2 ;;
      --fps) target_fps="${2:-}"; shift 2 ;;
      *) args+=("$1"); shift ;;
    esac
  done
  set -- ${args[@]+"${args[@]}"}

  if [ $# -eq 1 ]; then
    echo "Nur eine Datei angegeben, nichts zu tun." >&2
    return 1
  fi

  local outputfile="output.mp4"
  local inputfiles=()

  if [ $# -eq 0 ]; then
    # ohne Argumente: alle mp4 im aktuellen Verzeichnis (natural order),
    # aber ohne die Ausgabedatei eines früheren Laufs
    while IFS= read -r -d '' f; do
      [ "$f" = "./$outputfile" ] && continue
      inputfiles+=("$f")
    done < <(find . -maxdepth 1 -type f -iname '*.mp4' -print0 | sort -zV)
  elif [ $# -eq 2 ]; then
    inputfiles=("$1" "$2")
  else
    outputfile="${@: -1}"
    inputfiles=("${@:1:$#-1}")
  fi

  if [ ${#inputfiles[@]} -lt 2 ]; then
    echo "Zu wenige Eingabedateien gefunden (mindestens 2 nötig)." >&2
    return 1
  fi

  local f
  for f in "${inputfiles[@]}"; do
    if [ ! -f "$f" ]; then
      echo "Datei nicht gefunden: $f" >&2
      return 1
    fi
  done

  if ! command -v ffmpeg >/dev/null 2>&1; then
    echo "ffmpeg ist nicht installiert." >&2
    return 1
  fi

  local n=${#inputfiles[@]}
  echo "Merge ($n Dateien) -> $outputfile"
  printf '  - %s\n' "${inputfiles[@]}"

  WORK_DIR=$(mktemp -d)
  if [ -z "$WORK_DIR" ] || [ ! -d "$WORK_DIR" ]; then
    echo "Konnte kein temporäres Verzeichnis anlegen." >&2
    return 1
  fi
  local listfile="$WORK_DIR/list.txt"
  : > "$listfile"

  # Automatische Erkennung: stimmen Video- und Audio-Parameter aller
  # Eingabedateien überein? Nur dann ist reiner Stream-Copy sicher.
  if [ "$copy_mode" = "auto" ]; then
    local ref formats_match=1 jobs
    jobs=$(nproc 2>/dev/null || echo 4)
    echo "Formatprüfung ($n Dateien, $jobs parallel) ..."
    ref=$(_fingerprint "${inputfiles[0]}")
    export REF_FP="$ref"
    if [ -n "$(printf '%s\0' "${inputfiles[@]:1}" |
         xargs -0 -n1 -P "$jobs" bash -c '[ "$(_fingerprint "$1")" = "$REF_FP" ] || echo x' _ 2>/dev/null |
         head -n1)" ]; then
      formats_match=0
    fi

    if [ "$formats_match" -eq 1 ]; then
      echo "Formatprüfung: alle Dateien identisch  -> Stream-Copy"
      copy_mode=1
    else
      echo "Formatprüfung: Dateien unterscheiden sich -> Re-Encode mit Normalisierung"
      copy_mode=0
    fi
  fi

  local status i

  if [ "$copy_mode" -eq 1 ]; then
    # Stream-Copy via concat-Demuxer. Vorher jede Datei per schnellem Remux
    # bereinigen (kein Re-Encode), das behebt unvollständig geschriebene
    # Container (fehlendes moov-Atom) und Timestamp-Probleme.
    for (( i=0; i<n; i++ )); do
      local src="${inputfiles[$i]}"
      local clean="$WORK_DIR/$(printf '%05d' "$i").mp4"
      CUR="$((i+1))/$n Remux: $src"
      echo "[$((i+1))/$n] Remux: $src"
      if ffmpeg -nostdin -y -v error -err_detect ignore_err -fflags +genpts+igndts \
           -i "$src" -c copy "$clean" </dev/null \
         && [ -s "$clean" ]; then
        _concat_line "$clean" >> "$listfile"
      else
        echo "Hinweis: Remux von '$src' fehlgeschlagen, verwende Originaldatei." >&2
        _concat_line "$src" >> "$listfile"
      fi
    done
  else
    # Zielformat ermitteln (aus dem ersten Input, falls nicht per Flag gesetzt)
    if [ -z "$target_w" ] || [ -z "$target_h" ]; then
      local dims
      dims=$(ffprobe -v error -select_streams v:0 \
        -show_entries stream=width,height \
        -of csv=p=0:s=x "${inputfiles[0]}" </dev/null)
      target_w="${target_w:-${dims%x*}}"
      target_h="${target_h:-${dims#*x}}"
    fi
    if [ -z "$target_fps" ]; then
      local rawfps
      rawfps=$(LC_ALL=C ffprobe -v error -select_streams v:0 \
        -show_entries stream=r_frame_rate \
        -of csv=p=0 "${inputfiles[0]}" </dev/null)
      # r_frame_rate kommt als Bruch, z.B. "30000/1001" -> auf ganze fps runden
      target_fps=$(LC_ALL=C awk -F/ '{ if ($2=="") print $1; else printf "%.0f", $1/$2 }' <<< "$rawfps")
    fi

    if [ -z "$target_w" ] || [ -z "$target_h" ] || [ -z "$target_fps" ]; then
      echo "Konnte Zielauflösung/fps nicht ermitteln (ffprobe-Fehler?)." >&2
      return 1
    fi

    echo "Zielformat: ${target_w}x${target_h} @ ${target_fps}fps"

    local vf="scale=${target_w}:${target_h}:force_original_aspect_ratio=decrease,"
    vf+="pad=${target_w}:${target_h}:(ow-iw)/2:(oh-ih)/2:color=black,"
    vf+="setsar=1,fps=${target_fps},format=yuv420p"
    local af="aresample=48000:async=1:first_pts=0,aformat=sample_fmts=fltp:channel_layouts=stereo,apad"

    # Jede Datei einzeln auf das Zielformat bringen. Immer mit -nostdin und
    # </dev/null, damit ffmpeg nie auf Tastatureingaben wartet.
    for (( i=0; i<n; i++ )); do
      local src="${inputfiles[$i]}"
      local seg="$WORK_DIR/$(printf '%05d' "$i").mkv"
      local has_audio
      has_audio=$(LC_ALL=C ffprobe -v error -select_streams a -show_entries stream=index \
        -of csv=p=0 "$src" </dev/null)

      CUR="$((i+1))/$n Encode: $src"
      echo "[$((i+1))/$n] Encode: $src"
      local audio_in=() amap=() ain=()
      if [ -n "$has_audio" ]; then
        amap=(-map 0:v:0 -map 0:a:0 -af "$af" -shortest)
      else
        # Keine Audiospur: stille Quelle, -shortest beendet mit dem Video
        echo "Hinweis: $src hat keine Audiospur - erzeuge Stille."
        ain=(-f lavfi -i "anullsrc=channel_layout=stereo:sample_rate=48000")
        amap=(-map 0:v:0 -map 1:a:0 -shortest)
      fi

      ffmpeg -nostdin -y -loglevel error -stats \
        -fflags +genpts -err_detect ignore_err \
        -i "$src" ${ain[@]+"${ain[@]}"} \
        -vf "$vf" "${amap[@]}" \
        -c:v libx264 -preset ultrafast -crf 18 \
        -g 48 -keyint_min 48 -sc_threshold 0 \
        -c:a pcm_s16le -ar 48000 -ac 2 \
        "$seg" </dev/null
      status=$?
      if [ $status -ne 0 ] || [ ! -s "$seg" ]; then
        echo "Fehler beim Encodieren von '$src' (ffmpeg exit code: $status)" >&2
        return 1
      fi
      _concat_line "$seg" >> "$listfile"
    done
  fi

  CUR="Zusammenfügen"
  echo "Füge zusammen -> $outputfile"
  if [ "$copy_mode" -eq 1 ]; then
    ffmpeg -nostdin -y -loglevel warning \
      -f concat -safe 0 -i "$listfile" \
      -c copy -movflags +faststart "$outputfile" </dev/null
  else
    # Video unverändert übernehmen, Audio einmalig durchgehend nach AAC
    # codieren (verhindert Timestamp-Sprünge an den Dateigrenzen).
    ffmpeg -nostdin -y -loglevel warning \
      -f concat -safe 0 -i "$listfile" \
      -c:v copy -c:a aac -b:a 192k -ar 48000 -ac 2 \
      -movflags +faststart "$outputfile" </dev/null
  fi
  status=$?

  if [ $status -eq 0 ] && [ -s "$outputfile" ]; then
    echo "$outputfile created"
  else
    echo "Fehler beim Erstellen von $outputfile (ffmpeg exit code: $status)" >&2
    return 1
  fi
}

mergemp4() (
	set -uo pipefail
	shopt -s nocaseglob nullglob
	WORK_DIR=""; CUR=""
	cleanup() { [ -n "${WORK_DIR:-}" ] && rm -rf "$WORK_DIR"; return 0; }
	trap cleanup EXIT
	trap 'echo "Abgebrochen (bei: ${CUR:-Start})." >&2; exit 130' INT TERM HUP
	_mergemp4_impl "$@"
)

# ---- makeMonochromMP4 (mit Ton, ohne 30-fps-JPG-Flut, ohne Re-Pick-Fehler) ----
makeMonochromMP4() (
	find . -maxdepth 1 -type f -iname '*.mp4' -not -name '*monochrome*' -not -name '*color*' -print0 \
	| while IFS= read -r -d '' file; do
		file=${file#./}
		tmp=$(mktemp -d ./.mono.XXXXXX) || continue
		fps=$(ffprobe -v error -select_streams v:0 -show_entries stream=r_frame_rate -of csv=p=0 "$file" </dev/null \
			| awk -F/ '{ if ($2=="" || $2==0) print $1; else printf "%.3f", $1/$2 }')
		[ -n "$fps" ] || fps=30
		IM=(mogrify -limit memory 1GiB -limit map 2GiB -limit disk 8GiB)
		if ffmpeg -nostdin -y -v error -i "$file" -q:v 2 "$tmp/image_%08d.jpg" \
		&& find "$tmp" -name 'image_*.jpg' -print0 | xargs -0 -r -n 100 -P "$(nproc)" "${IM[@]}" -monochrome \
		&& find "$tmp" -name 'image_*.jpg' -print0 | xargs -0 -r -n 100 -P "$(nproc)" "${IM[@]}" -dither FloydSteinberg -remap pattern:gray50 \
		&& ffmpeg -nostdin -y -v error -framerate "$fps" -i "$tmp/image_%08d.jpg" -i "$file" \
			-map 0:v -map '1:a?' -c:v libx265 -pix_fmt yuv420p -tag:v hvc1 -c:a copy -shortest "$tmp/out.mp4" \
		&& [ -s "$tmp/out.mp4" ]; then
			mv -n -- "$tmp/out.mp4" "$file-monochrome.mp4" && mv -n -- "$file" "$file-color.mp4"
		else
			echo "FEHLER bei $file" >&2
		fi
		rm -rf "$tmp"
	done
)

# ---- web2ipfs: Webseite spiegeln und in IPFS ablegen ----
#   web2ipfs <url|site> [--silent] [--mirror]
#   Ohne Protokoll wird erst https, dann http versucht. Grenzen aus ripfs.conf: mirrorLevel, mirrorMaxGB, mirrorMaxHours
#   (leer = Standard 10 / 10 / 5, 0 = unbegrenzt). --silent: wget-Ausgabe nicht anzeigen (steht in logs/mirror_wget.log).
#   --mirror: veröffentlicht die CID unter dem IPNS-Namen dieses Knotens und aktualisiert /tmp/lastId.txt sowie
#   ipfs-urls-local.html. Rückgabe 0 = ok, 1 = Fehler.
web2ipfs() (
	url=${1:-}; shift 2>/dev/null; silent=0; mirror=0
	for a in "$@"; do case $a in --silent) silent=1 ;; --mirror) mirror=1 ;; esac; done
	[ -n "$url" ] || { echo "Aufruf: ripfsd.sh web2ipfs <url|site> [--silent] [--mirror]" >&2; exit 1; }
	mkdir -p "$MUSIC" "$LOGDIR" "$RUN"
	re_hp='^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?(:[0-9]{1,5})?(/[A-Za-z0-9._~%/?=&+,@:-]*)?$'
	# ohne Protokoll: erst https, dann http ausprobieren
	if ! [[ $url == *://* ]]; then
		hp=${url#//}
		if ! [[ $hp =~ $re_hp ]] || [[ $hp == *..* ]]; then log "Adresse ungültig: ${url:0:80}"; exit 1; fi
		found=""
		for proto in https http; do
			if curl -fsSIL --max-time 30 -o /dev/null "$proto://$hp" 2>/dev/null \
			|| curl -fsSL --max-time 30 -o /dev/null "$proto://$hp" 2>/dev/null; then found=$proto; break; fi
		done
		[ -n "$found" ] || { log "Adresse ohne Protokoll: weder https noch http erreichbar ($hp)"; exit 1; }
		url="$found://$hp"
		log "Adresse ohne Protokoll: $found erkannt -> $url"
	fi
	re_url='^https?://[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?(:[0-9]{1,5})?(/[A-Za-z0-9._~%/?=&+,@:-]*)?$'
	if ! [[ $url =~ $re_url ]] || [[ $url == *..* ]]; then
		log "Keine gültige http(s)-Adresse: ${url:0:80}"; exit 1
	fi
	work=$(mktemp -d "$MUSIC/.mirror.XXXXXX") || exit 1
	trap 'rm -rf "$work"' EXIT
	cd "$work" || exit 1
	log "Spiegelung von $url startet"
	# gleiche wget-Schalter wie job_snapshot (ohne Host-Ordner, -nH); die Seite landet in $work/site/
	# Grenzen aus der Config (leer/fehlt = Standard, 0 = unbegrenzt)
	lvl=$(cfgv mirrorLevel | tr -dc '0-9'); lvl=$((10#${lvl:-10}))
	gb=$(cfgv mirrorMaxGB | tr -dc '0-9');  gb=$((10#${gb:-10}))
	hrs=$(cfgv mirrorMaxHours | tr -dc '0-9'); hrs=$((10#${hrs:-5}))
	tmo=(); [ "$hrs" -gt 0 ] && tmo=(timeout "$((hrs * 3600))")
	log "Grenzen: Ebenen $([ "$lvl" -gt 0 ] && echo "$lvl" || echo unbegrenzt), Größe $([ "$gb" -gt 0 ] && echo "$gb GB" || echo unbegrenzt), Zeit $([ "$hrs" -gt 0 ] && echo "$hrs h" || echo unbegrenzt)"
	# Gateway-Adresse (/ipfs/<CID>/... bzw. /ipns/<Name>/...): nur "ipfs"/"ipns" entfällt (--cut-dirs=1). Die Spiegelung beginnt
	# im Ordner <CID>/ direkt in $work (ohne site/); Links auf andere CIDs (/ipfs/<andere CID>/...) liegen daneben, wie im Gateway.
	# Alle anderen Adressen landen in $work/site/.
	cutn=0; base=site; gp=${url#*://}; gp=/${gp#*/}
	if [[ $gp =~ ^/(ipfs|ipns)/[^/?]+ ]]; then
		cutn=1; base=""; log "Gateway-Adresse: Spiegelung beginnt im Ordner <$(printf '%s' "${gp#/*/}" | cut -d/ -f1)>/ (--cut-dirs=1, ohne site/)"
	fi
	# localhost -> 127.0.0.1: der Gateway leitet "localhost" auf eine Subdomain (<CID>.ipfs.localhost) um. wget folgt dem nicht
	# (anderer Host, kein Rekursieren, Name oft nicht auflösbar). job_snapshot nutzt aus demselben Grund 127.0.0.1.
	wurl=$url; hostport=${url#*://}; hostport=${hostport%%/*}; hn=${hostport%%:*}
	if [ "$hn" = localhost ] || [[ $hn == *.localhost ]]; then
		wurl="${url%%://*}://127.0.0.1${hostport#"$hn"}${url#*://"$hostport"}"
		log "Adresse für wget: $wurl (statt $hn, weil der Gateway $hn auf eine Subdomain umleitet)"
	fi
	wopts=(-w 0 -e robots=off -U "Mozilla/4.0 (compatible; MSIE 6.0; Windows NT 5.1; SV1)"
	       -m --convert-links --page-requisites -nH --cut-dirs="$cutn" --level="$([ "$lvl" -gt 0 ] && echo "$lvl" || echo inf)"
	       --quota="$([ "$gb" -gt 0 ] && echo "${gb}g" || echo inf)" -P "$work${base:+/$base}")
	[ "${WEB2IPFS_INSECURE:-0}" = 1 ] && wopts+=(--no-check-certificate)
	if [ "$silent" = 1 ]; then "${tmo[@]}" wget "${wopts[@]}" "$wurl" >> "$LOGDIR/mirror_wget.log" 2>&1; rc=$?
	else "${tmo[@]}" wget "${wopts[@]}" "$wurl" 2>&1 | tee -a "$LOGDIR/mirror_wget.log"; rc=${PIPESTATUS[0]}; fi
	[ "$rc" -eq 124 ] && log "Zeitlimit von $hrs h erreicht - die bis dahin geladenen Daten werden veröffentlicht"
	nfiles=$(find "$work${base:+/$base}" -type f 2>/dev/null | wc -l); kb=$(du -sk "$work${base:+/$base}" 2>/dev/null | cut -f1)
	log "wget beendet (rc=$rc): $nfiles Datei(en), ${kb:-0} KB"
	if [ "$rc" -ne 0 ] && [ "$rc" -ne 124 ]; then
		log "wget-Meldungen (Ende von mirror_wget.log): $(tail -n 3 "$LOGDIR/mirror_wget.log" 2>/dev/null | tr '\n' '|' | cut -c1-300)"
	fi
	if [ -z "$(find "$work${base:+/$base}" -type f -print -quit 2>/dev/null)" ]; then
		log "Spiegelung fehlgeschlagen: nichts geladen von $url (siehe mirror_wget.log)"; exit 1
	fi
	# Einstiegspunkt ist die genau angegebene Adresse: index.html im Wurzelordner leitet nach <CID>/... bzw. site/... weiter
	# (wie bei job_snapshot liegt eine index.html im Wurzelordner; die Seite selbst bleibt unverändert darunter)
	path=${url#*://}; path=${path#"${path%%/*}"}; path=${path%%#*}          # Pfadanteil nach dem Host
	if [ "$cutn" -gt 0 ]; then                                               # wie wget: die ersten cutn Pfadteile entfallen
		rem=${path#/}
		for ((i=0; i<cutn; i++)); do if [[ $rem == */* ]]; then rem=${rem#*/}; else rem=""; fi; done
		path=${rem:+/$rem}
	fi
	entry=""
	for p in "$path" "$(pdec "$path")"; do
		if [ -z "$p" ] || [ "$p" = "/" ]; then cands=("index.html" "index.htm")
		elif [[ $p == */ ]]; then cands=("${p#/}index.html" "${p#/}index.htm")
		else cands=("${p#/}" "${p#/}.html" "${p#/}/index.html"); fi
		for c in "${cands[@]}"; do [ -f "$work${base:+/$base}/$c" ] && { entry="${base:+$base/}$c"; break 2; }; done
	done
	if [ -n "$entry" ]; then
		enc=$(path_enc "$entry")
		cat > "$work/index.html" <<EOH
<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>ToolIPFS</title>
<meta http-equiv="refresh" content="0; url=$enc"><script>location.replace("$enc");</script></head>
<body><a href="$enc">$enc</a></body></html>
EOH
		log "Einstiegspunkt: $entry"
	else
		log "Einstiegspunkt der Adresse nicht gefunden - der Wurzelordner wird veröffentlicht"
	fi
	cid=$("$IPFS" add -rQ "$work" 2>/dev/null | tail -n1)
	valid_cid "$cid" || { log "Spiegelung: ipfs add fehlgeschlagen"; exit 1; }
	# --mirror: IPNS dieses Knotens setzen; danach lastId.txt, ipfs-urls-local.html und Schutz vor der Pin-Bereinigung
	if [ "$mirror" = 1 ]; then
		timeout 600 "$IPFS" name publish --allow-offline "$cid" >/dev/null 2>&1 \
			|| { log "Spiegelung: ipfs name publish fehlgeschlagen ($cid)"; exit 1; }
		log "IPNS dieses Knotens zeigt auf $cid"
	fi
	touch "$LOGDIR/ipfs-ids.log"; grep -qxF "$cid" "$LOGDIR/ipfs-ids.log" || echo "$cid" >> "$LOGDIR/ipfs-ids.log"
	echo "$cid" > /tmp/lastId.txt                                            # wie bei der Website-Veröffentlichung (job_snapshot liest sie)
	if [ "$mirror" = 1 ]; then
		# ipfs-urls-local.html (Weiterleitung auf die lokale Website wie in b2i_publish) zeigt jetzt auf die gespiegelte Seite
		tgt="http://$HOSTNAME:8080/ipfs/$cid/"; [ -n "$entry" ] && tgt="${tgt}index.html"
		printf '<html><head><script>if (window.location.href != "%s") {window.location.href = "%s";}</script></head><body style="background-color: rgba(50,50,50, 1.0)"><a href="%s"></a></body></html>\n' "$tgt" "$tgt" "$tgt" > "$MUSIC/.ipfs-urls-local.html.tmp" \
			&& mv -f "$MUSIC/.ipfs-urls-local.html.tmp" "$MUSIC/ipfs-urls-local.html" && log "ipfs-urls-local.html zeigt auf $tgt"
		echo "$cid" >> "$MUSIC/.mirror.cid"                                  # gespiegelte Seiten bleiben von der Bereinigung verschont
	fi
	echo "http://localhost:8080/ipfs/$cid https://ipfs.io/ipfs/$cid"
)

#######################################################################
# backup2ipfs (integriert): nur "rebuild" und "move".
# Entfallen: pin/redundancy/clean/daemon/delete/import/copy, gpg-Modus, QR-Code,
# Tor-Host, firefox-Start, ZIP, sshpass (mit fest eingetragenem Passwort).
#######################################################################
html_esc() { sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g'; }
cnt_m3u()  { sort -u "$1" 2>/dev/null | grep -c Qm; }
# ipfs-urls.txt: Zeilenformat "<cid>;<pfad>". Ältere Zeilen "<cid>;<pfad>;/ipfs/<cid>" (drittes Feld ist redundant)
# werden beim Lesen/Zusammenführen auf zwei Felder gekürzt; Kommentarzeilen bleiben.
# Bestehende ipfs-urls.txt (data/live, data/online) einmalig auf "<cid>;<pfad>" kürzen und Doppelte entfernen
migrate_urls() (
	n=0
	while IFS= read -r -d '' f; do
		tmp=$(mktemp) || continue
		norm_urls < "$f" | awk '!s[$0]++' > "$tmp"
		if [ -s "$tmp" ] && ! cmp -s "$tmp" "$f"; then cat "$tmp" > "$f" && n=$((n + 1)); fi
		rm -f "$tmp"
	done < <(find "$D_LIVE" "$D_ONLINE" -type f -name ipfs-urls.txt -print0 2>/dev/null)
	log "migrate-urls: $n Datei(en) gekürzt"
)
norm_urls() { awk -F';' 'BEGIN{OFS=";"} /^#/{print; next} NF>=2{print $1,$2; next} {print}'; }

# rebuild: Dateien aus ipfs-urls.txt im aktuellen Ordner per ipfs get wiederherstellen
b2i_rebuild() (
	[ -f ipfs-urls.txt ] || exit 0
	cp -f ipfs-urls.txt ipfs-urls.txt.tmp && mv -f ipfs-urls.txt.tmp ipfs-urls.txt
	only_mp3=0
	cfg moveExported 1 && [[ $PWD == *export* ]] && only_mp3=1
	grep -v '^#' ipfs-urls.txt | sort -R | while IFS=';' read -r id path _; do
		valid_cid "$id" || continue
		[ -n "$path" ] || continue
		# Pfade stammen aus Fremddaten: keine absoluten Pfade, kein ".." (sonst Schreiben außerhalb)
		if [[ $path == /* ]] || [[ "/$path/" == */../* ]]; then log "rebuild: unsicherer Pfad verworfen: $path"; continue; fi
		[ "$only_mp3" -eq 1 ] && [[ ${path,,} != *mp3* ]] && continue
		echo "$path"
		mkdir -p -- "$(dirname -- "$path")"
		[ -e "$path" ] || timeout 600 "$IPFS" get -o "$path" "$id"
	done
	exit 0
)

# Zustand der Website (index.html für Audio/Video) aus data/live/.<md5> bauen und veröffentlichen.
# Nutzt Variablen von b2i_move: work, md5, thisSearch, icon-Datei; cwd = $MUSIC.
b2i_publish() {
	local fav="" favcid dd="$D_LIVE/.$md5" files='' link m3uMp3 m3uMp4 c3 c4 act iconIPFS ipns ipfsAddress archive js title hp real addr ic th
	mkdir -p "$dd"
	cp "$SEARCH" "$dd/"
	touch "$dd/ipfs-urls.txt"
	grep -i '\.mp[34]' ipfs-urls.txt >> "$dd/ipfs-urls.txt"
	norm_urls < "$dd/ipfs-urls.txt" | sort -u > "$dd/.ipfs-urls.tmp" && mv "$dd/.ipfs-urls.tmp" "$dd/ipfs-urls.txt"
	[ -e "$work/ipfs-urls-pic.png" ] && mv "$work/ipfs-urls-pic.png" "$dd/"
	rm -f ipfs-urls.txt ipfsAddress.txt icon.txt ipfs-urls-pic.png

	# Playlisten (relativ: ../CID) und lokale audio.m3u für den Zufallsplayer
	{ echo "#EXTM3U"; grep -i '\.mp3' "$dd/ipfs-urls.txt" | sort -k2 -t ';' | uniq \
		| awk -F';' '{p=$2; sub(/^\.\//,"",p); print "#EXTINF:0, " p; print "../" $1}'; } > "$dd/ipfs-urls.audio.m3u"
	if [ "$(head -n1 "$SEARCH" | tr -d '[:space:]')" = '@' ]; then
		sort -R "$dd/ipfs-urls.audio.m3u" > "$dd/.m3u.tmp" && mv "$dd/.m3u.tmp" "$dd/ipfs-urls.audio.m3u"
	fi
	{ echo "#EXTM3U"; grep -i '\.mp4' "$dd/ipfs-urls.txt" | grep -vi '\.mp3' | sort -k2 -t ';' | uniq \
		| awk -F';' '{p=$2; sub(/^\.\//,"",p); print "#EXTINF:0, " p; print "../" $1}'; } > "$dd/ipfs-urls.video.m3u"
	sed 's/^\.\.\//\/ipfs\//; s/^\/ipfs/http:\/\/127.0.0.1:8080\/ipfs/' "$dd/ipfs-urls.audio.m3u" > "$dd/audio.m3u"

	while IFS= read -r link; do files+="<a href=\"$link\"></a>"; done < <(grep '^Qm' "$dd/ipfs-urls.txt" | awk -F';' '{print "/ipfs/" $1}')
	m3uMp3=$("$IPFS" add -rwQ "$dd/ipfs-urls.audio.m3u" 2>/dev/null | tail -n1)
	m3uMp4=$("$IPFS" add -rwQ "$dd/ipfs-urls.video.m3u" 2>/dev/null | tail -n1)
	if ! valid_cid "$m3uMp3" || ! valid_cid "$m3uMp4"; then log "publish: ipfs add der Playlisten fehlgeschlagen"; return 1; fi
	files+="<a href=\"../$m3uMp3/ipfs-urls.audio.m3u\"></a><a href=\"../$m3uMp4/ipfs-urls.video.m3u\"></a>"
	printf '%s\n%s\n' "$m3uMp3" "$m3uMp4" > "$dd/m3u.txt"
	c3=$(cnt_m3u "$dd/ipfs-urls.audio.m3u"); c4=$(cnt_m3u "$dd/ipfs-urls.video.m3u"); act=$((c3 + c4))

	# QR-Code ipfs-urls.png (im Musikordner): Link zur eigenen IPNS-Adresse über Tor/Orbot
	if command -v qrencode >/dev/null 2>&1; then
		local tor hid
		tor=$({ cat /var/lib/tor/hidden_service/hostname 2>/dev/null || sudo -n cat /var/lib/tor/hidden_service/hostname 2>/dev/null; } | tr -d '[:space:]')
		hid=$("$IPFS" id -f="<id>" 2>/dev/null)
		if [[ $tor =~ ^[a-z2-7]{16,56}\.onion$ ]] && valid_peer "$hid"; then
			qrencode -o ipfs-urls.png "use Orbot (https://orbot.app/) for: http://$tor/ipns/$hid" \
				&& "$IPFS" add -rwQ ipfs-urls.png >/dev/null 2>&1
		else
			log "QR-Code übersprungen: Tor-Hostname (/var/lib/tor/hidden_service/hostname) oder ipfs-ID nicht verfügbar"
		fi
	else
		log "QR-Code übersprungen: qrencode nicht installiert"
	fi

	if [ -e "$dd/ipfs-urls-pic.png" ]; then
		iconIPFS=$("$IPFS" add -rwQ "$dd/ipfs-urls-pic.png" 2>/dev/null | tail -n1)
		rm -f "$dd/ipfs-urls-pic.png"
		[ -n "$iconIPFS" ] && echo "$iconIPFS" > "$dd/icon.txt"
	fi
	[ "$act" -gt 0 ] || return 0

	th=$(printf '%s' "$thisSearch" | html_esc)
	# Favicon (icon.png in IPFS): gemerkte tatsächliche CID bevorzugen, sonst iconCid; leer = kein Icon
	favcid=$(icon_cid) || favcid=""
	if [ -n "$favcid" ] && valid_cid "$(cat "$MUSIC/.icon.cid" 2>/dev/null)"; then favcid=$(cat "$MUSIC/.icon.cid"); fi
	[ -n "$favcid" ] && fav="<link rel=\"icon\" type=\"image/png\" href=\"../$favcid\">"
	js=$(js_cid)
	local jsx=""; [ -n "$js" ] && jsx="<script src=\"../$js/ipfs-urls.js\" defer=\"defer\"></script>"
	local tile_style='text-decoration: none; color: rgba(231,233,234, 1.0);'
	tile() {   # $1=Adresse $2=Titel(HTML) $3=Audio $4=Video $5=Icon-CID
		printf '<a href="../%s/index[mediaURL].html" target="_self" style="%s"><div style="float: left; margin: 1px; padding: 10px; border: 1px solid #808080; width:200px; height:250px;-moz-border-radius:15px;-webkit-border-radius:15px;border-radius:15px;"><div style="height:50px;">%s<br>[<span style="text-decoration: none; color: orange;">%s</span><!-- -->|<span style="text-decoration: none; color: yellow;">%s</span><!-- -->]</div>' "$1" "$tile_style" "$2" "$3" "$4"
		[ -n "$5" ] && printf '<br><br><img class="img" style="box-shadow: 1px 1px #000000; display: block;margin-left: auto;margin-right: auto;" src="../%s/ipfs-urls-pic.png" border="1"><br>' "$5"
		printf '</div></a>\n'
	}
	{
		cat <<EOF
<!DOCTYPE html>
<html>
<head prefix="og: https://ogp.me/ns#">
<meta charset="utf-8"/>
<title> ToolIPFS - $th </title>
<meta property="og:title" content="ToolIPFS - $th" />
<meta name="viewport" content="width=device-width, initial-scale=1.0">
$fav
<meta property="og:image" content="/ipfs/$iconIPFS/ipfs-urls-pic.png" />
<style>
.img { width: 180px; height: 120px; border:2px solid #fff; -moz-box-shadow: 10px 10px 5px #ccc; -webkit-box-shadow: 10px 10px 5px #ccc; box-shadow: 10px 10px 5px #ccc; -moz-border-radius:25px; -webkit-border-radius:25px; border-radius:25px; }
video { object-fit: cover; width: 30vw; height: 30vh; position: relative; top: 0; left: 0; }
</style>
</head>
<body style="background-color: rgba(50,50,50, 1.0)">
$jsx
<script>function goHome() { var backLength= window.history.length-1; history.go(-backLength); }</script>
<div width="100%"><span style="color: white; display: block">
<div style="margin: 1px; padding: 10px; border: 2px solid #ffffff; position: fixed; top:5px; z-index:3; background-color: rgba(0,0,0, 1.0);box-shadow: 2px 2px #888888;-moz-border-radius:10px;-webkit-border-radius:10px;border-radius:10px;">[<a href="#" onClick="goHome()" target="_self" style="text-decoration: none; color: white;background-color: rgba(0,0,0, 1.0);"> Home </a>] | [<a href="#" onclick="history.back()" target="_self" style="text-decoration: none; color: white;background-color: rgba(0,0,0, 1.0);"> Back </a>] | [<a href="index.html" target="_self" style="text-decoration: none; color: orange;background-color: rgba(0,0,0, 1.0); [fontweightAudio]"> Audio </a>] | [<a href="index-v.html" target="_self" style="text-decoration: none; color: yellow;background-color: rgba(0,0,0, 1.0); [fontweightVideo]"> Video </a>] <br><br></div>
<div style="margin: 1px; padding: 10px; border: 2px solid #ffffff; position: fixed; top:50px; z-index:3; background-color: rgba(0,0,0, 1.0);box-shadow: 2px 2px #888888;-moz-border-radius:25px;-webkit-border-radius:25px;border-radius:25px;">
<b><span style="color: white">$th<br>[<span style="text-decoration: none; color: orange;">$c3</span><!-- -->|<span style="text-decoration: none; color: yellow;">$c4</span><!-- -->]</span></b><br><br>
EOF
		ic=$(cat "$dd/icon.txt" 2>/dev/null)
		[ -n "$ic" ] && printf '<div style="background-image: url('"'"'/ipfs/%s/ipfs-urls-pic.png'"'"');  background-repeat: no-repeat; background-position: center;">\n' "$ic"
		printf '<[mediaType] controls="conrols" type="[mediaType]/mpeg" id="audioSource" src="../[M3U]" autoplay preload="auto">not supported?</[mediaType]><br><br>\n'
		[ -n "$ic" ] && printf '</div>\n'
		printf '</div>\n<div style="position: fixed; top:250px; height:50px;z-index:2; background-color: rgba(0, 0, 0, 1.0);"></div>\n'
		printf '<div style="position: relative; top:250px; z-index:1">\n'

		# Kacheln der anderen Sammlungen (Symlinks in data/live/)
		while IFS= read -r hp; do
			real=$(readlink -f "$hp")
			addr=$(tail -n1 "$hp/ipfsAddress.txt" 2>/dev/null)
			title=$(sed 's/+/ /g' "$hp/ipfs-urls-import-searchlist.txt" 2>/dev/null | head -n1)
			local h3 h4; h3=$(cnt_m3u "$hp/ipfs-urls.audio.m3u"); h4=$(cnt_m3u "$hp/ipfs-urls.video.m3u")
			[ -n "$title" ] && [ -n "$addr" ] && [ $((h3 + h4)) -gt 0 ] || continue
			if [[ $real != *"$md5"* ]]; then
				ic=$(cat "$hp/icon.txt" 2>/dev/null)
				if [ -z "$ic" ] && [ -e "$hp/ipfs-urls-pic.png" ]; then
					ic=$("$IPFS" add -rwQ "$hp/ipfs-urls-pic.png" 2>/dev/null | tail -n1)
					rm -f "$hp/ipfs-urls-pic.png"; [ -n "$ic" ] && echo "$ic" > "$hp/icon.txt"
				fi
				tile "$addr" "$(printf '%s' "$title" | html_esc)" "$h3" "$h4" "$ic"
			else
				ic=$(cat "$dd/icon.txt" 2>/dev/null)
				printf '<a href="index[mediaURL].html" target="_self" style="text-decoration: none; color: white"><div style="float: left; margin: 1px; padding: 10px; border: 1px solid #ffffff; width:200px; height:250px; background-color: rgba(0,0,0, 1.0);-moz-border-radius:15px;-webkit-border-radius:15px;border-radius:15px;"><div style="height:50px;">%s<br>[<span style="text-decoration: none; color: orange;">%s</span><!-- -->|<span style="text-decoration: none; color: yellow;">%s</span><!-- -->]</div>' "$th" "$c3" "$c4"
				[ -n "$ic" ] && printf '<br><br><img class="img" style="box-shadow: 1px 1px #000000; display: block;margin-left: auto;margin-right: auto;" src="../%s/ipfs-urls-pic.png" border="1"><br>' "$ic"
				printf '</div></a>\n'
			fi
		done < <(find "$D_LIVE/" -mindepth 1 -maxdepth 1 -type l | sort)

		if cfg showArchiveOnline 1; then
			printf '<br />\n<hr width=100%%></hr>\n--- Archive ---\n<hr width=100%%></hr>\n'
			while IFS= read -r hp; do
				addr=$(tail -n1 "$hp/ipfsAddress.txt" 2>/dev/null)
				title=$(sed 's/+/ /g' "$hp/ipfs-urls-import-searchlist.txt" 2>/dev/null | head -n1)
				local a3 a4; a3=$(cnt_m3u "$hp/ipfs-urls.audio.m3u"); a4=$(cnt_m3u "$hp/ipfs-urls.video.m3u")
				[ -n "$title" ] && [ -n "$addr" ] && [ $((a3 + a4)) -gt 0 ] || continue
				tile "$addr" "$(printf '%s' "$title" | html_esc)" "$a3" "$a4" "$(cat "$hp/icon.txt" 2>/dev/null)"
			done < <(find "$D_ONLINE/" -mindepth 1 -maxdepth 1 -type d | sort)
		fi
		# Fußzeile (innerhalb des Containers und unterhalb der Kacheln); Link auf das GitHub-Repository
		local repo; repo=$(cfgv updateRepo); [[ $repo =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] || repo=rennschnecke123/ToolIPFS
		printf '<div style="clear: both; padding: 30px 0 20px 0; text-align: center; font-size: 12px; color: #aaaaaa;">Powered by <a href="https://github.com/%s" target="_blank" rel="noopener noreferrer" style="color: #cccccc;">ToolIPFS</a></div>\n' "$repo"
		# Spendenknopf (Liberapay), zentriert unter "Powered by ToolIPFS"
		local donate
		read -r -d '' donate <<'EOD'
<a href="https://liberapay.com/ToolIPFS/donate" target="_blank"><img alt="Donate using Liberapay" src="https://img.shields.io/liberapay/patrons/ToolIPFS.svg?logo=liberapay"></a>
EOD
		printf '<div style="text-align: center; padding: 0 0 30px 0;">\n%s\n</div>\n' "$donate"
		printf '</div>\n%s' "$files"
		[ -n "$js" ] && printf '<a href="../%s/ipfs-urls.js"></a>' "$js"
		printf '</body></html>\n'
	} > "$work/index.html"

	# Audio- und Video-Variante erzeugen
	mkdir -p "$work/media"
	sed 's/\[mediaType\]/audio/g; s/\[mediaURL\]//g; s/\[fontweightAudio\]/font-weight: bolder/g; s/\[fontweightVideo\]//g' "$work/index.html" \
		| sed "s#\[M3U\]#$m3uMp3/ipfs-urls.audio.m3u#g" > "$work/media/index.html"
	sed 's/\[mediaType\]/video/g; s/\[mediaURL\]/-v/g; s/\[fontweightAudio\]//g; s/\[fontweightVideo\]/font-weight: bolder/g' "$work/index.html" \
		| sed "s#\[M3U\]#$m3uMp4/ipfs-urls.video.m3u#g" > "$work/media/index-v.html"

	if [ "$(cfgv handleFriendsData)" != 3 ] && cfg shareData 1; then
		if akey=$(archive_key); then
			archive=$("$IPFS" add -rQ "$D_ONLINE/" 2>/dev/null | tail -n1)
			kd="$work/media${akey:+/$akey}"; mkdir -p "$kd"                 # mit key: nirgends verlinktes Unterverzeichnis
			[ -n "$archive" ] && echo "$archive" > "$kd/archive.txt"
			cfg shareFriends 1 && cp "$FR_LIST" "$kd/" 2>/dev/null
		else
			log "publish: key/group ungültig (erlaubt: A-Za-z0-9._- , max. 128 Zeichen) - das Archiv wird nicht verbreitet"
		fi
	fi
	ipns=$("$IPFS" add -rQ "$work/media/" 2>/dev/null | tail -n1)
	valid_cid "$ipns" || { log "publish: ipfs add der Website fehlgeschlagen"; return 1; }
	echo "$ipns" > /tmp/lastId.txt          # wird von job_snapshot gelesen

	mkdir -p "$work/redir"
	printf '<html><head><script>if (window.location.href != "/ipfs/%s/index.html") {window.location.href = "/ipfs/%s/index.html";}</script></head><body style="background-color: rgba(50,50,50, 1.0)"><a href="/ipfs/%s/index.html"></a></body></html>\n' "$ipns" "$ipns" "$ipns" > "$work/redir/index.html"
	ipfsAddress=$("$IPFS" add -rwQ "$work/redir/index.html" 2>/dev/null | tail -n1)
	valid_cid "$ipfsAddress" || { log "publish: ipfs add der Weiterleitung fehlgeschlagen"; return 1; }
	timeout 300 "$IPFS" name publish "$ipfsAddress" >/dev/null 2>&1 || log "publish: ipfs name publish fehlgeschlagen/Zeitüberschreitung"
	echo "$ipns" >> "$dd/ipfsAddress.txt"
	printf '<html><head><script>if (window.location.href != "http://%s:8080/ipfs/%s/index.html") {window.location.href = "http://%s:8080/ipfs/%s/index.html";}</script></head><body style="background-color: rgba(50,50,50, 1.0)"><a href="/ipfs/%s/index.html"></a></body></html>\n' "$HOSTNAME" "$ipns" "$HOSTNAME" "$ipns" "$ipns" > "$MUSIC/ipfs-urls-local.html"
	return 0
}

# move: alles unter .import in IPFS ablegen (Quelle wird gelöscht), URL-Liste + Website erzeugen.
# Rückgabe 0 = alles ok; 1 = es blieben Dateien übrig (Fehler) -> Aufrufer hebt .import auf.
b2i_move() (
	cd "$MUSIC" || exit 1
	[ -d .import ] || { log "move: .import fehlt"; exit 1; }
	[ -s "$SEARCH" ] || { log "move: ipfs-urls-import-searchlist.txt fehlt/leer - Abbruch"; exit 1; }
	work=$(mktemp -d) || exit 1
	trap 'rm -rf "$work"' EXIT
	fail=0

	urls=""
	if [ -f ipfs-urls.txt ]; then
		cp -f ipfs-urls.txt ipfs-urls.txt.tmp && mv -f ipfs-urls.txt.tmp ipfs-urls.txt
		urls=$(grep -v '^#' ipfs-urls.txt | grep Qm | sort | uniq)
	fi

	# Icon (180x120) aus einem zufälligen mp4
	if [ ! -e ipfs-urls-pic.png ]; then
		mp4=$(find .import/ -iname '*.mp4' | shuf -n1)
		if [ -n "$mp4" ]; then
			mkdir -p "$work/ic" && cp -- "$mp4" "$work/ic/in.mp4"
			( cd "$work/ic" && ffmpeg -nostdin -v error -i in.mp4 -t 01:00 -r 1 pic-%04d.png )
			big=$(ls -S "$work"/ic/pic-*.png 2>/dev/null | head -n1)
			[ -n "$big" ] && convert -limit memory 1GiB -limit map 2GiB "$big" -auto-orient -gravity center -resize 180x120 -background black -extent 180x120 "$work/ipfs-urls-pic.png"
		fi
	fi

	# mkv -> mp4 (das mkv entfällt danach; es wurde ohnehin nie in den Playlisten verwendet)
	find .import/ -mindepth 1 -type f -iname '*.mkv' -print0 | while IFS= read -r -d '' item; do
		ffmpeg -nostdin -v error -i "$item" -c copy "$item.mp4" && rm -f -- "$item"
	done

	: > "$work/new.urls"
	while IFS= read -r -d '' item; do
		[ -s "$item" ] || continue                       # leere Dateien überspringen
		id=$("$IPFS" add -Q "$item" 2>/dev/null | tail -n1)
		if valid_cid "$id"; then
			rm -f -- "$item"
			printf '%s;%s\n' "$id" "$item" >> "$work/new.urls"
			echo "done $item"
		else
			echo "error: $item" >&2; fail=1
		fi
	done < <(find ./.import/ -mindepth 1 -type f -not -name '*.m3u' -not -name 'ipfs-urls.*' -not -name '#*' \
		-not -path '*ipfs-urls.nosync*' -not -name '*.part' -print0 | shuf -z)

	{
		cat <<'EOH'
#######################################################################
# created with ripfsd.sh (backup2ipfs integrated)
#
# format of the lines below:  <ipfs-cid>;<local path>
#
# store this file on your local system and run:
#   ripfsd.sh rebuild
#
# That's all!
#######################################################################
EOH
		{ printf '%s\n' "$urls"; cat "$work/new.urls"; } | grep Qm | norm_urls | sort -u
	} > ipfs-urls.txt

	thisSearch=$(cat "$SEARCH" | sed 's/\+/\ /g' | sed 's/\"//g' | sed 's/\//\_/g' | sed 's/\./\_/g' | head -n1)
	md5=$(cat "$SEARCH" | sed 's/\+/\ /g' | md5sum | cut -d' ' -f1)
	b2i_publish || fail=1
	[ "$fail" -eq 0 ]
)

#######################################################################
# Jobs (jede Funktion läuft in einer Subshell: exit/cd bleiben lokal)
#######################################################################

#######################################################################
# Versionskontrolle: lokale Version <-> GitHub, Update bei kleinerer lokaler Version
#######################################################################
script_version() { grep -m1 -E '^RIPFSD_VERSION=' "$1" 2>/dev/null | cut -d= -f2 | tr -d "\"' \r"; }
ver_gt() { [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n1)" = "$1" ]; }   # $1 > $2 ?

update_fetch() {       # $1 = Zieldatei
	local repo branch file tok url
	repo=$(cfgv updateRepo); branch=$(cfgv updateBranch); branch=${branch:-main}
	file=$(cfgv updateFile); file=${file:-ripfsd.sh}
	if [ -n "${RIPFSD_UPDATE_URL:-}" ]; then              # nur für Tests
		curl -fsS -m 60 -o "$1" "$RIPFSD_UPDATE_URL"; return
	fi
	[[ $repo =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] || { log "update: updateRepo fehlt/ungültig (owner/repo)"; return 1; }
	[[ $branch =~ ^[A-Za-z0-9._/-]+$ && $branch != *..* ]] || { log "update: updateBranch ungültig"; return 1; }
	[[ $file =~ ^[A-Za-z0-9._/-]+$ && $file != *..* ]]     || { log "update: updateFile ungültig"; return 1; }
	local C=(curl -fsS --proto =https --proto-redir =https --tlsv1.2 -m 60 --max-filesize 5000000 -o "$1")
	tok=$(tr -d '[:space:]' < "$HOME/.config/ripfsd/github.token" 2>/dev/null)
	if [ -n "$tok" ]; then      # privates Repo: API mit Token (Token nie in der Prozessliste)
		url="https://api.github.com/repos/$repo/contents/$file?ref=$branch"
		printf 'header = "Authorization: Bearer %s"\nheader = "Accept: application/vnd.github.raw+json"\n' "$tok" | "${C[@]}" -K - "$url"
	else
		"${C[@]}" "https://raw.githubusercontent.com/$repo/$branch/$file"
	fi
}

job_update() (         # stündlich; Intervall: updateInterval in Stunden (0 = aus); $1=1 erzwingt die Prüfung (Handaufruf)
	force=${1:-0}
	hrs=$(cfgv updateInterval | tr -dc '0-9')
	[ -z "$hrs" ] && cfg updateCheck 0 && hrs=0          # alte Configs: updateCheck:0 ohne updateInterval bleibt "aus"
	hrs=$((10#${hrs:-24}))
	if [ "$hrs" -eq 0 ]; then
		[ "$force" = 1 ] || exit 0
		log "update: automatische Prüfung ist aus (updateInterval:0) - manuelle Prüfung läuft"
	fi
	stamp="$MUSIC/.update-last-check"
	if [ "$force" != 1 ] && [ -f "$stamp" ]; then
		age=$(( $(date +%s) - $(stat -c %Y "$stamp") ))
		[ "$age" -lt $((hrs * 3600 - 300)) ] && exit 0
	fi
	tmp=$(mktemp -d) || exit 1
	trap 'rm -rf "$tmp"' EXIT
	update_fetch "$tmp/new.sh" || { log "update: Download fehlgeschlagen"; exit 1; }
	touch "$stamp"
	rv=$(script_version "$tmp/new.sh"); lv=$RIPFSD_VERSION
	[[ $rv =~ ^[0-9]+(\.[0-9]+){1,3}$ ]] || { log "update: keine gültige Version auf GitHub gefunden"; exit 1; }
	if ! ver_gt "$rv" "$lv"; then log "update: aktuell (lokal $lv, GitHub $rv)"; exit 0; fi
	log "update: lokal $lv < GitHub $rv - prüfe und installiere"

	# Prüfungen, bevor irgendetwas ersetzt wird
	head -n1 "$tmp/new.sh" | grep -q '^#!/bin/bash' || { log "update: abgebrochen (kein bash-Script)"; exit 1; }
	bash -n "$tmp/new.sh"                            || { log "update: abgebrochen (Syntaxfehler)"; exit 1; }
	[ "$(bash "$tmp/new.sh" version 2>/dev/null)" = "$rv" ] || { log "update: abgebrochen (Selbsttest fehlgeschlagen)"; exit 1; }

	# Sicherung der aktuellen Version (die letzten 5 bleiben)
	mkdir -p "$MUSIC/script-backups"
	cp -p -- "$SELF" "$MUSIC/script-backups/ripfsd.sh.$lv"
	ls -1t "$MUSIC/script-backups"/ripfsd.sh.* 2>/dev/null | tail -n +6 | while IFS= read -r o; do rm -f -- "$o"; done

	# Austausch per mv (neue Inode): das laufende Script wird dadurch nicht mitten im Lesen verändert
	if [ -w "$SELF" ] && [ -w "$(dirname "$SELF")" ]; then
		cp -- "$tmp/new.sh" "$SELF.new" && chmod 755 "$SELF.new" && mv -f -- "$SELF.new" "$SELF"
	else
		sudo -n cp -- "$tmp/new.sh" "$SELF.new" && sudo -n chmod 755 "$SELF.new" && sudo -n mv -f -- "$SELF.new" "$SELF"
	fi || { log "update: Installation fehlgeschlagen (keine Schreibrechte auf $SELF, sudo -n nicht möglich?)"; exit 1; }
	cmp -s "$tmp/new.sh" "$SELF" || { log "update: Installation nicht verifizierbar"; exit 1; }
	log "update: $lv -> $rv installiert (Sicherung: script-backups/ripfsd.sh.$lv); Neustart folgt, sobald kein Import läuft"
	touch "$RUN/restart.pending"
)

# Neustart erst, wenn nichts Laufendes unterbrochen wird
restart_idle() { [ -z "$(find "$MUSIC" -maxdepth 1 \( -name '*RUNNING*' -o -name 'ipfs-urls.IMPORT-*' \) -print -quit 2>/dev/null)" ]; }

restart_self() {
	log "ripfsd: starte mit neuer Version neu"
	rm -f "$RUN/restart.pending"
	local p
	for p in "${PIDS[@]}"; do kill -- "-$p" 2>/dev/null || kill "$p" 2>/dev/null; done
	sleep 2
	shopt -s execfail
	RIPFSD_RESTART=1 exec bash "$SELF" daemon
	log "ripfsd: Neustart fehlgeschlagen"; exit 1
}

job_fetch_js() (       # stündlich + kurz nach dem Start: JavaScript lokal als toolipfs.js sichern (und in IPFS ablegen)
	f="$MUSIC/toolipfs.js"; stored="$MUSIC/.toolipfs.js.cid"
	cid=$(js_cid) || exit 0
	# 1) Datei fehlt lokal -> aus IPFS holen
	if [ ! -s "$f" ]; then
		tmp="$MUSIC/.toolipfs.js.part"
		rm -rf "$tmp"
		# jsCid ist ein Ordner mit ipfs-urls.js (so wird es auch von der Website eingebunden); notfalls direkt eine Datei
		if timeout 600 "$IPFS" get -o "$tmp" "$cid/ipfs-urls.js" >/dev/null 2>&1 && [ -f "$tmp" ] && [ -s "$tmp" ]; then :
		else
			rm -rf "$tmp"
			timeout 600 "$IPFS" get -o "$tmp" "$cid" >/dev/null 2>&1
		fi
		if [ -f "$tmp" ] && [ -s "$tmp" ]; then
			mv -f "$tmp" "$f" && log "toolipfs.js aus IPFS geholt ($cid)"
			"$IPFS" pin add "$cid" >/dev/null 2>&1
		else
			rm -rf "$tmp"; log "toolipfs.js: $cid/ipfs-urls.js nicht abrufbar (Daemon offline oder CID auf keinem Knoten vorhanden?)"; exit 1
		fi
	fi
	# 2) Datei ist lokal da, aber nicht in IPFS gespeichert -> ablegen
	pinned() { "$IPFS" pin ls -t recursive "$1" >/dev/null 2>&1; }
	pinned "$cid" && exit 0
	old=$(cat "$stored" 2>/dev/null); [ -n "$old" ] && pinned "$old" && exit 0
	work=$(mktemp -d) || exit 1
	trap 'rm -rf "$work"' EXIT
	mkdir -p "$work/dir" && cp -- "$f" "$work/dir/ipfs-urls.js"          # Ordner mit dem Namen, den die Website einbindet
	asdir=$("$IPFS" add -rQ --only-hash "$work/dir" 2>/dev/null | tail -n1)
	asfile=$("$IPFS" add -Q --only-hash "$f" 2>/dev/null | tail -n1)
	# Welche Form entspricht jsCid? Ordner (Normalfall) oder einzelne Datei; sonst Ordner + Warnung
	if [ "$asfile" = "$cid" ]; then new=$("$IPFS" add -Q "$f" 2>/dev/null | tail -n1)
	else new=$("$IPFS" add -rQ "$work/dir" 2>/dev/null | tail -n1); fi
	valid_cid "$new" || { log "toolipfs.js: ipfs add fehlgeschlagen (Daemon läuft nicht?)"; exit 1; }
	echo "$new" > "$stored"
	log "toolipfs.js in IPFS gespeichert: $new"
	[ "$new" = "$cid" ] || log "WARNUNG: CID der lokalen toolipfs.js ($new) weicht von jsCid ($cid) ab - jsCid in ripfs.conf anpassen"
)

# Datei $1 lokal sicherstellen (CID $2): fehlt sie, aus IPFS holen und pinnen; ist sie da, aber nicht in IPFS
# gespeichert, ohne Namen/Wrapper hinzufügen. $3 = Datei für die gemerkte tatsächliche CID, $4 = Name für Logs,
# $5 = Schlüssel in ripfs.conf
ensure_ipfs_file() {
	local f=$1 cid=$2 stored=$3 name=$4 key=$5 tmp old new
	pinned() { "$IPFS" pin ls -t recursive "$1" >/dev/null 2>&1; }
	# 1) Datei fehlt lokal -> aus IPFS holen und pinnen
	if [ ! -s "$f" ]; then
		tmp="$(dirname "$f")/.$(basename "$f").part"; rm -f "$tmp"
		if timeout 600 "$IPFS" get -o "$tmp" "$cid" >/dev/null 2>&1 && [ -s "$tmp" ]; then
			mv -f "$tmp" "$f" && log "$name aus IPFS geholt ($cid)"
			"$IPFS" pin add "$cid" >/dev/null 2>&1
		else
			rm -f "$tmp"; log "$name: $cid nicht abrufbar (Daemon offline oder CID auf keinem Knoten vorhanden?)"; return 1
		fi
	fi
	# 2) Datei ist lokal da, aber (noch) nicht in IPFS gespeichert -> ohne Namen/Wrapper hinzufügen
	pinned "$cid" && return 0
	old=$(cat "$stored" 2>/dev/null); [ -n "$old" ] && pinned "$old" && return 0
	new=$("$IPFS" add -Q "$f" 2>/dev/null | tail -n1)          # ohne -w: nur der Dateiinhalt, kein Ordner/Dateiname
	valid_cid "$new" || { log "$name: ipfs add fehlgeschlagen (Daemon läuft nicht?)"; return 1; }
	echo "$new" > "$stored"
	log "$name in IPFS gespeichert: $new"
	[ "$new" = "$cid" ] || log "WARNUNG: CID der lokalen $name ($new) weicht von $key ($cid) ab - $key in ripfs.conf anpassen"
	return 0
}

job_fetch_notes() (    # stündlich + kurz nach dem Start: toolipfs.png sicherstellen (lokal + in IPFS)
	f="$MUSIC/toolipfs.png"
	[ -s "$MUSIC/notes.jpg" ] && [ ! -e "$f" ] && mv -n -- "$MUSIC/notes.jpg" "$f"      # alten Namen übernehmen
	cid=$(notes_cid) || exit 0
	ensure_ipfs_file "$f" "$cid" "$MUSIC/.notes.cid" toolipfs.png notesCid
)

job_fetch_icon() (     # stündlich + kurz nach dem Start: icon.png (Favicon) sicherstellen (lokal + in IPFS)
	cid=$(icon_cid) || exit 0
	ensure_ipfs_file "$MUSIC/icon.png" "$cid" "$MUSIC/.icon.cid" icon.png iconCid
)

job_duckdns() (       # */15
	tok=$(cfgv duckdnsToken | tr -dc 'A-Za-z0-9-')
	dom=$(cfgv duckdnsDomain | sed 's/\.duckdns\.org//g' | tr -dc 'A-Za-z0-9,-')
	[ -n "$tok" ] && [ -n "$dom" ] || exit 0                 # Token oder Domain leer = DuckDNS nicht genutzt
	printf 'url="https://www.duckdns.org/update?domains=%s&token=%s&ip="\n' "$dom" "$tok" \
		| curl -fsS --noproxy duckdns.org -m 30 -o "$LOGDIR/duckdns.log" -K -
)

job_autofriends() (   # */5
	[ -e "$FR_LIST" ] && exit 0
	mkdir -p "$FR"; touch "$FR_LIST"
	me=$(cat "$MUSIC/ripfs-id.txt" 2>/dev/null)
	"$IPFS" pin ls -t recursive -q 2>/dev/null | tail -n 100 \
	| while read -r p; do
		valid_cid "$p" || continue
		timeout 120 "$IPFS" routing findprovs "$p" 2>/dev/null || timeout 120 "$IPFS" dht findprovs "$p" 2>/dev/null
	done | grep -E "$PEER_RE" \
	| { if [ -n "$me" ]; then grep -vxF "$me"; else cat; fi; } | sort -u >> "$FR_LIST"
)

job_chmod() (         # jede Minute
	[ -e "$MUSIC/chmod.txt" ] && exit 0
	touch "$MUSIC/chmod.txt"
	prune_empty
	fix_perms "$MUSIC"
)

job_monochrome() (    # jede Minute
	d="$TOOLS/mp4-to-monochrome"
	[ -n "$(find "$d" -maxdepth 1 -type f -iname '*.mp4' -not -name '*monochrome*' -not -name '*color*' -print -quit 2>/dev/null)" ] || exit 0
	recent "$d" 15 && exit 0
	cd "$d" && makeMonochromMP4
)

job_fill_random() (   # jede Minute
	cfg fillRandomList 1 && cfg playRandomMusic 1 || exit 0
	d="$MUSIC/randomPlay/ripfsPlayer"
	mkdir -p "$d"
	find "$d" -mmin +10 -iname audio.m3u -exec rm -f {} \; -exec touch {} \;
	pgrep -x mpg123 >/dev/null && exit 0
	find "$D_LIVE/" -name audio.m3u -exec cat {} + 2>/dev/null | m3u_filter | sort -R | uniq > "$d/.audio.m3u.tmp"
	mv -f "$d/.audio.m3u.tmp" "$d/audio.m3u"
)

job_kill_player() (   # jede Minute
	sleep 30
	if pgrep -f 'mpg123.*audio.m3u' >/dev/null \
	&& [ -z "$(find "$MUSIC/randomPlay/" -iname audio.m3u -print -quit 2>/dev/null)" ]; then
		echo "$(date '+%F %T') mpg123 wird gestoppt: keine audio.m3u in randomPlay" >> "$LOGDIR/music.log"
		if cfg playerSudo 1; then sudo -n pkill -x mpg123; else pkill -x mpg123; fi   # mit sudo gestartet = Prozess gehört root
	fi
)

job_archive() (       # stündlich (5.sh): inaktive data-Ordner ins Archiv, Quelle erst nach Verifikation löschen
	SRC="$D_LIVE"; DST="$D_ONLINE"
	verify() {
		(cd "$1" && find -L . -type f -print0) | while IFS= read -r -d '' f; do
			[ -e "$2/$f" ] || exit 1
		done
	}
	recent "$SRC" 60 && exit 0
	[ -n "$(find "$SRC" -iname ipfs-urls.txt -print -quit 2>/dev/null)" ] || exit 0
	mkdir -p "$DST"
	find "$SRC" -mindepth 1 -maxdepth 1 -type l -print0 | while IFS= read -r -d '' link; do
		name=$(basename "$link")
		[ -d "$link" ] || { echo "übersprungen (kaputter Link): $name" >&2; continue; }
		echo "$name"
		if [ -d "$DST/$name" ]; then
			if [ -f "$link/ipfs-urls.txt" ]; then
				touch "$DST/$name/ipfs-urls.txt"
				norm_urls < "$link/ipfs-urls.txt" | grep -vxFf <(norm_urls < "$DST/$name/ipfs-urls.txt") >> "$DST/$name/ipfs-urls.txt"
			fi
			cp -avLnr "$link"/. "$DST/$name"/
		else
			cp -avLr "$link" "$DST"/ || { echo "FEHLER beim Kopieren: $name" >&2; continue; }
		fi
		if ! verify "$link" "$DST/$name"; then
			echo "FEHLER: Archiv unvollständig, Quelle bleibt: $name" >&2; continue
		fi
		rm -f -- "$link"/* 2>/dev/null
		rm -f -- "$link"
	done
)

job_push_list() (     # stündlich
	[ -s "$MUSIC/my.txt" ] && [ ! -s "$LIST" ] && cat "$MUSIC/my.txt" >> "$LIST"
)

job_files2dir() (     # */5
	d="$TOOLS/files2dir"
	automation_on || exit 0
	[ -n "$(find "$d" -maxdepth 1 -type f -name '*.mp*' -print -quit 2>/dev/null)" ] || exit 0
	recent "$d" 10 && exit 0
	command -v detox >/dev/null 2>&1 && detox --special -r "$d"
	find "$d" -maxdepth 1 -type f -name '*.mp*' -print0 | while IFS= read -r -d '' f; do
		b=$(basename "$f"); stem=${b%%.*}
		[ -n "$stem" ] || continue
		echo "$stem"
		mkdir -p "$d/$stem" && mv -n -- "$f" "$d/$stem/"
	done
)

# URL-Pfad für relative Links kodieren (alles außer A-Za-z0-9._~/- wird %XX, byteweise)
path_enc() {
	local LC_ALL=C s=$1 i c out=
	for ((i=0; i<${#s}; i++)); do
		c=${s:i:1}
		case $c in [A-Za-z0-9._~/-]) out+=$c ;; *) out+=$(printf '%%%02X' "'$c") ;; esac
	done
	printf '%s' "$out"
}
pdec() { printf '%b' "${1//%/\\x}"; }          # %XX -> Zeichen

job_mirror() (         # */5: einmalige Spiegelung einer Webseite (mirrorURL) mit web2ipfs --mirror
	[ -n "$(cfgv mirrorURL)" ] || exit 0
	[ -e "$F_START" ] || exit 0                                              # Automatik muss aus sein (START-Datei vorhanden)
	re=$(cfgv restartEngine); { [ -z "$re" ] || [ "$re" = 0 ]; } || exit 0   # restartEngine 0 oder leer
	fail="$RUN/mirror.fail"
	[ -f "$fail" ] && [ -z "$(find "$fail" -mmin +60 -print)" ] && exit 0    # nach einem Fehlschlag 60 Minuten Pause
	rm -f "$fail"
	url=$(cfgv mirrorURL)
	[ -n "$url" ] || exit 0
	if web2ipfs "$url" --silent --mirror; then
		sed -i 's|^mirrorURL:.*|mirrorURL:|' "$CONF"
		log "Webseite gespiegelt: $url - mirrorURL geleert"
	else
		touch "$fail"; log "Spiegelung von $url fehlgeschlagen - neuer Versuch in 60 Minuten"; exit 1
	fi
)

job_publish_id() (    # stündlich
	id=$("$IPFS" id -f="<id>" 2>/dev/null)
	valid_peer "$id" || { log "ripfs-id: ipfs liefert keine gültige ID - Datei bleibt unverändert"; exit 0; }
	printf '%s\n' "$id" > "$MUSIC/.ripfs-id.tmp" && mv -f "$MUSIC/.ripfs-id.tmp" "$MUSIC/ripfs-id.txt"
)

job_recognize() (     # */15 (2.sh): nichts wird mehr ungeprüft gelöscht
	IN="$MUSIC/mp3-in"; OUT="$MUSIC/mp3-out"; UNK="$MUSIC/mp3-unknown"
	command -v songrec >/dev/null 2>&1 || { log "songrec fehlt"; exit 0; }
	mkdir -p "$OUT" "$UNK"
	while :; do
		file=$(find "$IN" -type f -iname '*.mp3' -not -name output-show.mp4.mp3 -mmin +5 | head -n1)
		[ -n "$file" ] || break
		sh=$(songrec recognize "$file" | sed 's/\//\_/g' | sed 's/\./\_/g')
		newfo=""; newfi=""
		if [ -n "$sh" ]; then
			newfo=$(echo "$sh"|rev|cut -d'-' -f2-|rev|sed 's/\ $//g')
			newfi=$(if [ $(echo "$sh"|grep track|wc -l) -gt 0 ];then echo "$sh"|rev|cut -d'/' -f1|rev|sed 's/track//g' | cut -d'.' -f1;fi)$(echo "$sh"|cut -d'-' -f2-)
		fi
		ok=0
		if [ -n "$newfo" ] && [ -n "$newfi" ]; then
			echo "$newfo - $newfi"
			mkdir -p "$OUT/$newfo"
			dest="$OUT/$newfo/$newfi.mp3"
			if [ -e "$dest" ] && ! cmp -s "$file" "$dest"; then dest="$OUT/$newfo/$newfi.$(date +%s).mp3"; fi
			if cp -- "$file" "$dest" && cmp -s "$file" "$dest"; then
				ok=1
				jpg="${dest%.mp3}.jpg"
				url=$(songrec audio-file-to-recognized-song "$dest" | grep image | grep coverarthq | cut -d':' -f2- | cut -d',' -f1 | head -n1)
				if [ -n "$url" ]; then
					echo "$url" | xargs -r wget -q -O "$jpg"
					if [ -s "$jpg" ]; then
						md5=$(md5sum "$jpg" | cut -d' ' -f1)
						mv -f -- "$jpg" "$(dirname "$dest")/$md5.jpg"
					else rm -f -- "$jpg"; fi
				fi
			fi
		fi
		if [ "$ok" -eq 1 ]; then
			rm -f -- "$file" || break
		else
			echo "nicht erkannt/kopiert: $file" >&2
			mv -n -- "$file" "$UNK/$(date +%s%N)-$(basename "$file")" || break
		fi
	done
	find "$IN" -type f -not -iname '*.mp3' -mmin +60 -delete
	find "$IN" -mindepth 1 -empty -mmin +60 -delete
)

job_unknown_cleanup() ( # stündlich: unerkannte Dateien (mp3-unknown) nach unknownKeepDays Tagen löschen
	if grep -qE '^[[:space:]]*unknownKeepDays[[:space:]]*:' "$CONF" 2>/dev/null; then
		days=$(cfgv unknownKeepDays | tr -dc '0-9'); days=$((10#${days:-0}))
	else days=3; fi
	[ "$days" -gt 0 ] || exit 0
	d="$MUSIC/mp3-unknown"; [ -d "$d" ] || exit 0
	# ctime = Zeitpunkt des Verschiebens hierher (die Änderungszeit der Datei stammt vom Original)
	n=$(find "$d" -mindepth 1 -type f -cmin "+$((days * 1440))" -print -delete | wc -l)
	[ "$n" -gt 0 ] && log "mp3-unknown: $n Datei(en) älter als $days Tage gelöscht"
	find "$d" -mindepth 1 -type d -empty -delete
	exit 0
)

job_apt() (           # täglich 00:00
	export DEBIAN_FRONTEND=noninteractive
	sudo -n apt-get -y update && sudo -n apt-get -y upgrade
)

job_space() (         # */5 (3.sh): Pin-Bereinigung mit Sicherungen
	KEEP="$RUN/keep.txt"
	trap 'rm -f "$KEEP"' EXIT
	# Config fehlt, maxSpace leer oder 0: Automatik stoppen (STOP-Datei löschen), sonst nichts tun
	value=$(cfgv maxSpace | tr -dc '0-9')
	if [ ! -f "$CONF" ] || [ -z "$value" ] || [ "$((10#$value))" -eq 0 ]; then
		rm -f "$F_STOP"; exit 0
	fi
	value=$((10#$value))
	if [ "$value" -gt 100 ]; then
		log "maxSpace in ripfs.conf ist größer als 100 - Abbruch"; exit 1
	fi
	if automation_on; then
		USED=$(used_pct)
		[ -n "$USED" ] || { log "df-Fehler"; exit 1; }
		if [ "$USED" -gt "$value" ]; then
			rm -f "$F_STOP"
			if cfg autoSnapshot 2 && [ -d "$MUSIC/snapshot/ipfs/" ]; then
				find "$MUSIC/snapshot/ipfs/" -maxdepth 1 -delete
			fi
			pins=$("$IPFS" pin ls -t recursive -q) || { log "ipfs pin ls fehlgeschlagen - Abbruch"; exit 1; }
			: > "$KEEP"
			find "$MUSIC/" -name ipfs-urls.txt -exec cat {} \; >> "$KEEP"
			find "$MUSIC/" -name ipfsAddress.txt -exec cat {} \; >> "$KEEP"
			find "$MUSIC/" -name icon.txt -exec cat {} \; >> "$KEEP"
			find "$MUSIC/" -name m3u.txt -exec cat {} \; >> "$KEEP"
			find "$MUSIC/" -name index.html -exec cat {} \; >> "$KEEP"
			[ -s "$KEEP" ] || { log "keep.txt leer - nichts wird gelöscht"; exit 1; }
			excl=(-e "$JS_CID_DEFAULT" -e QmTCb9Xag5JZNH869f8YKnGTWjRu1a8rNhXw5ti5XREo5i)
			for x in "$(js_cid)" "$(notes_cid)" "$(cat "$MUSIC/.notes.cid" 2>/dev/null)" "$(cat "$MUSIC/.toolipfs.js.cid" 2>/dev/null)" "$(icon_cid)" "$(cat "$MUSIC/.icon.cid" 2>/dev/null)"; do [ -n "$x" ] && excl+=(-e "$x"); done
			if [ -f "$MUSIC/.mirror.cid" ]; then
				while IFS= read -r x; do valid_cid "$x" && excl+=(-e "$x"); done < "$MUSIC/.mirror.cid"
			fi
			printf '%s\n' "$pins" | grep -v -F "${excl[@]}" \
			| while IFS= read -r id; do
				[ -n "$id" ] || continue
				grep -qF -- "$id" "$KEEP" || "$IPFS" pin rm "$id"
			done
			rm -f "$KEEP"
			# Freundes-Archiv nur zum Löschen übergeben, wenn es Dateien enthält; sonst direkt Speicher freigeben
			if cfg cleanFriendsData 1 && [ -n "$(find "$FR_ARCH" -type f -print -quit 2>/dev/null)" ]; then
				mkdir -p "$MUSIC/delete-from-ipfs"
				mv -- "$FR_ARCH" "$MUSIC/delete-from-ipfs/friends-archive.$(date +%s)" && mkdir -p "$FR_ARCH"
			else
				"$IPFS" repo gc
			fi
		fi
	fi
	if cfg restartEngine 1; then
		USED=$(used_pct)
		[ -n "$USED" ] && [ "$USED" -le "$value" ] && rm -f "$F_START"
	fi
)

job_mark_import() (   # */15
	find "$D_LIVE/" -mindepth 1 -maxdepth 1 -type d -not -name '.*' -print0 | while IFS= read -r -d '' d; do
		recent "$d" 5 && continue      # nicht mitten im Schreiben wegziehen
		dest="$MUSIC/import/$(basename "$d")"
		[ -e "$dest" ] && dest="$dest.$(date +%s)"
		mv -n -- "$d" "$dest"
	done
)

job_motion_start() ( [ -e "$MUSIC/STOP-MOTION" ] && [ ! -e "$MUSIC/START-MOTION" ] && { touch "$MUSIC/START-MOTION"; sudo -n motion; } )
job_motion_stop()  ( [ ! -e "$MUSIC/STOP-MOTION" ] && [ -e "$MUSIC/START-MOTION" ] && { touch "$MUSIC/STOP-MOTION"; sudo -n pkill -x motion; } )
job_motion_init()  ( [ ! -e "$MUSIC/STOP-MOTION" ] && [ ! -e "$MUSIC/START-MOTION" ] && touch "$MUSIC/START-MOTION" "$MUSIC/STOP-MOTION" )

job_smb() (           # Watchdog für samba
	systemctl list-unit-files smbd.service 2>/dev/null | grep -q smbd || exit 0
	systemctl is-active --quiet smbd || { log "smbd war down - Neustart"; sudo -n systemctl restart smbd; }
)

job_cam_import() (    # jede Minute
	cfg autoimport_CAM 1 || exit 0
	mapfile -d '' -t files < <(find "$MUSIC/CAM" -type f -mmin +5 -print0)
	[ "${#files[@]}" -gt 0 ] || exit 0
	dir="$MUSIC/import/MC-$(date +%Y-%m-%d_%H-%M-%S)"
	mkdir -p "$dir"
	for f in "${files[@]}"; do mv -n -- "$f" "$dir/" 2>/dev/null || sudo -n mv -n -- "$f" "$dir/"; done
)

job_clean_filenames() ( # */15 (6.sh): a.b.c -> a.c, nie überschreiben
	DIR="$MUSIC/clean-filenames"
	find "$DIR" -type f -not -iname '*3dsbs*' -not -name '.*' -iname '*.*.*' -mmin +1 -print0 \
	| while IFS= read -r -d '' old; do
		d=$(dirname "$old"); b=$(basename "$old")
		ext="${b##*.}"; stem="${b%%.*}"          # a.b.c -> a.c
		target="$d/$stem.$ext"; n=1
		while [ -e "$target" ]; do target="$d/${stem}_$n.$ext"; n=$((n+1)); done
		echo "$old -> $target"
		mv -n -- "$old" "$target" || echo "FEHLER: $old" >&2
	done
)

job_slices() (        # jede Minute
	d="$TOOLS/10s-slices"
	[ -n "$(find "$d" -maxdepth 1 -type f -print -quit 2>/dev/null)" ] || exit 0
	recent "$d" 1 && exit 0
	find "$d" -maxdepth 1 -type f -mmin +1 -iname '*.mp4' -print0 | while IFS= read -r -d '' file; do
		tmp=$(mktemp -d "$d/.slice.XXXXXX") || continue
		if ffmpeg -nostdin -fflags +genpts -i "$file" -c:v libx264 -g 1 -c:a aac -f segment -segment_time 10 \
			-segment_format_options movflags=+frag_keyframe+empty_moov -reset_timestamps 1 "$tmp/output%09d.mp4" \
			&& [ -n "$(find "$tmp" -name 'output*.mp4' -size +0 -print -quit)" ]; then
			rm -f -- "$file" && mkdir -p -- "$file" && mv -- "$tmp"/output*.mp4 "$file"/
		else
			echo "FEHLER: $file bleibt erhalten" >&2
		fi
		rm -rf "$tmp"
	done
)

job_delete_ipfs() (   # */5
	d="$MUSIC/delete-from-ipfs"
	recent "$d" 10 && exit 0
	[ -n "$(find "$d" -name ipfs-urls.txt -print -quit 2>/dev/null)" ] || exit 0
	find "$d" -type f -not -name ipfs-urls.txt -delete
	find "$d" -name ipfs-urls.txt -print0 | while IFS= read -r -d '' file; do
		cut -d';' -f1 "$file" | while IFS= read -r dat; do
			valid_cid "$dat" || continue
			"$IPFS" pin rm "$dat" 2>/dev/null
		done
		rm -f -- "$file"
	done
	find "$d" -type l -delete
	find "$d" -mindepth 1 -empty -delete
	"$IPFS" repo gc
)

job_concat_mp4() (    # */5
	automation_on || exit 0
	base="$TOOLS/concat-mp4"
	[ -n "$(find "$base" -mindepth 2 -type f -mmin +5 -print -quit 2>/dev/null)" ] || exit 0
	[ -z "$(find "$base" -mindepth 2 -type f -mmin -5 -print -quit 2>/dev/null)" ] || exit 0
	find "$base" -mindepth 1 -maxdepth 1 -type d -print0 | while IFS= read -r -d '' path; do
		name=$(basename "$path")
		recent "$path" 5 && continue
		[ "$(find "$path" -maxdepth 1 -type f -iname '*.mp4' -not -name output.mp4 | wc -l)" -ge 2 ] || continue
		( cd "$path" && mergemp4 ) >> "$LOGDIR/merge.log" 2>&1 || { log "merge fehlgeschlagen: $name"; continue; }
		[ -s "$path/output.mp4" ] || continue
		dest="$base/$name.mp4"; [ -e "$dest" ] && dest="$base/$name.$(date +%s).mp4"
		mv -n -- "$path/output.mp4" "$dest" || continue
		find "$path" -maxdepth 1 -type f -iname '*.mp4' -delete   # nur die Eingaben, nicht "rm *"
		rmdir "$path" 2>/dev/null
	done
)

job_data2web() (      # stündlich
	d="$MUSIC/data2web"
	old_exists "$d" 5 || exit 0
	recent "$d" 5 && exit 0
	[ -e "$d/index.html" ] && exit 0
	id=$(find "$d" -mindepth 1 -maxdepth 1 -print0 | xargs -0 "$IPFS" add -rwQ 2>/dev/null | tail -n1)
	valid_cid "$id" || { log "data2web: ipfs add fehlgeschlagen"; exit 1; }
	h=$(hostname)
	printf '<html><head><script>if (window.location.href != "http://%s:8080/ipfs/%s/") {window.location.href = "http://%s:8080/ipfs/%s/";}</script></head><body style="background-color: rgba(50,50,50, 1.0)"><a href="/ipfs/%s/index.html"></a></body></html>\n' \
		"$h" "$id" "$h" "$id" "$id" > "$d/.index.html.tmp" && mv "$d/.index.html.tmp" "$d/index.html"
)

job_friends() (       # */15 (4.sh): Fremddaten werden validiert, begrenzt und nicht als 777 abgelegt
	FA="$FR_ARCH"
	[ "$(find "$FA" -type f 2>/dev/null | wc -l)" -eq 0 ] && [ "$(wc -l < "$FR_LIST" 2>/dev/null || echo 0)" -gt 0 ] || exit 0
	maxb=$(cfgv maxFriendBytes | tr -dc '0-9'); maxb=$((10#${maxb:-5368709120}))   # 0 = kein Limit
	akey=$(archive_key) || { log "friends: key/group ungültig - Abbruch"; exit 1; }
	kp=${akey:+/$akey}                                                           # Unterverzeichnis des Archivs beim Freund
	tmp=$(mktemp -d) || exit 1
	trap 'rm -rf "$tmp"' EXIT
	mkdir -p "$FR_GLOBAL"
	find "$FA" -type l -delete; find "$FA" -mindepth 1 -empty -delete
	: > "$tmp/ff"
	while IFS= read -r friend; do
		valid_peer "$friend" || { log "Freund ungültig, übersprungen: ${friend:0:20}"; continue; }
		ipns=$(timeout 600 "$IPFS" name resolve "$friend") || continue
		echo "$ipns"
		timeout 600 "$IPFS" get -o "$tmp/index.html" "$ipns/index.html" >/dev/null 2>&1 || continue
		cid=$(cut -d'/' -f3 "$tmp/index.html" | grep -E "$CID_RE" | head -n1)
		valid_cid "$cid" || continue
		echo "$cid"
		timeout 600 "$IPFS" get -o "$tmp/archive.txt" "$cid$kp/archive.txt" >/dev/null 2>&1 || continue
		timeout 600 "$IPFS" get -o "$tmp/ff.part" "$cid$kp/friends.txt" >/dev/null 2>&1 && cat "$tmp/ff.part" >> "$tmp/ff"
		out=$(head -n1 "$tmp/archive.txt" | tr -d '[:space:]')
		valid_cid "$out" || { log "archive.txt von $friend enthält keine gültige CID"; continue; }
		if [ "$maxb" -gt 0 ]; then
			size=$(timeout 120 "$IPFS" files stat --format='<cumulsize>' "/ipfs/$out" 2>/dev/null)
			if [ -z "$size" ] || [ "$size" -gt "$maxb" ] 2>/dev/null; then
				log "Freund $friend: Größe ${size:-unbekannt} > Limit - übersprungen"; continue
			fi
		fi
		mkdir -p "$FA/$friend"
		timeout 600 "$IPFS" get -o "$FA/$friend/" "$out"
		rsync -rt --size-only --ignore-existing --safe-links "$FA/$friend/" "$FR_GLOBAL/"
	done < "$FR_LIST"
	fix_perms "$FA"
	if cfg shareFriends 1; then
		me=$(cat "$MUSIC/ripfs-id.txt" 2>/dev/null)
		cat "$tmp/ff" "$FR_LIST" | grep -E "$PEER_RE" | sort -u \
			| { if valid_peer "$me"; then grep -vxF "$me"; else cat; fi; } > "$tmp/friends.new"
		[ -s "$tmp/friends.new" ] && cp "$tmp/friends.new" "$FR_LIST"
	fi
	case "$(cfgv handleFriendsData)" in
		1) dest="$MUSIC/import/" ;;
		2) dest="$X_IN/" ;;
		3) dest="$D_ONLINE/" ;;
		*) dest="" ;;
	esac
	[ -n "$dest" ] && find "$FR_GLOBAL" -mindepth 1 -maxdepth 1 -exec mv -n {} "$dest" \;
)

job_friends_reset() ( # jede Minute ("manual syn of friends")
	[ -e "$MUSIC/friends-synced" ] && exit 0
	touch "$MUSIC/friends-synced"
	rm -rf "$FR_ARCH"; mkdir -p "$FR_ARCH"
)
job_daily_sync()    ( cfg dailySyncFriends 1 && rm -f "$MUSIC/friends-synced" )
job_random_friends() ( cfg randomFriends 1 && [ "$(wc -l < "$FR_LIST" 2>/dev/null || echo 0)" -eq 0 ] && rm -f "$FR_LIST" )

job_create_all() (    # jede Minute
	cfg createMp3Sampler 1 || exit 0
	[ ! -e "$SEARCH" ] && [ ! -s "$LIST" ] && automation_on || exit 0
	[ -z "$(find "$MUSIC/import" -type f -print -quit 2>/dev/null)" ] || exit 0
	d="$MUSIC/import/@"; mkdir -p "$d"
	: > "$d/.ipfs-urls.txt"
	find "$D_LIVE" "$D_ONLINE" -name ipfs-urls.txt -exec cat {} + >> "$d/.ipfs-urls.txt" 2>/dev/null
	grep -E '\.mp3(;|$)' "$d/.ipfs-urls.txt" | norm_urls | sort -R | uniq | head -n 10 > "$d/ipfs-urls.txt"
	rm -f "$d/.ipfs-urls.txt"                            # Hilfsdatei, soll nicht mit in IPFS landen
	cp "$MUSIC/toolipfs.png" "$d/" 2>/dev/null
)

job_convert_3d() (    # jede Minute
	command -v convert-2-3d.sh >/dev/null 2>&1 || exit 0
	cd "$TOOLS/convert-2-3d/" || exit 0
	find . -type f -not -iname '*sbs*' -iname '*.mp4' -print0 | while IFS= read -r -d '' file; do
		convert-2-3d.sh "$file" && rm -f -- "$file" || echo "FEHLER: $file bleibt erhalten" >&2
	done
)

job_convert_x265() (  # jede Minute
	cd "$TOOLS/convert-2-x265/" || exit 0
	find . -type f -not -iname '*h265*' -iname '*.mp4' -print0 | while IFS= read -r -d '' file; do
		if ffmpeg -nostdin -y -i "$file" -vcodec libx265 "$file.h265.partial.mp4" && [ -s "$file.h265.partial.mp4" ]; then
			mv -f -- "$file.h265.partial.mp4" "$file.h265.mp4" && rm -f -- "$file"
		else
			rm -f -- "$file.h265.partial.mp4"; echo "FEHLER: $file bleibt erhalten" >&2
		fi
	done
)

convert_dir() {       # $1=Ordner $2=Zielendung $3...=ffmpeg-Optionen
	local d=$1 ext=$2 f; shift 2
	[ -n "$(find "$d" -type f -not -iname "*.$ext" -print -quit 2>/dev/null)" ] || return 0
	recent "$d" 10 && return 0
	find "$d" -type f -mmin +5 -not -iname "*.$ext" -print0 | while IFS= read -r -d '' f; do
		if ffmpeg -nostdin -y -i "$f" "$@" "$f.$ext" && [ -s "$f.$ext" ]; then rm -f -- "$f"
		else rm -f -- "$f.$ext"; echo "FEHLER: $f bleibt erhalten" >&2; fi
	done
	find "$d" -mindepth 1 -empty -delete
}
job_convert_mp3() ( convert_dir "$TOOLS/convert-2-mp3/" mp3 -codec:a libmp3lame -qscale:a 0 )
job_convert_mp4() ( convert_dir "$TOOLS/convert-2-mp4/" mp4 -vcodec libx264 -acodec aac )

job_move_exported() ( # */15
	cfg moveExported 1 || exit 0
	[ -n "$(find "$X_OUT/" -type f -not -name .syncStatus -print -quit 2>/dev/null)" ] || exit 0
	symbolizer "$X_OUT/" "$MUSIC/mp3-in/" blackhole
)

job_snapshot() (      # jede Minute (8.sh)
	RUNF="$MUSIC/snapshot.RUNNING"
	[ ! -e "$F_START" ] && [ ! -e "$RUNF" ] && [ ! -e "$F_SNAP" ] && [ -e /tmp/lastId.txt ] || exit 0
	id=$(head -n1 /tmp/lastId.txt | tr -d '[:space:]')
	valid_cid "$id" || { log "snapshot: /tmp/lastId.txt enthält keine gültige CID"; exit 0; }
	touch "$F_SNAP" "$RUNF"; trap 'rm -f "$RUNF"' EXIT
	path="$MUSIC/snapshot"; mkdir -p "$path/data" "$path/archive"; cd "$path" || exit 1
	[ -d "$MUSIC/data-backups" ] && cp -avlnr "$MUSIC/data-backups/." data/
	[ -d "$D_ONLINE" ] && cp -avlnr "$D_ONLINE/." archive/
	wget -w 0 -e robots=off -U "Mozilla/4.0 (compatible; MSIE 6.0; Windows NT 5.1; SV1)" \
		-m --convert-links --page-requisites -nH --level=3 "http://127.0.0.1:8080/ipfs/$id/index.html"
	printf '<html><head><script>window.location.href = "ipfs/%s/index.html";</script></head><body style="background-color: rgba(50,50,50, 1.0)"><a href="ipfs/%s/index.html">START</a></body></html>\n' "$id" "$id" > index.html
	cp index.html "index-$(date +%s).html"
)

job_auto_snapshot() ( cfg autoSnapshot 1 || cfg autoSnapshot 2 && rm -f "$F_SNAP" )

job_backup() (        # stündlich: hardlink-Backups
	B="$MUSIC/data-backups"; mkdir -p "$B"
	prev=$(find "$B" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -n | tail -n1)
	new=$(date +%s)
	opt=(); [ -n "$prev" ] && opt=(--link-dest="$B/$prev")
	rsync -aL "${opt[@]}" "$D_LIVE/" "$B/$new/" || log "Backup-rsync meldete Fehler"
)
job_backup_prune() (  # stündlich: nach Ordnername (Zeitstempel), nicht nach mtime der Dateien
	B="$MUSIC/data-backups"; now=$(date +%s)
	mapfile -t dirs < <(find "$B" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | grep -E '^[0-9]+$' | sort -n)
	keep=2; total=${#dirs[@]}
	for ((i=0; i<total-keep; i++)); do
		[ $((now - dirs[i])) -gt 86400 ] && rm -rf -- "$B/${dirs[i]}"
	done
	find "$B" -mindepth 1 -empty -delete
)

job_snapshot_import() ( # */5
	automation_on || exit 0
	d="$MUSIC/snapshot-import"; r="$MUSIC/snapshotImport.RUNNING"
	[ ! -e "$r" ] || exit 0
	[ -n "$(find "$d" -type f -mmin +15 -name 'Qm*' -print -quit 2>/dev/null)" ] || exit 0
	touch "$r"; trap 'rm -f "$r"' EXIT
	find "$d" -mindepth 1 -type d -name 'Qm*' -exec rm -rf {} +
	find "$d" -type f -mmin +15 -name 'Qm*' -exec "$IPFS" add {} \; -delete
)

job_import_shazam() ( # */15
	cfg importShazam 1 || exit 0
	recent "$MUSIC/mp3-out" 60 && exit 0
	old_exists "$MUSIC/mp3-out" 60 || exit 0
	find "$MUSIC/mp3-out" -mindepth 1 -maxdepth 1 -exec mv -n {} "$MUSIC/import/" \;
)

job_dvd() (           # jede Minute
	sleep 30
	CDF="$MUSIC/CD-IMPORT.RUNNING"; DVF="$MUSIC/DVD-IMPORT.RUNNING"
	[ ! -e "$CDF" ] && [ ! -e "$DVF" ] || exit 0
	disc_present || exit 0
	title=$(lsblk -n -o LABEL,UUID /dev/sr0 2>/dev/null | head -n1 | sed 's/[[:space:]]*$//')
	folder=$(lsblk -n -o LABEL /dev/sr0 2>/dev/null | head -n1 | sed 's/[[:space:]]*$//')
	[ -n "$folder" ] || exit 0
	sf=$(safe_name "$folder"); st=$(safe_name "$title")
	[ -n "$sf" ] && [ -n "$st" ] || exit 0
	[ -e "$OPT/DVDs/$sf/$st.mp4" ] && exit 0
	touch "$DVF"; trap 'rm -f "$DVF"' EXIT
	mkdir -p "$OPT/DVDs/$sf" "$OPT/.DVDs/$sf"
	if HandBrakeCLI --no-dvdnav -O --main-feature --input /dev/sr0 --output "$OPT/.DVDs/$sf/$st.mp4" \
		--format av_mp4 --optimize --encoder x264 --encoder-tune film --encoder-level 3.1 --encoder-preset fast \
		--two-pass --quality 20 --vfr --audio-lang-list ger,eng,\* --aname German,English,\* --aencoder fdk_aac --ab 128 --markers \
		>> "$OPT/DVDs/$sf/import.log" 2>&1; then
		eject /dev/sr0
		rsync -a "$OPT/.DVDs/$sf" "$OPT/DVDs/"
	else
		log "HandBrake fehlgeschlagen: $sf"; eject /dev/sr0
	fi
	rm -rf "$OPT/.DVDs/$sf"
)

job_dvd_move() (
	[ ! -e "$MUSIC/CD-IMPORT.RUNNING" ] && [ ! -e "$MUSIC/DVD-IMPORT.RUNNING" ] && cfg autoimport_DVD 1 || exit 0
	recent "$OPT/DVDs" 10 && exit 0
	old_exists "$OPT/DVDs" 10 || exit 0
	find "$OPT/DVDs" -mindepth 1 -maxdepth 1 -exec mv -n {} "$MUSIC/import/" \;
)

job_cd() (            # jede Minute
	sleep 30
	CDF="$MUSIC/CD-IMPORT.RUNNING"; DVF="$MUSIC/DVD-IMPORT.RUNNING"
	[ ! -e "$CDF" ] && [ ! -e "$DVF" ] || exit 0
	disc_present || exit 0
	title=$(lsblk -n -o LABEL /dev/sr0 2>/dev/null | head -n1 | tr -d '[:space:]')
	[ -z "$title" ] || exit 0          # mit Label = Daten-/Video-Disc, nicht Audio-CD
	touch "$CDF"; trap 'rm -f "$CDF"' EXIT
	d="$OPT/CDs/$(date +%s%N)"; mkdir -p "$d"; cd "$d" || exit 1
	if cdparanoia -XYB; then
		find . -iname '*.wav' -exec lame --r3mix {} \; -delete
	else
		log "cdparanoia fehlgeschlagen"
	fi
	eject /dev/sr0                      # immer auswerfen, sonst Endlos-Wiederholung jede Minute
	find "$OPT/CDs/" -mindepth 1 -empty -delete
)

job_cd_move() (
	[ ! -e "$MUSIC/CD-IMPORT.RUNNING" ] && [ ! -e "$MUSIC/DVD-IMPORT.RUNNING" ] || exit 0
	recent "$OPT/CDs" 10 && exit 0
	old_exists "$OPT/CDs" 10 || exit 0
	case "$(cfgv autoimport_CD)" in
		2) dest="$MUSIC/mp3-in/" ;;
		1) dest="$MUSIC/import/" ;;
		*) exit 0 ;;
	esac
	find "$OPT/CDs" -mindepth 1 -maxdepth 1 -exec mv -n {} "$dest" \;
)

job_export() (        # */5: eine Runde, keine Endlosschleife mehr
	automation_on || exit 0
	e="$X_IN"; EF="$MUSIC/ipfs-urls.EXPORT-RUNNING"
	old_exists "$e" 5 || exit 0
	recent "$e" 5 && exit 0
	[ ! -e "$EF" ] || exit 0
	touch "$EF"; trap 'rm -f "$EF"' EXIT
	find "$e" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | shuf | while IFS= read -r name; do
		automation_on || break
		cd "$e/$name" 2>/dev/null || continue          # (kann schon als leerer Ordner entfernt worden sein)
		b2i_rebuild
		flatten_into "$e/$name" "$e/$name"
		# *.txt und *.m3u (z. B. ipfs-urls.txt, Playlisten) werden nicht nach exported übernommen. Sie kommen nach
		# trash/ (dort nach ca. 2 h gelöscht), damit der Ordner nicht erneut verarbeitet und neu geladen wird.
		ign="$MUSIC/trash/export-$name-$(date +%s)"
		if [ -n "$(find "$e/$name" -maxdepth 1 -type f \( -iname '*.txt' -o -iname '*.m3u' \) -print -quit)" ]; then
			mkdir -p "$ign" \
			&& find "$e/$name" -maxdepth 1 -type f \( -iname '*.txt' -o -iname '*.m3u' \) -exec mv -n -t "$ign" {} + \
			&& find "$ign" -type f -exec touch {} +                 # Frist von 2 h beginnt jetzt
		fi
		find "$e" -mindepth 1 -empty -delete
		# übrige Dateien nach exported/<name>/: nie überschreiben; identische Datei schon vorhanden = Quelle löschen,
		# gleicher Name mit anderem Inhalt = mit Zählerpräfix ablegen
		if [ -n "$(find "$e/$name" -maxdepth 1 -type f -print -quit 2>/dev/null)" ]; then
			x="$X_OUT/$name"; mkdir -p "$x"
			find "$e/$name" -maxdepth 1 -type f -print0 | while IFS= read -r -d '' f; do
				b=${f##*/}; dest="$x/$b"; n=1
				if [ -e "$dest" ] && cmp -s "$f" "$dest"; then rm -f -- "$f"; continue; fi
				while [ -e "$dest" ]; do dest="$x/${n}_$b"; n=$((n+1)); done
				mv -n -- "$f" "$dest"
			done
			fix_perms "$X_OUT"
		fi
		# Aufräumen: nur Symlinks und leere Ordner bleiben übrig -> weg (auch der Ordner export/<name> selbst)
		cd "$e" || continue
		find "$e/$name" -type l -delete 2>/dev/null
		find "$e/$name" -depth -type d -empty -delete 2>/dev/null
	done
	exit 0
)

make_links() (        # $1 = Basisordner; Menschen-lesbare Symlinks
	cd "$1" 2>/dev/null || exit 0
	find . -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | while IFS= read -r dir; do
		grep -q '^Qm' "$dir/ipfs-urls.txt" 2>/dev/null || continue
		if [ -n "$(tr -d '[:space:]' < "$dir/ipfs-urls-import-searchlist.txt" 2>/dev/null)" ]; then
			data=$(head -n1 "$dir/ipfs-urls-import-searchlist.txt")
		else data='no title'; fi
		name=$(printf '%s' "$data" | sed 's/\///g; s/\./_/g; s/\r//g; s/:/-/g; s/ /+/g')
		[ -n "$name" ] || continue
		ln -s -- "$dir" "$name" 2>/dev/null
	done
)
job_links_data()    ( make_links "$D_LIVE" )
job_links_archive() ( make_links "$D_ONLINE" )

job_stop_button() (   # jede Minute
	[ -e "$F_STOP" ] && exit 0
	touch "$F_START" "$F_STOP" "$F_ROT_LIST" "$F_ROT_DATA"
)

job_list_build() (    # jede Minute
	[ ! -s "$LIST" ] && automation_on && [ ! -e "$F_ROT_LIST" ] || exit 0
	touch "$LIST"
	[ -n "$(ls -A "$D_LIVE" 2>/dev/null)" ] || exit 0
	{
		# Standard: Suchbegriffe aus den sichtbaren symbolischen Ordnern (der Link wird verfolgt)
		find "$D_LIVE" -mindepth 1 -maxdepth 1 -type l -not -name '.*' -print0 \
			| while IFS= read -r -d '' l; do awk 'NF' "$l/ipfs-urls-import-searchlist.txt" 2>/dev/null; done
		# Optional (fetchListHiddenDirs:1): zusätzlich die realen, auch versteckten Ordner (.<md5>) - wie früher
		cfg fetchListHiddenDirs 1 \
			&& find "$D_LIVE" -mindepth 2 -name ipfs-urls-import-searchlist.txt -exec awk 'NF' {} + 2>/dev/null
	} | sort -u >> "$LIST"
	touch "$F_ROT_DATA"
)
job_list_rotate() (   # jede Minute
	[ -z "$(find "$MUSIC/import" -type f -print -quit 2>/dev/null)" ] && automation_on && [ ! -e "$F_ROT_DATA" ] || exit 0
	find "$D_LIVE" -mindepth 1 -maxdepth 1 -not -name '.*' -exec cp -avLnr {} "$MUSIC/import/" \;
	touch "$F_ROT_LIST"
)

job_from_yt() (       # jede Minute (mit 30 s Versatz)
	sleep 30
	[ ! -e "$MUSIC/.import" ] && [ ! -e "$SEARCH" ] && ! import_flag && automation_on && [ -e "$F_YT" ] || exit 0
	[ -z "$(find "$MUSIC/import" -print -quit -mindepth 1 2>/dev/null)" ] || exit 0
	[ -s "$LIST" ] || exit 0
	tail -n1 "$LIST" > "$SEARCH" && sed -i '$ d' "$LIST"
	rm -f "$F_YT"; touch "$LIST"
	sed -i 's/ /+/g' "$LIST"
)

#######################################################################
# System: Programme, Dienste (tor, ipfs, samba) und Samba-Freigabe "ToolIPFS"
#######################################################################
SMB_CONF=${RIPFSD_SMB_CONF:-/etc/samba/smb.conf}
can_sudo() { sudo -n true 2>/dev/null; }
# eine Warnung höchstens einmal pro Stunde ins Log schreiben ($1 = Schlüssel, $2 = Text)
warn_once() {
	local f="$RUN/warn.$1"
	if [ ! -f "$f" ] || [ -n "$(find "$f" -mmin +60 -print 2>/dev/null)" ]; then log "$2"; mkdir -p "$RUN"; touch "$f"; fi
}

# alle Programme, die ripfsd.sh benutzt, per apt nachinstallieren (Befehl -> Paket)
ensure_packages() {
	local -A PKG=([tor]=tor [ffmpeg]=ffmpeg [ffprobe]=ffmpeg [cdparanoia]=cdparanoia [HandBrakeCLI]=handbrake-cli [mpg123]=mpg123
		[smbd]=samba [testparm]=samba-common-bin [lame]=lame [eject]=eject [convert]=imagemagick [mogrify]=imagemagick
		[rsync]=rsync [wget]=wget [curl]=curl [qrencode]=qrencode [amixer]=alsa-utils [unzip]=unzip)
	local c miss=() pk
	for c in "${!PKG[@]}"; do command -v "$c" >/dev/null 2>&1 || miss+=("${PKG[$c]}"); done
	[ "${#miss[@]}" -gt 0 ] || return 0
	mapfile -t pk < <(printf '%s\n' "${miss[@]}" | sort -u)
	command -v apt-get >/dev/null 2>&1 || { log "system: apt-get nicht gefunden - bitte von Hand installieren: ${pk[*]}"; return 1; }
	apt_need "${pk[@]}"
}

# ipfs (Kubo) installieren, wenn es fehlt (nur installieren, nie automatisch aktualisieren). Quellen der Reihe nach:
# 1. GitHub-Release ipfs/kubo (Dateien über die API gesucht), 2. dist.ipfs.tech, 3. apt-Paket "kubo"
install_ipfs() (
	command -v ipfs >/dev/null 2>&1 && exit 0
	command -v curl >/dev/null 2>&1 || { log "ipfs: curl fehlt - Installation nicht möglich"; exit 1; }
	case $(uname -m) in x86_64|amd64) a=linux-amd64 ;; aarch64|arm64) a=linux-arm64 ;; armv7l|armv7) a=linux-arm ;; *) a=""; log "ipfs: für Architektur $(uname -m) gibt es keine fertige Datei - versuche das apt-Paket" ;; esac
	tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
	kubo_fetch() {   # $1 = Archiv-Adresse, $2 = Adresse der SHA-512-Datei (darf leer sein); entpackt nach $tmp/kubo
		rm -rf "$tmp/kubo" "$tmp/k.tgz" "$tmp/k.sum"
		gh_download "$1" "$tmp/k.tgz" || { log "ipfs: Download fehlgeschlagen: $1 ($(gh_err))"; return 1; }
		if [ -n "$2" ] && gh_download "$2" "$tmp/k.sum"; then
			[ "$(awk '{print $1; exit}' "$tmp/k.sum")" = "$(sha512sum "$tmp/k.tgz" | cut -d' ' -f1)" ] || { log "ipfs: Prüfsumme stimmt nicht: $1"; return 1; }
		else
			log "ipfs: keine Prüfsumme verfügbar - $1 ist nur per TLS gesichert"
		fi
		tar -xzf "$tmp/k.tgz" -C "$tmp" kubo/ipfs 2>/dev/null && "$tmp/kubo/ipfs" --version >/dev/null 2>&1 || { log "ipfs: Archiv unbrauchbar oder Programm startet nicht: $1"; return 1; }
	}
	src=""
	if [ -n "$a" ]; then
		assets=$(gh_assets ipfs/kubo)
		url=$(printf '%s\n' "$assets" | grep -E "/kubo_v[0-9.]+_${a}\.tar\.gz$" | head -n1)
		if [ -n "$url" ]; then
			sum=$(printf '%s\n' "$assets" | grep -F "${url##*/}.sha512" | head -n1)
			kubo_fetch "$url" "$sum" && src="GitHub ($url)"
		else
			log "ipfs: in der GitHub-Release von ipfs/kubo ist keine Datei für $a aufgeführt ($(gh_err))"
		fi
		if [ -z "$src" ]; then
			tag=$(gh_latest_tag ipfs/kubo) || tag=""
			if [[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
				f="kubo_${tag}_${a}.tar.gz"; u="https://dist.ipfs.tech/kubo/$tag/$f"
				kubo_fetch "$u" "$u.sha512" && src="dist.ipfs.tech ($u)"
			else
				log "ipfs: neueste Kubo-Version nicht ermittelbar ('$tag', $(gh_err))"
			fi
		fi
	fi
	if [ -n "$src" ]; then
		mkdir -p "$HOME/.local/bin" && mv -f "$tmp/kubo/ipfs" "$HOME/.local/bin/ipfs.new" && mv -f "$HOME/.local/bin/ipfs.new" "$HOME/.local/bin/ipfs" \
			&& log "ipfs installiert: $HOME/.local/bin/ipfs - Quelle: $src" && exit 0
		exit 1
	fi
	if command -v apt-get >/dev/null 2>&1 && apt-cache show kubo >/dev/null 2>&1; then
		apt_need kubo; command -v ipfs >/dev/null 2>&1 && { log "ipfs: aus dem apt-Paket kubo installiert"; exit 0; }
	fi
	log "ipfs: keine Quelle erreichbar (GitHub, dist.ipfs.tech, apt) - Netzwerk/Proxy prüfen oder von Hand installieren: https://docs.ipfs.tech/install/command-line/"
	exit 1
)

# songrec (Titelerkennung) installieren, wenn es fehlt. Quellen: 1. apt-Paket, 2. GitHub-Release marin-m/SongRec
# (AppImage oder .deb, über die API gesucht)
install_songrec() (
	command -v songrec >/dev/null 2>&1 && exit 0
	if command -v apt-get >/dev/null 2>&1 && apt-cache show songrec >/dev/null 2>&1; then
		apt_need songrec; command -v songrec >/dev/null 2>&1 && { log "songrec: aus dem apt-Paket installiert"; exit 0; }
	fi
	command -v curl >/dev/null 2>&1 || { log "songrec: curl fehlt - Installation nicht möglich"; exit 1; }
	case $(uname -m) in x86_64|amd64) pat='(x86_64|amd64)' ;; aarch64|arm64) pat='(aarch64|arm64)' ;; *) pat='' ;; esac
	assets=$(gh_assets marin-m/SongRec)
	img=""; deb=""
	if [ -n "$pat" ]; then
		img=$(printf '%s\n' "$assets" | grep -iE "$pat.*\.AppImage$|\.AppImage.*$pat" | head -n1)
		deb=$(printf '%s\n' "$assets" | grep -iE "$pat.*\.deb$" | head -n1)
	fi
	tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
	if [ -n "$img" ]; then
		gh_download "$img" "$tmp/songrec.AppImage" || { log "songrec: Download fehlgeschlagen: $img ($(gh_err))"; exit 1; }
		chmod 755 "$tmp/songrec.AppImage"
		"$tmp/songrec.AppImage" --appimage-extract-and-run --help >/dev/null 2>&1 || "$tmp/songrec.AppImage" --help >/dev/null 2>&1 \
			|| { log "songrec: AppImage startet nicht (FUSE/Bibliotheken fehlen?)"; exit 1; }
		d="$HOME/.local/share/ripfsd"; mkdir -p "$d" "$HOME/.local/bin"
		mv -f "$tmp/songrec.AppImage" "$d/songrec.AppImage"
		printf '#!/bin/sh\nimg="%s"\n"$img" --help >/dev/null 2>&1 && exec "$img" "$@"\nexec "$img" --appimage-extract-and-run "$@"\n' "$d/songrec.AppImage" > "$HOME/.local/bin/songrec.new"
		chmod 755 "$HOME/.local/bin/songrec.new" && mv -f "$HOME/.local/bin/songrec.new" "$HOME/.local/bin/songrec"
		log "songrec: AppImage von GitHub installiert ($img)"; exit 0
	elif [ -n "$deb" ]; then
		gh_download "$deb" "$tmp/songrec.deb" || { log "songrec: Download fehlgeschlagen: $deb ($(gh_err))"; exit 1; }
		can_sudo || { log "songrec: sudo -n fehlt - bitte von Hand: sudo apt install ./songrec.deb ($deb)"; exit 1; }
		sudo -n env DEBIAN_FRONTEND=noninteractive apt-get install -y "$tmp/songrec.deb" >> "$LOGDIR/apt.log" 2>&1 \
			&& command -v songrec >/dev/null 2>&1 && { log "songrec: .deb von GitHub installiert ($deb)"; exit 0; }
		log "songrec: Installation des .deb fehlgeschlagen (Log: apt.log)"; exit 1
	fi
	log "songrec: die GitHub-Release hat keine passende Datei ($(printf '%s\n' "$assets" | grep -c .) Datei(en) aufgeführt) und es gibt kein apt-Paket - versuche Flatpak"
	# Flatpak (Flathub baut SongRec aus dem GitHub-Quelltext). Groß, weil die Laufzeit mitkommt - dauert einige Minuten.
	fl="$LOGDIR/songrec_flatpak.log"
	command -v flatpak >/dev/null 2>&1 || apt_need flatpak >/dev/null 2>&1
	if command -v flatpak >/dev/null 2>&1; then
		app=com.github.marinm.songrec
		{ flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo \
		  && flatpak install --user -y --noninteractive flathub "$app" \
		  && flatpak override --user --filesystem=host "$app"; } >> "$fl" 2>&1 \
		&& {
			mkdir -p "$HOME/.local/bin"
			printf '#!/bin/sh\nexec flatpak run --user %s "$@"\n' "$app" > "$HOME/.local/bin/songrec.new"
			chmod 755 "$HOME/.local/bin/songrec.new" && mv -f "$HOME/.local/bin/songrec.new" "$HOME/.local/bin/songrec"
			log "songrec: über Flatpak installiert ($app, Aufruf: $HOME/.local/bin/songrec)"; exit 0
		}
		log "songrec: Flatpak-Installation fehlgeschlagen (Log: songrec_flatpak.log)"
	else
		log "songrec: flatpak lässt sich nicht installieren"
	fi
	log "songrec: bitte von Hand installieren: https://github.com/marin-m/SongRec (z. B. cargo install songrec)"
	exit 1
)

# systemd-Dienst sicherstellen: aktiviert (Start beim Booten) und gestartet
unit_exists() { systemctl list-unit-files "$1.service" 2>/dev/null | grep -q "^$1\.service"; }
ensure_unit() {
	unit_exists "$1" || return 2
	if ! systemctl is-enabled --quiet "$1" 2>/dev/null; then
		can_sudo && sudo -n systemctl enable "$1" >/dev/null 2>&1 && log "system: $1 für den Start beim Booten aktiviert"
	fi
	if ! systemctl is-active --quiet "$1" 2>/dev/null; then
		can_sudo || { warn_once "unit.$1" "system: $1 läuft nicht und sudo -n fehlt - bitte starten: sudo systemctl enable --now $1"; return 1; }
		sudo -n systemctl start "$1" >/dev/null 2>&1 && log "system: $1 gestartet" || { warn_once "unit.$1" "system: $1 lässt sich nicht starten (journalctl -u $1)"; return 1; }
	fi
	return 0
}
# tor, samba und ipfs müssen laufen ($1 = noipfs: ipfs nicht prüfen, z. B. beim Start, bevor der Daemon gestartet wurde)
ensure_services() {
	command -v systemctl >/dev/null 2>&1 || { warn_once systemd "system: systemctl fehlt (kein systemd) - tor und samba bitte selbst starten"; return 1; }
	ensure_unit tor; pgrep -x tor >/dev/null 2>&1 || ensure_unit tor@default
	pgrep -x tor >/dev/null 2>&1 || warn_once tor "system: tor läuft nicht"
	ensure_unit smbd; ensure_unit nmbd
	pgrep -x smbd >/dev/null 2>&1 || warn_once smbd "system: samba (smbd) läuft nicht"
	if [ "${1:-}" != noipfs ] && ! pgrep -u "$(id -u)" -x ipfs >/dev/null 2>&1; then
		warn_once ipfs "system: ipfs läuft nicht - loop_ipfs startet den Daemon neu (Log: ipfs-daemon.log)"
	fi
	return 0
}

# Samba-Freigabe "ToolIPFS": der Musikordner, anonymer Zugriff (guest). Die eigenen Blöcke in smb.conf sind markiert.
setup_samba() {
	[ "$(cfgv sambaShare)" = 0 ] && return 0
	command -v smbd >/dev/null 2>&1 || { warn_once smbconf "samba: smbd ist nicht installiert - Freigabe ToolIPFS nicht eingerichtet"; return 1; }
	[ -f "$SMB_CONF" ] || { warn_once smbconf "samba: $SMB_CONF fehlt"; return 1; }
	can_sudo || { warn_once smbconf "samba: sudo -n fehlt - Freigabe ToolIPFS nicht eingerichtet"; return 1; }
	local user grp ro=no stripped new gblock cur
	user=$(id -un); grp=$(id -gn); [ "$(cfgv sambaGuestWrite)" = 0 ] && ro=yes
	mkdir -p "$MUSIC"
	stripped=$(mktemp); new=$(mktemp)
	# eigene Blöcke entfernen und Leerzeilen am Ende abschneiden (sonst wüchse die Datei bei jedem Lauf um eine Leerzeile)
	awk '/^# BEGIN ToolIPFS (global|share)/{s=1; next} /^# END ToolIPFS (global|share)/{s=0; next} !s{a[++n]=$0} END{while(n>0 && a[n] ~ /^[[:space:]]*$/) n--; for(i=1;i<=n;i++) print a[i]}' "$SMB_CONF" > "$stripped"
	if grep -qiE '^\[ToolIPFS\]' "$stripped"; then
		warn_once smbconf "samba: in $SMB_CONF gibt es schon eine eigene Freigabe [ToolIPFS] - sie bleibt unverändert"
		rm -f "$stripped" "$new"; return 0
	fi
	# Anonymer Zugriff braucht in [global] "map to guest = Bad User"
	cur=$(testparm -s -v --parameter-name="map to guest" "$stripped" 2>/dev/null | tr -d ' \r\n' | tr 'A-Z' 'a-z')
	gblock=""; [ "$cur" = baduser ] || gblock=$'# BEGIN ToolIPFS global\n   map to guest = Bad User\n# END ToolIPFS global'
	GB="$gblock" awk '
		/^\[global\]/ {g=1; print; next}
		/^\[/ { if (g && !d && ENVIRON["GB"] != "") {print ENVIRON["GB"]; d=1} g=0 }
		{print}
		END { if (g && !d && ENVIRON["GB"] != "") print ENVIRON["GB"] }' "$stripped" > "$new"
	cat >> "$new" <<EOS

# BEGIN ToolIPFS share
[ToolIPFS]
   comment = ToolIPFS
   path = $MUSIC
   browseable = yes
   guest ok = yes
   guest only = yes
   read only = $ro
   force user = $user
   force group = $grp
   create mask = 0666
   directory mask = 0777
# END ToolIPFS share
EOS
	if cmp -s "$new" "$SMB_CONF"; then rm -f "$stripped" "$new"; return 0; fi
	if command -v testparm >/dev/null 2>&1 && ! testparm -s "$new" >/dev/null 2>&1; then
		log "samba: die neue Konfiguration ist ungültig - $SMB_CONF bleibt unverändert"; rm -f "$stripped" "$new"; return 1
	fi
	[ -e "$SMB_CONF.toolipfs.bak" ] || sudo -n cp -p "$SMB_CONF" "$SMB_CONF.toolipfs.bak"
	if sudo -n install -m 644 "$new" "$SMB_CONF"; then
		sudo -n smbcontrol all reload-config >/dev/null 2>&1 || sudo -n systemctl reload-or-restart smbd >/dev/null 2>&1
		log "samba: Freigabe ToolIPFS ($MUSIC, anonym, $([ "$ro" = no ] && echo lesen+schreiben || echo nur lesen)) eingerichtet; Sicherung: $SMB_CONF.toolipfs.bak"
		# Firewall (ufw), falls aktiv: Samba zulassen
		if command -v ufw >/dev/null 2>&1 && sudo -n ufw status 2>/dev/null | grep -qi 'Status: active'; then
			sudo -n ufw status 2>/dev/null | grep -qi 'Samba' || { sudo -n ufw allow Samba >/dev/null 2>&1 && log "samba: ufw-Regel 'Samba' hinzugefügt"; }
		fi
	else
		log "samba: $SMB_CONF konnte nicht geschrieben werden"; rm -f "$stripped" "$new"; return 1
	fi
	rm -f "$stripped" "$new"; return 0
}

# alles zusammen (beim Start des Daemons und von Hand: ripfsd.sh setup)
# Zustand der wichtigsten Programme ins Log: Pfad und Version (ein nicht startendes ipfs/songrec wird als Fehler gemeldet)
system_report() {
	local c p v
	for c in ipfs songrec tor ffmpeg cdparanoia HandBrakeCLI mpg123 smbd yt-dlp; do
		[ "$c" = yt-dlp ] && p=$YTDLP || p=$(command -v "$c" 2>/dev/null)
		if [ -z "$p" ] || [ ! -x "$p" ]; then log "system: $c: FEHLT"; continue; fi
		v=$(timeout 10 "$p" --version 2>&1 | head -n1 | cut -c1-70);
		if { [ "$c" = ipfs ] || [ "$c" = songrec ]; } && [ -z "$v" ]; then log "system: $c: $p lässt sich NICHT starten"
		else log "system: $c: $p ${v:+($v)}"; fi
	done
}

# $1 = bg: songrec (kann lange dauern) im Hintergrund installieren, Meldungen in logs/songrec_install.log
ensure_system() {
	[ "$(cfgv ensureSystem)" = 0 ] && return 0
	log "system: Programme und Dienste werden geprüft"
	ensure_packages
	install_ipfs; IPFS=$(command -v ipfs || echo "$IPFS")
	if [ "${1:-}" = bg ]; then ( install_songrec >> "$LOGDIR/songrec_install.log" 2>&1 ) 200>&- & else install_songrec; fi
	ensure_services noipfs
	setup_samba
	system_report
	return 0
}
job_services()    ( [ "$(cfgv ensureSystem)" = 0 ] && exit 0; ensure_services; exit 0 )      # */5
job_samba_setup() ( [ "$(cfgv ensureSystem)" = 0 ] && exit 0; setup_samba; exit 0 )          # stündlich

#######################################################################
# yt-dlp von GitHub: installieren, prüfen (SHA-256), aktuell halten; Voraussetzungen sicherstellen
#######################################################################
# neuester Release-Tag eines GitHub-Projekts (ohne API-Limit über die Weiterleitung von /releases/latest)
gh_latest_tag() {
	local u; u=$(curl -fsSIL --proto =https --proto-redir =https --tlsv1.2 --max-time 60 -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest" 2>/dev/null) || return 1
	[[ $u == */releases/tag/* ]] || return 1
	printf '%s' "${u##*/}"
}
gh_download() { mkdir -p "$RUN"; curl -fsSL --proto =https --proto-redir =https --tlsv1.2 --max-time 900 --max-filesize 400000000 -o "$2" "$1" 2>"$RUN/gh.err"; }
gh_err() { head -c 160 "$RUN/gh.err" 2>/dev/null | tr '\n' ' '; }                # letzte curl-Fehlermeldung
# alle Dateien der neuesten GitHub-Release eines Projekts (Download-Adressen), über die API - Namen werden nicht geraten
gh_assets() {
	mkdir -p "$RUN"
	curl -fsSL --proto =https --proto-redir =https --tlsv1.2 --max-time 60 -H 'Accept: application/vnd.github+json' "https://api.github.com/repos/$1/releases/latest" 2>"$RUN/gh.err" \
		| grep -oE '"browser_download_url": *"[^"]+"' | sed -E 's/.*"(https[^"]+)"$/\1/'
}

# fehlende Pakete per apt nachinstallieren (nur mit sudo -n); sonst klare Meldung
apt_need() {
	[ "$#" -gt 0 ] || return 0
	if sudo -n true 2>/dev/null; then
		log "installiere fehlende Pakete: $*"
		{ sudo -n apt-get update; sudo -n env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"; } >> "$LOGDIR/apt.log" 2>&1 || { log "apt-get install fehlgeschlagen: $*"; return 1; }
	else
		log "Voraussetzung fehlt: $* - bitte installieren: sudo apt install $*"; return 1
	fi
}

# Python >= 3.10 finden (nur für die Python-Variante von yt-dlp nötig); Ausgabe: Pfad
find_python() {
	local c
	for c in python3.14 python3.13 python3.12 python3.11 python3.10 python3; do
		command -v "$c" >/dev/null 2>&1 || continue
		"$c" -c 'import sys; sys.exit(0 if sys.version_info >= (3,10) else 1)' 2>/dev/null && { command -v "$c"; return 0; }
	done
	return 1
}

# Release-Datei passend zur Architektur: eigenständige Programme (bringen Python mit), sonst die Python-Datei
ytdlp_asset() {
	local m musl=""; m=$(uname -m)
	ldd --version 2>&1 | grep -qi musl && musl=1
	case $m in
		x86_64|amd64)   [ -n "$musl" ] && echo yt-dlp_musllinux         || echo yt-dlp_linux ;;
		aarch64|arm64)  [ -n "$musl" ] && echo yt-dlp_musllinux_aarch64 || echo yt-dlp_linux_aarch64 ;;
		armv7l|armv7)   echo yt-dlp_linux_armv7l ;;
		*)              echo yt-dlp ;;
	esac
}

# JavaScript-Laufzeit für YouTube sicherstellen: vorhandenes deno/bun/node>=20/qjs genügt, sonst deno von GitHub
node_ok() { command -v node >/dev/null 2>&1 && node -e 'process.exit(+process.versions.node.split(".")[0] >= 20 ? 0 : 1)' 2>/dev/null; }
ytdlp_js_args() {
	if command -v deno >/dev/null 2>&1; then :
	elif command -v bun >/dev/null 2>&1; then echo "--js-runtimes bun"
	elif node_ok; then echo "--js-runtimes node"
	elif command -v qjs >/dev/null 2>&1; then echo "--js-runtimes quickjs"; fi
}
ensure_deno() (
	[ "$(cfgv ytdlpDeno)" = 0 ] && exit 0
	dtag=$(gh_latest_tag denoland/deno) || { log "deno: neueste Version nicht ermittelbar"; exit 1; }
	if [ -x "$DENO" ]; then
		[ "$("$DENO" --version 2>/dev/null | awk 'NR==1{print $2}')" = "${dtag#v}" ] && exit 0      # eigenes deno ist aktuell
	else
		{ command -v deno || command -v bun || node_ok && echo ok || command -v qjs; } >/dev/null 2>&1 && exit 0   # andere Laufzeit vorhanden
	fi
	case $(uname -m) in x86_64|amd64) tr_=x86_64-unknown-linux-gnu ;; aarch64|arm64) tr_=aarch64-unknown-linux-gnu ;; *) log "deno: Architektur $(uname -m) nicht unterstützt - bitte node >= 20 installieren"; exit 1 ;; esac
	command -v unzip >/dev/null 2>&1 || apt_need unzip || exit 1
	tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
	base="https://github.com/denoland/deno/releases/download/$dtag/deno-$tr_.zip"
	gh_download "$base" "$tmp/d.zip" || { log "deno: Download fehlgeschlagen"; exit 1; }
	if gh_download "$base.sha256sum" "$tmp/d.sum" 2>/dev/null; then       # Prüfsumme, wenn GitHub eine bereitstellt
		[ "$(awk '{print $1}' "$tmp/d.sum")" = "$(sha256sum "$tmp/d.zip" | cut -d' ' -f1)" ] || { log "deno: Prüfsumme stimmt nicht - abgebrochen"; exit 1; }
	else log "deno: keine Prüfsumme bei GitHub gefunden - Download nur per TLS gesichert"; fi
	unzip -oq "$tmp/d.zip" -d "$tmp" && chmod 755 "$tmp/deno" && "$tmp/deno" --version >/dev/null 2>&1 || { log "deno: Programm lässt sich nicht starten"; exit 1; }
	mkdir -p "$(dirname "$DENO")" && mv -f "$tmp/deno" "$DENO.new" && mv -f "$DENO.new" "$DENO" && log "deno $dtag installiert: $DENO"
)

# yt-dlp installieren bzw. aktualisieren; $1=1 erzwingt die Prüfung (ignoriert ytdlpUpdateHours)
job_ytdlp() (
	force=${1:-0}
	mkdir -p "$RUN"
	exec 8>"$RUN/ytdlp.lock"
	if [ "$force" = 1 ]; then flock -w 900 8 || exit 1; else flock -n 8 || exit 0; fi
	hrs=$(cfgv ytdlpUpdateHours | tr -dc '0-9'); hrs=$((10#${hrs:-24}))
	stamp="$MUSIC/.ytdlp-last-check"
	if [ "$force" != 1 ] && [ -x "$YTDLP" ]; then
		[ "$hrs" -eq 0 ] && exit 0
		if [ -f "$stamp" ]; then age=$(( $(date +%s) - $(stat -c %Y "$stamp") )); [ "$age" -lt $((hrs * 3600 - 300)) ] && exit 0; fi
	fi
	# Voraussetzungen: curl (Download), ffmpeg (Zusammenführen/Umwandeln)
	need=(); command -v curl >/dev/null 2>&1 || need+=(curl ca-certificates)
	command -v ffmpeg >/dev/null 2>&1 && command -v ffprobe >/dev/null 2>&1 || need+=(ffmpeg)
	[ "${#need[@]}" -gt 0 ] && apt_need "${need[@]}"
	command -v curl >/dev/null 2>&1 || { log "yt-dlp: curl fehlt - Installation nicht möglich"; exit 1; }
	tag=$(gh_latest_tag yt-dlp/yt-dlp) || { log "yt-dlp: neueste Version auf GitHub nicht ermittelbar"; exit 1; }
	[[ $tag =~ ^[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$ ]] || { log "yt-dlp: unerwartete Versionsnummer '$tag'"; exit 1; }
	touch "$stamp"
	cur=""; [ -x "$YTDLP" ] && cur=$("$YTDLP" --version 2>/dev/null | head -n1)
	if [ "$cur" = "$tag" ]; then
		log "yt-dlp ist aktuell ($cur)"
	else
		tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
		url="https://github.com/yt-dlp/yt-dlp/releases/download/$tag"
		gh_download "$url/SHA2-256SUMS" "$tmp/sums" || { log "yt-dlp: Prüfsummen von GitHub nicht ladbar - abgebrochen"; exit 1; }
		asset=$(ytdlp_asset); ok=0
		for try in 1 2; do
			gh_download "$url/$asset" "$tmp/$asset" || { log "yt-dlp: Download von $asset fehlgeschlagen"; exit 1; }
			want=$(awk -v f="$asset" '$2==f || $2=="*"f {print $1; exit}' "$tmp/sums")
			[ -n "$want" ] && [ "$want" = "$(sha256sum "$tmp/$asset" | cut -d' ' -f1)" ] || { log "yt-dlp: Prüfsumme von $asset stimmt nicht - abgebrochen (alte Version bleibt)"; exit 1; }
			if [ "$asset" = yt-dlp ]; then
				# Python-Variante: braucht Python >= 3.10
				py=$(find_python) || { apt_need python3 >/dev/null 2>&1; py=$(find_python); } || { log "yt-dlp: Python >= 3.10 nicht gefunden (vorhanden: $(python3 -V 2>&1)) - bitte python3.10 oder neuer installieren"; exit 1; }
				pyz="$HOME/.local/share/ripfsd/yt-dlp.pyz"; mkdir -p "$(dirname "$pyz")" "$(dirname "$YTDLP")"
				mv -f "$tmp/$asset" "$pyz.new" && mv -f "$pyz.new" "$pyz"
				printf '#!/bin/sh\nexec "%s" "%s" "$@"\n' "$py" "$pyz" > "$tmp/wrapper" && chmod 755 "$tmp/wrapper"
				"$tmp/wrapper" --version >/dev/null 2>&1 || { log "yt-dlp: Python-Variante startet nicht (Python: $py)"; exit 1; }
				mkdir -p "$(dirname "$YTDLP")"; mv -f "$tmp/wrapper" "$YTDLP.new" && mv -f "$YTDLP.new" "$YTDLP"; ok=1; break
			fi
			chmod 755 "$tmp/$asset"
			if [ "$("$tmp/$asset" --version 2>/dev/null | head -n1)" = "$tag" ]; then
				mkdir -p "$(dirname "$YTDLP")"; mv -f "$tmp/$asset" "$YTDLP.new" && mv -f "$YTDLP.new" "$YTDLP"; ok=1; break
			fi
			log "yt-dlp: $asset lässt sich auf diesem System nicht starten - Python-Variante wird versucht"; asset=yt-dlp
		done
		[ "$ok" = 1 ] || exit 1
		log "yt-dlp ${cur:+$cur -> }$tag von GitHub installiert ($YTDLP)"
	fi
	ensure_deno
	exit 0
)

job_yt_fetch() (      # jede Minute (7.sh)
	! import_flag && [ ! -e "$F_YT" ] || exit 0
	if [ ! -x "$YTDLP" ]; then                  # yt-dlp fehlt: von GitHub installieren, sonst nichts anfassen
		log "yt-dlp fehlt - Installation von GitHub"
		job_ytdlp 1 && [ -x "$YTDLP" ] || { log "yt-dlp nicht verfügbar - Download wird übersprungen"; exit 1; }
	fi
	YF="$MUSIC/YT-DL-RUNNING"
	mkdir -p "$MUSIC/.import"
	touch "$F_YT" "$SEARCH"
	sed -i 's/ /+/g' "$SEARCH"
	cd "$MUSIC/.import" || exit 1
	trap 'rm -f "$YF"' EXIT
	# sanfter Download (wie yt5.sh): Suche per ytsearch, Pausen zwischen Anfragen und Videos, anderer Player-Client
	hits=$(cfgv ytHits | tr -dc '0-9');             hits=$((10#${hits:-10}));  [ "$hits" -ge 1 ] || hits=10
	sreq=$(cfgv ytSleepRequests | tr -dc '0-9');    sreq=$((10#${sreq:-30}))
	smin=$(cfgv ytSleepInterval | tr -dc '0-9');    smin=$((10#${smin:-90}))
	smax=$(cfgv ytMaxSleepInterval | tr -dc '0-9'); smax=$((10#${smax:-180})); [ "$smax" -ge "$smin" ] || smax=$smin
	client=$(cfgv ytPlayerClient | tr -dc 'A-Za-z0-9_,')       # leer = Standard-Clients von yt-dlp (empfohlen)
	read -ra jsa <<< "$(ytdlp_js_args)"          # JavaScript-Laufzeit für YouTube (deno ist Standard; sonst bun/node/quickjs)
	ytcall() {   # $1 = Player-Client (leer = Standard von yt-dlp); Ausgabe zusätzlich nach $RUN/yt.cur
		local ea=(); [ -n "$1" ] && ea=(--extractor-args "youtube:player_client=$1")
		"$YTDLP" "${jsa[@]}" "ytsearch${hits}:${term}" \
			-f "bv*+ba/b" \
			--merge-output-format mp4 --recode-video mp4 --no-playlist --age-limit 0 \
			--download-archive "$MUSIC/doneFile.log" --ignore-errors \
			"${ea[@]}" \
			--max-downloads "$hits" --sleep-requests "$sreq" --sleep-interval "$smin" --max-sleep-interval "$smax" \
			--retries 5 2>&1 | tee "$RUN/yt.cur"
		return "${PIPESTATUS[0]}"
	}
	while IFS= read -r search; do
		[ -n "$search" ] || continue
		automation_on || { log "Automatik aus - YouTube-Download abgebrochen"; break; }
		term=${search//+/ }
		touch "$YF"
		ytcall "$client"; rc=$?
		# Der Player-Client android (und andere) liefert bei YouTube oft keine Formate mehr (SABR: "Only images are available",
		# "Requested format is not available"). Dann einmal mit den Standard-Clients von yt-dlp wiederholen.
		if [ -n "$client" ] && grep -qE 'Requested format is not available|Only images are available|SABR' "$RUN/yt.cur" 2>/dev/null; then
			log "yt-dlp: player_client=$client liefert keine Formate - neuer Versuch mit den Standard-Clients (ytPlayerClient leer lassen)"
			ytcall ""; rc=$?
		fi
		rm -f "$RUN/yt.cur"
		[ "$rc" -eq 0 ] || [ "$rc" -eq 101 ] || log "yt-dlp: Probleme bei '$term' (rc=$rc)"      # 101 = Höchstzahl erreicht (normal)
		find "$MUSIC/.import/" -type f -regextype posix-extended -iregex '.*\.f[0-9]+(-[A-Za-z0-9]+)?\.[A-Za-z0-9]+' -delete
		rm -f "$YF"
	done < "$SEARCH"
	rm -f "$F_SYNC"
)

job_nosync() ( mkdir -p -m 775 "$MUSIC/ipfs-urls.nosync" )

job_import_prepare() ( # jede Minute
	! import_flag && [ ! -e "$F_SYNC" ] || exit 0
	PF="$MUSIC/ipfs-urls.IMPORT-PREPAIR"
	touch "$F_SYNC" "$PF"; trap 'rm -f "$PF"' EXIT
	[ -d "$MUSIC/.import" ] && symbolizer "$MUSIC/.import/" /tmp/ rebuild
	sub=$(find "$MUSIC/.import" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | head -n1)
	target="$MUSIC/.import"; [ -n "$sub" ] && target="$MUSIC/.import/$sub"
	cd "$target" || exit 1
	find . -mindepth 2 -name ipfs-urls.txt -exec cat {} + >> ipfs-urls.txt 2>/dev/null
	touch ipfs-urls.txt
	norm_urls < ipfs-urls.txt | sort -u > .ipfs-urls.txt.tmp && mv .ipfs-urls.txt.tmp ipfs-urls.txt
	if b2i_rebuild; then flatten_into "$target" "$MUSIC/.import"; fi
	if cfg convertMp4ToMp3 1; then              # optional: aus jedem importierten mp4 zusätzlich eine mp3 erzeugen
		find "$MUSIC/.import/" -type f -iname '*.mp4' -not -iname 'show*' -print0 | while IFS= read -r -d '' f; do
			ffmpeg -nostdin -n -i "$f" -vn -ar 44100 -ac 2 -q:a 0 "$f.mp3"
		done
	fi
	touch "$MUSIC/ipfs-urls.IMPORT-GO"
)

job_trash() (         # stündlich
	mkdir -p "$MUSIC/trash"
	find "$MUSIC/trash/" -mindepth 1 -empty -delete
	find "$MUSIC/trash/" -mindepth 1 -mmin +120 -delete
)

job_logrotate() (     # stündlich: Logs begrenzen
	for f in "$LOGDIR"/*.log; do
		[ -f "$f" ] || continue
		if [ "$(stat -c %s "$f")" -gt 2097152 ]; then
			tail -c 524288 "$f" > "$f.tmp" && cat "$f.tmp" > "$f" && rm -f "$f.tmp"
		fi
	done
)

#######################################################################
# Import-Pipeline: 1.sh (Stage 1), 9.sh (A/V zusammenführen), Runner
#######################################################################
# Bildformat aus den ersten Bytes: jpg|png|gif|webp (leer = unbekannt)
img_fmt() {
	local h; h=$(head -c 12 -- "$1" 2>/dev/null | od -An -tx1 | tr -d ' \n')
	case $h in
		ffd8ff*)                  echo jpg ;;
		89504e470d0a1a0a*)        echo png ;;
		47494638*)                echo gif ;;
		52494646????????57454250) echo webp ;;
	esac
}

job_import_stage1() (  # 1.sh
	[ -e "$MUSIC/ipfs-urls.IMPORT-go" ] || exit 0
	rm -f "$MUSIC/ipfs-urls.IMPORT-go"
	PRE="$MUSIC/ipfs-urls.IMPORT-pre"
	touch "$PRE"; trap 'rm -f "$PRE"' EXIT
	dir=$(find "$MUSIC/import/" -mindepth 1 -maxdepth 1 -type d -mmin +2 -printf '%f\n' | head -n1)
	[ -n "$dir" ] || exit 0
	printf '%s\n' "$dir" | sed 's/ /+/g' > "$SEARCH"
	mkdir -p "$MUSIC/.import"
	mv -n -- "$MUSIC/import/$dir" "$MUSIC/.import/" || exit 1
	t="$MUSIC/.import/$dir"
	mapfile -d '' -t imgs < <(find "$t" -type f \( -iname '*.jpg' -o -iname '*.png' -o -iname '*.jpeg' \) \
		-not -name ipfs-urls-pic.png -not -name '*-r.jpg' -print0)
	for f in "${imgs[@]}"; do
		# Format anhand der ersten Bytes festlegen, nicht anhand der Endung (z. B. eine .jpg-Datei mit PNG-Inhalt);
		# erzwungenes Format = kein Format-Sniffing bei Fremddateien
		pfx=$(img_fmt "$f")
		[ -n "$pfx" ] || { log "Bild übersprungen (unbekanntes Format): $f"; continue; }
		src="$pfx:$f"; case $pfx in gif|webp) src="$pfx:$f[0]" ;; esac                  # nur das erste Bild
		timeout 120 convert -limit memory 1GiB -limit map 2GiB -limit disk 4GiB "$src" -auto-orient \
			-gravity center -resize 1280x720 -background black -extent 1280x720 "$f-r.jpg" && rm -f -- "$f"
	done
	mapfile -d '' -t rs < <(find "$t" -type f -iname '*-r.jpg' -print0 | sort -z)
	if [ "${#rs[@]}" -gt 0 ]; then
		printf '%s\0' "${rs[@]}" | xargs -0 cat -- \
		| ffmpeg -probesize 100M -y -f image2pipe -framerate 1/10 -i - -map 0 -r 30 -c:v libx264 -pix_fmt yuv420p -brand mp42 \
			"$t/show-$(date +%s%N).mp4"
	fi
	rm -f "$F_SYNC"
)

combine_av() (        # 9.sh
	dir=$(find "$MUSIC/.import/" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | head -n1)
	[ -n "$dir" ] || exit 0
	cd "$MUSIC/.import/$dir/" || exit 1
	[ -n "$(find . -maxdepth 1 -iname '*.mp3' -not -name output-show.mp4.mp3 -print -quit)" ] || exit 0
	[ -n "$(find . -maxdepth 1 -iname 'show-*.mp4' -print -quit)" ] || exit 0
	q() { printf "file '%s'\n" "${1//\'/\'\\\'\'}"; }
	: > .video.txt; : > .audio.txt
	for f in show-*.mp4; do q "$PWD/$f" >> .video.txt; done
	for f in *.mp3; do [ "$f" = output-show.mp4.mp3 ] || q "$PWD/$f" >> .audio.txt; done
	ffmpeg -nostdin -y -f concat -safe 0 -i .video.txt -c copy .video_all.mp4 \
	&& ffmpeg -nostdin -y -f concat -safe 0 -i .audio.txt -c copy .audio_all.mp3 \
	&& { rm -f output-show.mp4 output-show.mp4.mp3
	     ffmpeg -nostdin -y -i .video_all.mp4 -i .audio_all.mp3 -c:v copy -c:a aac -map 0:v:0 -map 1:a:0 output-show.mp4; }
	rm -f .video_all.mp4 .audio_all.mp3 .video.txt .audio.txt
)

# Fehlgeschlagenen Import aufheben: import-failed/<id>/ (Daten) + <id>.meta (Wiederholungen, Suchliste)
park_failed() {        # $1 = Quelle (.import), $2 = bisherige Wiederholungsversuche
	local id; id=$(date +%s%N)
	mkdir -p "$MUSIC/import-failed"
	mv -- "$1" "$MUSIC/import-failed/$id" || return 1
	printf '%s\n%s\n' "${2:-0}" "$(head -n1 "$SEARCH" 2>/dev/null)" > "$MUSIC/import-failed/$id.meta"
}

# Fehlgeschlagene Importe erneut versuchen (importRetries Versuche, importRetryMinutes Pause)
job_retry_failed() (   # */15
	max=$(cfgv importRetries | tr -dc '0-9'); max=$((10#${max:-3}))
	wait=$(cfgv importRetryMinutes | tr -dc '0-9'); wait=$((10#${wait:-60}))
	[ "$max" -gt 0 ] || exit 0
	F="$MUSIC/import-failed"; [ -d "$F" ] || exit 0
	automation_on || exit 0
	# Pipeline muss frei sein (wie beim normalen Start eines Imports)
	import_flag && exit 0
	[ ! -e "$MUSIC/.import" ] && [ ! -e "$SEARCH" ] || exit 0
	find "$F" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | grep -E '^[0-9]+$' | sort -n | while IFS= read -r id; do
		d="$F/$id"; meta="$F/$id.meta"; tries=0; sl=""; gaveup=0
		if [ -f "$meta" ]; then
			tries=$(sed -n 1p "$meta" | tr -dc '0-9'); tries=${tries:-0}; sl=$(sed -n 2p "$meta")
			[ "$(sed -n 3p "$meta")" = gaveup ] && gaveup=1
		else   # alter Eintrag ohne .meta: Suchliste = Name des einzigen Unterordners
			[ "$(find "$d" -mindepth 1 -maxdepth 1 -type d | wc -l)" -eq 1 ] \
				&& sl=$(find "$d" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sed 's/ /+/g')
		fi
		[ "$gaveup" -eq 0 ] || continue
		if [ "$tries" -ge "$max" ] || [ -z "$sl" ]; then
			if [ -z "$sl" ]; then log "import-failed/$id: Suchliste unbekannt - bitte von Hand nach import/ verschieben"
			else log "import-failed/$id: nach $tries Wiederholungen aufgegeben - bleibt liegen"; fi
			printf '%s\n%s\ngaveup\n' "$tries" "$sl" > "$meta"
			continue
		fi
		ref=$(stat -c %Y "$meta" 2>/dev/null || stat -c %Z "$d")
		[ $(( $(date +%s) - ref )) -ge $((wait * 60)) ] || continue
		mv -- "$d" "$MUSIC/.import" || continue
		printf '%s\n' "$sl" > "$SEARCH"
		printf '%s\n' "$((tries + 1))" > "$MUSIC/.import.retry"
		rm -f "$meta"
		touch "$MUSIC/ipfs-urls.IMPORT-GO"
		log "import-failed/$id wird erneut importiert (Versuch $((tries + 1)) von $max)"
		break
	done
)

import_run() (          # Runner: GO -> kombinieren -> b2i_move
	GO="$MUSIC/ipfs-urls.IMPORT-GO"; RF="$MUSIC/ipfs-urls.IMPORT-RUNNING"
	touch "$RF"; trap 'rm -f "$RF"' EXIT
	rm -f "$GO"
	cd "$MUSIC" || exit 1
	find "$MUSIC/.import" -name '*.part' -delete 2>/dev/null
	cfg makeOutputShow 1 && combine_av          # optional: Bilder-Slideshow + mp3 -> output-show.mp4
	if b2i_move; then
		rm -rf "$MUSIC/.import"
		rm -f "$MUSIC/.import.retry"
	else
		# bei Fehlschlag NICHT löschen, sondern aufheben; job_retry_failed versucht es später erneut
		tries=$(head -n1 "$MUSIC/.import.retry" 2>/dev/null | tr -dc '0-9')
		park_failed "$MUSIC/.import" "${tries:-0}"
		rm -f "$MUSIC/.import.retry"
		log "move fehlgeschlagen - übrige Daten in import-failed/ (bisherige Wiederholungen: ${tries:-0})"
	fi
	rm -f "$MUSIC/ipfs-urls-pic.png" "$MUSIC/ipfs-urls.txt" "$SEARCH"
)

#######################################################################
# Dauerläufer (früher @reboot while [ 1 ] ...) - alle mit sleep
#######################################################################
# Pfad von ipfs neu bestimmen (das Programm kann nach dem Start installiert worden sein); Rückgabe 0 = ausführbar
ipfs_resolve() { [ -x "$IPFS" ] || IPFS=$(command -v ipfs || echo "$IPFS"); [ -x "$IPFS" ]; }
# Repository anlegen und Adresse des Gateways setzen
ipfs_prepare() {
	ipfs_resolve || { warn_once ipfsbin "ipfs: Programm nicht gefunden ($IPFS)"; return 1; }
	"$IPFS" init >/dev/null 2>&1
	if cfg gatewayLAN 1; then "$IPFS" config Addresses.Gateway /ip4/0.0.0.0/tcp/8080 >/dev/null 2>&1
	else "$IPFS" config Addresses.Gateway /ip4/127.0.0.1/tcp/8080 >/dev/null 2>&1; fi
	return 0
}

loop_ipfs() {
	local tries=0 w
	while :; do
		if ! ipfs_resolve; then
			# ipfs fehlt: installieren (falls erlaubt) und mit wachsendem Abstand (1 bis 10 Minuten) erneut versuchen
			[ "$(cfgv ensureSystem)" = 0 ] || install_ipfs
			if ipfs_resolve; then log "ipfs gefunden/installiert: $IPFS"; ipfs_prepare; tries=0
			else
				tries=$((tries + 1)); w=$((tries * 60)); [ "$w" -gt 600 ] && w=600
				warn_once ipfsbin "ipfs: Programm nicht gefunden ($IPFS) und $([ "$(cfgv ensureSystem)" = 0 ] && echo "ensureSystem:0 - keine Installation" || echo "Installation nicht möglich (Log: ripfsd-boot.log)") - neuer Versuch in $((w / 60)) Min."
				sleep "$w"; continue
			fi
		fi
		if cfg ipfs_online_at_startup 1; then "$IPFS" daemon; else "$IPFS" daemon --offline; fi >> "$LOGDIR/ipfs-daemon.log" 2>&1
		sleep 10
	done
}

loop_music() {
	local l rc state="" prev out dev cmd t0 fails=0 wait wp stopped vol
	mlog() { log "$*" >> "$LOGDIR/music.log"; }
	mlog "loop_music gestartet"
	while :; do
		if ! cfg playRandomMusic 1; then state=off
		elif ! command -v mpg123 >/dev/null 2>&1; then state=noplayer
		else
			l=$(find "$MUSIC/randomPlay/" -iname audio.m3u -size +0c 2>/dev/null | shuf -n1)
			if [ -n "$l" ]; then state=play; else state=nolist; fi
		fi
		if [ "$state" != "$prev" ]; then      # Zustandswechsel loggen (kein Spam im Leerlauf)
			case $state in
				off)      mlog "Zufallsmusik aus (playRandomMusic nicht 1)" ;;
				noplayer) mlog "FEHLER: mpg123 nicht installiert" ;;
				nolist)   mlog "keine Playlist (audio.m3u fehlt oder ist leer) - warte" ;;
			esac
			prev=$state
		fi
		if [ "$state" = play ]; then
			out=$(cfgv audioOutput); dev=$(cfgv audioDevice)
			cmd=(mpg123)                                   # ohne -o: mpg123 wählt selbst (wie früher im Cron)
			[[ $out =~ ^[A-Za-z0-9_]+$ ]] && cmd+=(-o "$out")
			[[ $dev =~ ^[A-Za-z0-9_:.,=-]+$ ]] && cmd+=(-a "$dev")
			# A) digitale Lautstärke: audioVolume in Prozent -> Skalierungsfaktor (100 % = 32768); leer = unverändert
			vol=$(cfgv audioVolume | tr -dc '0-9')
			if [ -n "$vol" ]; then vol=$((10#$vol)); [ "$vol" -gt 100 ] && vol=100; cmd+=(-f $((vol * 32768 / 100))); fi
			cmd+=(--stereo --smooth)
			cfg playerSudo 1 && cmd=(sudo -n "${cmd[@]}")
			mixer_apply          # C) ALSA-Mixer setzen (nur wenn mixerControl und mixerVolume gesetzt sind)
			mlog "spiele: $l ($(wc -l < "$l") Zeilen)"
			mlog "Player: ${cmd[*]}"
			t0=$SECONDS
			# Wächter: verschwindet audio.m3u (randomPlay), wird mpg123 sofort (alle 5 s geprüft) gestoppt
			rm -f "$RUN/music.stopped"
			(
				while sleep 5; do
					if [ -z "$(find "$MUSIC/randomPlay/" -iname audio.m3u -print -quit 2>/dev/null)" ]; then
						echo "$(date '+%F %T') keine audio.m3u in randomPlay - stoppe mpg123" >> "$LOGDIR/music.log"
						touch "$RUN/music.stopped"
						if cfg playerSudo 1; then sudo -n pkill -x mpg123; else pkill -x mpg123; fi
						break
					fi
				done
			) &
			wp=$!
			"${cmd[@]}" -@ "$l" >> "$LOGDIR/music.log" 2>&1; rc=$?
			kill "$wp" 2>/dev/null; wait "$wp" 2>/dev/null
			stopped=0; [ -e "$RUN/music.stopped" ] && { stopped=1; rm -f "$RUN/music.stopped"; }     # gewollter Stopp = kein Fehlschlag
			mlog "mpg123 beendet (rc=$rc, $((SECONDS - t0)) s)"
			if [ "$stopped" -eq 0 ] && { [ "$rc" -ne 0 ] || [ $((SECONDS - t0)) -lt 3 ]; }; then
				fails=$((fails + 1))
				if tail -n 8 "$LOGDIR/music.log" | grep -qE 'cannot open device|no driver|failure loading driver'; then
					mlog "Hinweis: Audiogerät nicht nutzbar. Diagnose: ripfsd.sh audio-test  (danach audioDevice/audioOutput in ripfs.conf setzen)"
				fi
				if ! cfg playerSudo 1 && ! id -nG | tr ' ' '\n' | grep -qx audio; then
					mlog "Hinweis: Benutzer $(id -un) ist nicht in der Gruppe audio (sudo usermod -aG audio $(id -un)) oder playerSudo:1"
				fi
				wait=$((fails * 10)); [ "$wait" -gt 300 ] && wait=300     # Backoff statt Log-Flut
				mlog "Fehlschlag Nr. $fails - warte $wait s"
				sleep "$wait"
			else
				fails=0; sleep 1
			fi
			prev=""
		else
			sleep 60
		fi
	done
}

# Diagnose: welche Soundkarte/welches Gerät funktioniert? (als Benutzer des Daemons ausführen, ggf. mit sudo)
# ALSA-Mixer auf mixerVolume setzen (mixerControl, mixerVolume, optional mixerCard). Rückgabe: 0 gesetzt, 1 nicht konfiguriert
mixer_apply() {
	local ctl vol card pre=() a=()
	ctl=$(cfgv mixerControl | tr -dc 'A-Za-z0-9_.:+-'); vol=$(cfgv mixerVolume | tr -dc '0-9'); card=$(cfgv mixerCard | tr -dc '0-9')
	[ -n "$ctl" ] && [ -n "$vol" ] || return 1
	vol=$((10#$vol)); [ "$vol" -gt 100 ] && vol=100
	command -v amixer >/dev/null 2>&1 || { log "Mixer: amixer nicht installiert (Paket alsa-utils)"; return 2; }
	cfg playerSudo 1 && pre=(sudo -n)
	[ -n "$card" ] && a=(-c "$card")
	"${pre[@]}" amixer "${a[@]}" -q sset "$ctl" "${vol}%" >/dev/null 2>&1 || { log "Mixer: amixer sset $ctl ${vol}% fehlgeschlagen"; return 3; }
}

# Schlüssel in der ripfs.conf setzen (ersetzen oder anhängen)
set_conf() {   # $1 = Schlüssel, $2 = Wert
	[[ $1 =~ ^[A-Za-z0-9_]+$ ]] || return 1
	if grep -qE "^[[:space:]]*$1[[:space:]]*:" "$CONF" 2>/dev/null; then sed -i "s|^[[:space:]]*$1[[:space:]]*:.*|$1:$2|" "$CONF"
	else printf '%s:%s\n' "$1" "$2" >> "$CONF"; fi
}

# ripfsd.sh volume [N | +N | -N | show]  - Lautstärke in Prozent setzen/ändern/anzeigen.
# Mit mixerControl: ALSA-Mixer (wirkt sofort); sonst audioVolume (digital, wirkt ab dem nächsten Titel).
volume_cmd() (
	arg=${1:-show}
	[ -f "$CONF" ] || { echo "ripfs.conf fehlt: $CONF" >&2; exit 1; }
	mc=$(cfgv mixerControl | tr -dc 'A-Za-z0-9_.:+-')
	if [ -n "$mc" ]; then key=mixerVolume; what="ALSA-Mixer $mc"; when="sofort"
	else key=audioVolume; what="digital (mpg123)"; when="ab dem nächsten Titel"; fi
	cur=$(cfgv "$key" | tr -dc '0-9'); cur=$((10#${cur:-100}))
	if [ "$arg" = show ]; then echo "Lautstärke ($what): ${cur:-100} %   [$key in ripfs.conf]"; exit 0; fi
	[[ $arg =~ ^[+-]?[0-9]+$ ]] || { echo "Aufruf: ripfsd.sh volume [0-100 | +N | -N | show]" >&2; exit 1; }
	case $arg in
		+*) new=$((cur + 10#${arg#+})) ;;
		-*) new=$((cur - 10#${arg#-})) ;;
		*)  new=$((10#$arg)) ;;
	esac
	[ "$new" -lt 0 ] && new=0; [ "$new" -gt 100 ] && new=100
	set_conf "$key" "$new" || exit 1
	if [ -n "$mc" ] && ! mixer_apply; then
		echo "Lautstärke ($what) = $new % gespeichert, aber der Mixer konnte nicht gesetzt werden (siehe Log)" >&2; exit 1
	fi
	echo "Lautstärke ($what) = $new %   wirkt $when"
)

# Funktionierende Audio-Einstellungen suchen. Getestet wird mit dem echten Player-Kommando und einer
# stillen MP3-Datei (nichts zu hören). Ausgabe: "<audioOutput>|<audioDevice>"; "|" = Standard funktioniert.
# Rückgabe: 0 gefunden, 1 nichts funktioniert, 2 Test nicht möglich (mpg123/ffmpeg fehlt, Player läuft)
audio_find() {
	local pcm="${ASOUND_PCM:-/proc/asound/pcm}" tmp c d name dev pre=() hd=() sd=()
	command -v mpg123 >/dev/null 2>&1 || { echo "mpg123 fehlt" >&2; return 2; }
	command -v ffmpeg >/dev/null 2>&1 || { echo "ffmpeg fehlt (für die stille Testdatei)" >&2; return 2; }
	pgrep -x mpg123 >/dev/null && { echo "mpg123 läuft bereits - Test würde stören" >&2; return 2; }
	tmp=$(mktemp -d) || return 2
	ffmpeg -nostdin -v error -f lavfi -i anullsrc=r=44100:cl=stereo -t 1 -q:a 9 "$tmp/s.mp3" || { rm -rf "$tmp"; return 2; }
	cfg playerSudo 1 && pre=(sudo -n)
	atry() { timeout 20 "${pre[@]}" mpg123 -q "$@" "$tmp/s.mp3" >/dev/null 2>&1; }
	if atry; then rm -rf "$tmp"; echo "|"; return 0; fi                      # Standard (leere Einstellungen) geht
	# ALSA-Geräte aus /proc/asound/pcm ("CC-DD: Name : ... : playback N : ..."); HDMI/DisplayPort zuletzt
	while IFS= read -r line; do
		[[ $line =~ ^([0-9]+)-([0-9]+):[[:space:]]*(.*)$ ]] || continue
		[[ $line == *playback* ]] || continue
		c=$((10#${BASH_REMATCH[1]})); d=$((10#${BASH_REMATCH[2]})); name=${BASH_REMATCH[3]}
		if [[ ${name,,} =~ hdmi|displayport ]]; then hd+=("plughw:$c,$d"); else sd+=("plughw:$c,$d"); fi
	done < "$pcm" 2>/dev/null
	for dev in "${sd[@]}" "${hd[@]}"; do
		if atry -o alsa -a "$dev"; then rm -rf "$tmp"; echo "alsa|$dev"; return 0; fi
	done
	rm -rf "$tmp"; return 1
}

# Ergebnis von audio_find in die ripfs.conf eintragen (nur audioOutput/audioDevice)
audio_autoconf_apply() {
	local r rc out dev
	r=$(audio_find); rc=$?
	case $rc in
		0) out=${r%%|*}; dev=${r#*|}
		   if [ -z "$out" ] && [ -z "$dev" ]; then log "Audio: Standardgerät funktioniert - audioOutput/audioDevice bleiben leer"; return 0; fi
		   sed -i "s|^audioOutput:.*|audioOutput:$out|; s|^audioDevice:.*|audioDevice:$dev|" "$CONF" \
			&& log "Audio: funktionierende Einstellung gefunden und eingetragen: audioOutput:$out audioDevice:$dev" ;;
		1) log "Audio: kein funktionierendes Gerät gefunden - ripfs.conf bleibt unverändert (Diagnose: ripfsd.sh audio-test)" ;;
		*) log "Audio: Test nicht möglich - ripfs.conf bleibt unverändert" ;;
	esac
}

audio_test() {
	echo "== Benutzer: $(id -un), Gruppen: $(id -nG)"
	echo "== Soundkarten (/proc/asound/cards)"; cat /proc/asound/cards 2>&1
	echo "== aplay -l"; aplay -l 2>&1
	echo "== /dev/snd"; ls -l /dev/snd 2>&1
	echo "== belegt von"; fuser -v /dev/snd/* 2>&1 | head -n 8
	echo "== mpg123-Module"; mpg123 --list-modules 2>&1
	command -v pactl >/dev/null 2>&1 && { echo "== PulseAudio"; pactl info 2>&1 | head -n 3; }
	local wav c d dev found=0
	wav=$(find /usr/share/sounds/alsa -name 'Front_Center.wav' 2>/dev/null | head -n1)
	if [ -z "$wav" ] || ! command -v aplay >/dev/null 2>&1; then echo "== Gerätetest nicht möglich (aplay/alsa-utils bzw. Testton fehlt)"; return 1; fi
	echo "== Gerätetest (Testton \"Front Center\" je Gerät)"
	while read -r c d; do
		dev="plughw:$c,$d"
		if timeout 10 aplay -q -D "$dev" "$wav" >/dev/null 2>&1; then
			echo "OK     $dev   ->  in ripfs.conf:  audioDevice:$dev"; found=1
		else echo "FEHLER $dev"; fi
	done < <(aplay -l 2>/dev/null | sed -n 's/^card \([0-9]*\):.*device \([0-9]*\):.*/\1 \2/p')
	[ "$found" -eq 1 ] || echo "Kein Gerät funktioniert: keine Soundkarte erkannt, Treiber fehlt oder Gerät belegt (siehe oben)."
}

mp4jpg_pass() {
	local d="$TOOLS/mp4-to-jpg" file out
	if ! recent "$d" 5 && [ -n "$(find "$d" -maxdepth 1 -type f -iname '*.mp4' -print -quit 2>/dev/null)" ]; then
		find "$d" -maxdepth 1 -type f -mmin +5 -iname '*.mp4' -print0 | while IFS= read -r -d '' file; do
			out="${file%.*}"; mkdir -p "$out"          # eigener Ordner je Video, nichts wird überschrieben
			if ffmpeg -nostdin -i "$file" -vf fps=1/10 "$out/image_%05d.jpg"; then rm -f -- "$file"
			else log "mp4-to-jpg fehlgeschlagen: $file"; fi
		done
	fi
}
loop_mp4jpg() { while :; do perm_job mp4jpg mp4jpg_pass; sleep 300; done; }

loop_from_dir() {
	while :; do
		sleep 30
		if [ -e "$F_YT" ] && [ -e "$F_SYNC" ] && [ ! -e "$SEARCH" ] && ! import_flag && [ ! -e "$MUSIC/.import" ] && automation_on \
		&& [ -n "$(find "$MUSIC/import/" -mindepth 1 -type d -mmin +2 -print -quit 2>/dev/null)" ] \
		&& [ -z "$(find "$MUSIC/import/" -mindepth 1 -type d -mmin -2 -print -quit 2>/dev/null)" ]; then
			touch "$MUSIC/ipfs-urls.IMPORT-go"
		fi
	done
}

loop_stage1() { while :; do perm_job stage1 job_import_stage1 >> "$LOGDIR/import_stage1.log" 2>&1; sleep 5; done; }
loop_import_run() { while :; do [ -e "$MUSIC/ipfs-urls.IMPORT-GO" ] && perm_job import_run import_run >> "$LOGDIR/import_run.log" 2>&1; sleep 5; done; }

boot_pin_js() {       # wartet, bis der Daemon bereit ist
	local js; js=$(js_cid) || return 0
	for _ in $(seq 1 60); do
		timeout 600 "$IPFS" pin add "$js" >/dev/null 2>&1 && return 0
		sleep 30
	done
}

#######################################################################
# Start / Scheduler
#######################################################################
boot_init() {
	local d
	ensure_conf
	printf '%s\n' "$RIPFSD_VERSION" > "$MUSIC/version.txt"          # laufende Version, nur zur Information
	# Umbenennung notes.jpg -> toolipfs.png
	[ -s "$MUSIC/notes.jpg" ] && [ ! -e "$MUSIC/toolipfs.png" ] && mv -n -- "$MUSIC/notes.jpg" "$MUSIC/toolipfs.png"
	# Umbenennung 1min-slices -> 10s-slices: vorhandenen Ordner übernehmen
	if [ -d "$MUSIC/1min-slices" ]; then
		if [ -e "$TOOLS/10s-slices" ]; then
			find "$MUSIC/1min-slices" -mindepth 1 -maxdepth 1 -exec mv -n {} "$TOOLS/10s-slices/" \; && rmdir "$MUSIC/1min-slices" 2>/dev/null
		else
			mv -n "$MUSIC/1min-slices" "$TOOLS/10s-slices"
		fi
	fi
	# Umbenennung mp3-unerkannt -> mp3-unknown: vorhandenen Ordner übernehmen
	if [ -d "$MUSIC/mp3-unerkannt" ]; then
		if [ -e "$MUSIC/mp3-unknown" ]; then
			find "$MUSIC/mp3-unerkannt" -mindepth 1 -maxdepth 1 -exec mv -n {} "$MUSIC/mp3-unknown/" \; && rmdir "$MUSIC/mp3-unerkannt" 2>/dev/null
		else
			mv -n "$MUSIC/mp3-unerkannt" "$MUSIC/mp3-unknown"
		fi
	fi
	# Umzug in den Ordner friends/: friends.txt, friends-archive -> friends/archive, global-archive -> friends/global
	mkdir -p "$FR"
	if [ -e "$MUSIC/friends.txt" ]; then
		if [ -e "$FR_LIST" ]; then cat "$MUSIC/friends.txt" >> "$FR_LIST" && rm -f "$MUSIC/friends.txt"
		else mv -n -- "$MUSIC/friends.txt" "$FR_LIST"; fi
	fi
	for pair in "friends-archive:$FR_ARCH" "global-archive:$FR_GLOBAL"; do
		old="$MUSIC/${pair%%:*}"; new=${pair#*:}
		[ -d "$old" ] || continue
		if [ -e "$new" ]; then find "$old" -mindepth 1 -maxdepth 1 -exec mv -n {} "$new/" \; && rmdir "$old" 2>/dev/null
		else mv -n -- "$old" "$new"; fi
	done
	migrate_layout
	for d in tools/mp4-to-monochrome tools/mp4-to-jpg data2web tools/concat-mp4 tools/convert-2-mp3 tools/convert-2-mp4 tools/convert-2-3d tools/convert-2-x265 \
	         data data/live data/online data/offline friends friends/archive friends/global CAM optical/CDs optical/DVDs mp3-in mp3-out mp3-unknown import export/input export/output \
	         snapshot snapshot-import randomPlay delete-from-ipfs tools/10s-slices clean-filenames tools/files2dir import-failed data-backups trash logs \
	         ipfs-urls.nosync; do
		mkdir -p "$MUSIC/$d"
	done
	touch "$FR_LIST" "$MUSIC/my.txt"
	if [ "${RIPFSD_RESTART:-0}" != 1 ]; then      # nur beim echten Boot, nicht beim Update-Neustart
	rm -rf "$FR_ARCH"; mkdir -p "$FR_ARCH"
	if [ -n "$(find "$MUSIC/.import" -mindepth 1 -print -quit 2>/dev/null)" ]; then
		park_failed "$MUSIC/.import" 0 && log "unvollständiger Import von vor dem Neustart nach import-failed/ gesichert"
	else
		rm -rf "$MUSIC/.import"
	fi
	rm -rf "$OPT/.DVDs"; rm -f "$MUSIC/.import.retry"
	# übrig gebliebene Arbeitsordner der Spiegelung (.mirror.XXXXXX) löschen; die Datei .mirror.cid bleibt
	find "$MUSIC" -maxdepth 1 -type d -name '.mirror.*' -exec rm -rf {} + 2>/dev/null
	migrate_urls
	rm -f "$MUSIC/ipfsAddress.txt" "$SEARCH" "$MUSIC/ipfs-urls.txt" "$MUSIC"/ipfs-urls.IMPORT-* "$MUSIC/ipfs-urls-pic.png" \
	      "$MUSIC/ipfs-urls.EXPORT-RUNNING" "$MUSIC/DVD-IMPORT.RUNNING" "$MUSIC/CD-IMPORT.RUNNING" "$MUSIC/YT-DL-RUNNING" \
	      "$MUSIC/MP3-CONVERTER-RUNNING" "$MUSIC/snapshot.RUNNING" "$MUSIC/snapshotImport.RUNNING"
	touch "$F_SNAP"
	find "$D_LIVE/" -type f -iname '*.mp[34]' -delete 2>/dev/null
	find "$MUSIC" -maxdepth 1 -type f -iname '*.mp[34]' -delete
	prune_empty
	find "$D_LIVE/" -mmin +15 -empty -delete 2>/dev/null
	fix_perms "$MUSIC"
	touch "$LIST"; sort -u "$LIST" > "$RUN/list.tmp" && cat "$RUN/list.tmp" > "$LIST"
	archive_key >/dev/null 2>&1                   # group gesetzt -> key sofort in die ripfs.conf eintragen
	fi
	ensure_system bg                              # Programme installieren, tor/samba laufen lassen, Freigabe ToolIPFS einrichten
	                                              # (auch nach einem Update-Neustart: ist nichts zu tun, geht es schnell)
	ipfs_prepare
	[ "${RIPFSD_RESTART:-0}" = 1 ] && return 0
	cfg cam_on_at_startup 1 && sudo -n motion
	if cfg start_rips_at_startup 1; then rm -f "$F_START"; else rm -f "$F_STOP"; fi
}

# Job im Hintergrund starten; flock verhindert Überlappung, fd 200 (Daemon-Lock) wird nicht vererbt
run() {
	local n=$1; shift
	( ( flock -n 9 || exit 0; perm_job "$n" "$@" ) 9>"$RUN/lock.$n" 200>&- >> "$LOGDIR/$n.log" 2>&1 & )
}

tick() {
	local m h
	ensure_conf
	ipfs_resolve                                  # Pfad von ipfs aktuell halten (die Jobs erben ihn)
	mkdir -p "$LOGDIR"
	m=$(date +%-M); h=$(date +%-H)

	# --- jede Minute ---
	run chmod job_chmod;           run monochrome job_monochrome;   run fill_random job_fill_random
	run kill_player job_kill_player
	run motion_start job_motion_start; run motion_stop job_motion_stop; run motion_init job_motion_init
	run smb job_smb;               run cam_import job_cam_import;   run slices job_slices
	run friends_reset job_friends_reset; run create_all job_create_all
	run convert_3d job_convert_3d; run convert_x265 job_convert_x265
	run convert_mp3 job_convert_mp3; run convert_mp4 job_convert_mp4
	run snapshot job_snapshot;     run dvd job_dvd;  run dvd_move job_dvd_move
	run cd job_cd;                 run cd_move job_cd_move
	run stop_button job_stop_button
	run list_build job_list_build; run list_rotate job_list_rotate
	run from_yt job_from_yt;       run yt_fetch job_yt_fetch
	run nosync job_nosync;         run import_prepare job_import_prepare

	# --- alle 5 Minuten ---
	if [ $((m % 5)) -eq 0 ]; then
		run services job_services; run space job_space;       run autofriends job_autofriends; run files2dir job_files2dir
		run delete_ipfs job_delete_ipfs; run concat_mp4 job_concat_mp4
		run snapshot_import job_snapshot_import; run export job_export; run mirror job_mirror
	fi
	# --- alle 15 Minuten ---
	if [ $((m % 15)) -eq 0 ]; then
		run retry_failed job_retry_failed
		run duckdns job_duckdns;   run recognize job_recognize;     run mark_import job_mark_import
		run clean_filenames job_clean_filenames; run friends job_friends
		run move_exported job_move_exported; run import_shazam job_import_shazam
		run links_data job_links_data
	fi
	# --- stündlich ---
	if [ "$m" -eq 0 ]; then
		run archive job_archive;   run push_list job_push_list;     run publish_id job_publish_id
		run auto_snapshot job_auto_snapshot; run backup job_backup; run backup_prune job_backup_prune
		run random_friends job_random_friends; run data2web job_data2web
		run links_archive job_links_archive
		run trash job_trash;       run logrotate job_logrotate; run unknown_cleanup job_unknown_cleanup
		run update job_update;     run fetch_notes job_fetch_notes; run fetch_js job_fetch_js; run fetch_icon job_fetch_icon; run ytdlp job_ytdlp; run samba_setup job_samba_setup
	fi
	# --- täglich 00:00 ---
	if [ "$m" -eq 0 ] && [ "$h" -eq 0 ]; then
		run apt job_apt;           run daily_sync job_daily_sync
	fi
}

PIDS=()
stop() {
	log "ripfsd: beende ..."
	local p
	for p in "${PIDS[@]}"; do kill -- "-$p" 2>/dev/null || kill "$p" 2>/dev/null; done
	exit 0
}

main() {
	mkdir -p "$RUN" && chmod 700 "$RUN"
	mkdir -p "$LOGDIR"
	exec 200>"$RUN/ripfsd.lock"
	flock -n 200 || { echo "ripfsd läuft bereits" >&2; exit 1; }
	set -m
	trap stop TERM INT HUP
	log "ripfsd $RIPFSD_VERSION startet (pid $$)"
	boot_init

	local f
	for f in loop_ipfs loop_music loop_mp4jpg loop_from_dir loop_stage1 loop_import_run boot_pin_js; do
		"$f" 200>&- &
		PIDS+=($!)
	done

	( sleep 90; run update job_update; run ytdlp job_ytdlp; sleep 30; run fetch_notes job_fetch_notes; run fetch_js job_fetch_js; run fetch_icon job_fetch_icon ) 200>&- &       # erste Prüfungen kurz nach dem Start
	local last=""
	while :; do
		if [ -e "$RUN/restart.pending" ] && restart_idle; then restart_self; fi
		now=$(( $(date +%s) / 60 ))
		if [ "$now" != "$last" ]; then last=$now; tick; fi
		sleep 5
	done
}

# nur ausführen, wenn direkt gestartet (nicht beim "source")
[ "${BASH_SOURCE[0]}" = "$0" ] || return 0

mkdir -p "$RUN" 2>/dev/null && chmod 700 "$RUN" 2>/dev/null
mkdir -p "$LOGDIR" 2>/dev/null
case "${1:-daemon}" in
	daemon)                             main ;;
	symbolizer|mergemp4|web2ipfs)       cmd=$1; shift; "$cmd" "$@" ;;
	monochrome)                         makeMonochromMP4 ;;
	version)                            echo "$RIPFSD_VERSION" ;;
	migrate-urls)                       migrate_urls ;;
	cid)                                [ -f "${2:-}" ] && "$IPFS" add -Q --only-hash "$2" || { echo "Aufruf: ripfsd.sh cid <datei>" >&2; exit 1; } ;;
	rebuild)                            b2i_rebuild ;;
	move)                               b2i_move ;;
	audio-test)                         audio_test ;;
	audio-autoconf)                     audio_autoconf_apply ;;
	volume)                             shift; volume_cmd "$@" ;;
	update)                             job_update 1 ;;
	ytdlp-update)                       job_ytdlp 1 ;;
	setup)                              ensure_system ;;
	job)                                shift; "$@" ;;
	*) sed -n '2,27p' "$0"; exit 1 ;;
esac
