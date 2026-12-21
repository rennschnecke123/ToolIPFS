# ToolIPFS – Anwenderhandbuch

**Version:** 1.12.28
**Stand:** 21. Dezember 2026
**Betriebssystem:** Linux  
**Arbeitsverzeichnis in dieser Dokumentation:** `../music/`  
**Konfiguration:** `../music/ripfs.conf`

ToolIPFS ist die Gesamtsoftware. `ripfsd.sh` ist der zentrale Hintergrunddienst und zugleich das Bedienprogramm für einzelne Aufgaben. Dieses Handbuch beschreibt die Bedienung anhand des aktuellen Quellstands von `ripfsd.sh` (Version 1.12.28).

> **Wichtiger Hinweis zu Pfaden:** Daten- und Projektpfade werden in diesem Handbuch relativ als `../music/...` beschrieben, damit die Dokumentation bei einer späteren Verschiebung des Projektordners verständlich bleibt. Das ist eine Dokumentationsschreibweise: Der Daemon verwendet intern `$HOME/.ipfs/music`. Für Cron-Aufrufe müssen deshalb absolute Pfade verwendet werden; Cron garantiert kein bestimmtes Arbeitsverzeichnis.

## Inhaltsverzeichnis

1. Überblick und Funktionsumfang
2. Voraussetzungen
3. Installation und erster Start
4. Verzeichnisstruktur
5. Konfiguration
6. Daemon, Automatik und Zeitsteuerung
7. Medienimport und YouTube
8. Musik und Audio
9. Videoverarbeitung
10. IPFS-Archiv, Website und Wiederherstellung
11. Freunde und Datenaustausch
12. Webseiten spiegeln und DuckDNS
13. Bedienbefehle
14. Protokolle und Diagnose
15. Fehlersuche
16. Sicherheit und bewährte Vorgehensweisen

---

## 1. Überblick und Funktionsumfang

ToolIPFS verbindet lokale Medienverwaltung mit dem dezentralen IPFS-Netzwerk. Der Daemon `ripfsd.sh` überwacht Arbeitsordner, startet zeitgesteuerte Jobs und verwaltet Import, Archivierung, Wiedergabe, Sicherungen und Veröffentlichung.

Der aktuelle Quellstand enthält unter anderem:

- IPFS-Initialisierung und Gateway-Verwaltung
- MP3- und MP4-Import sowie Medienkonvertierung
- YouTube-Suche und Download über yt-dlp
- CD-, DVD- und Kameraimport, sofern die jeweilige Hardware und Software vorhanden ist
- Zufallswiedergabe mit mpg123
- Videozusammenführung, Schwarzweiß-Konvertierung und 10-Sekunden-Slices
- Erstellung und Pflege von IPFS-Listen und Website-Daten
- Snapshots, Backups und Wiederherstellung
- Freundeslisten und Datenaustausch
- Spiegelung von Webseiten in IPFS
- DuckDNS-Aktualisierung bei eingerichteten Zugangsdaten
- Versionsprüfung und Aktualisierung des Daemons

Nicht jede Funktion ist automatisch aktiv. Viele Aufgaben benötigen passende Einstellungen in `../music/ripfs.conf` und vorhandene Eingabedateien.

## 2. Voraussetzungen

Die genaue Paketliste hängt davon ab, welche Funktionen genutzt werden.

| Programm | Verwendung |
|---|---|
| Bash | Ausführung des Daemons |
| IPFS/Kubo | Dezentrale Speicherung, Gateway und Netzwerk |
| rsync | Dateiübertragung und Synchronisierung |
| ffmpeg / ffprobe | Audio- und Videoverarbeitung |
| ImageMagick | Bildverarbeitung |
| mpg123 | Musikwiedergabe |
| yt-dlp | YouTube-Suche und Download |
| Deno oder andere unterstützte JS-Laufzeit | YouTube-Unterstützung für yt-dlp |
| wget, curl | Webabruf und Aktualisierungen |
| flock | Schutz vor mehrfach gestarteten Daemon-Instanzen |
| motion | Kameraüberwachung, falls verwendet |
| songrec | Musikerkennung, falls verwendet |
| alsa-utils | Audio-Diagnose und Mixer-Steuerung |

Fehlt ein Programm, kann die davon abhängige Funktion ausfallen, während andere Bereiche weiterarbeiten.

## 3. Installation und erster Start

### 3.1 Daemon bereitstellen

Die Datei `ripfsd.sh` muss auf dem System liegen und ausführbar sein:

```bash
chmod +x ripfsd.sh
```

Der Daemon wird ohne Unterbefehl gestartet:

```bash
./ripfsd.sh
```

Alternativ kann der installierte Befehl `ripfsd.sh` verwendet werden, sofern sein Installationsverzeichnis im `PATH` liegt.

### 3.2 Erster Start

Beim Start legt ToolIPFS benötigte Arbeitsordner an, prüft die IPFS-Umgebung und erstellt `../music/ripfs.conf`, falls diese Datei noch nicht vorhanden ist. Eine vorhandene Konfiguration wird nicht durch die Standarddatei ersetzt.

Die laufende Versionsnummer wird nach `../music/version.txt` geschrieben.

Beim Start werden ältere Verzeichnisnamen in die aktuelle Struktur überführt. Vor einem größeren Versionswechsel ist trotzdem eine Sicherung empfehlenswert.

### 3.3 Autostart

Ein systemweiter Cron-Eintrag kann den Daemon beim Systemstart ausführen:

```cron
@reboot /bin/ripfsd.sh
```

Der Pfad zur ausführbaren Daemon-Datei muss zur Installation passen. Die Protokolle werden vom Programm selbst unter `../music/logs/` geführt. Ein Cron-Eintrag sollte nicht mit einem relativen Logpfad arbeiten, da Cron kein bestimmtes Arbeitsverzeichnis garantiert.

### 3.4 Mehrfachstart verhindern

Der Daemon verwendet eine Sperrdatei mit `flock`. Läuft bereits eine Instanz, wird ein zweiter Start abgewiesen. Das schützt vor parallelen Daemon-Prozessen.

## 4. Verzeichnisstruktur

Die aktuelle Struktur gruppiert Daten nach Zweck:

| Verzeichnis | Aufgabe |
|---|---|
| `data/live/` | Aktive und sichtbare Datensammlungen |
| `data/online/` | Online-Archiv |
| `data/offline/` | Offline-Archiv |
| `friends/` | Freundesliste und Austauschdaten |
| `friends/archive/` | Daten einzelner Freunde |
| `friends/global/` | Zusammengeführte Freundesdaten |
| `optical/CDs/` | Audio-CD-Arbeitsbereich |
| `optical/DVDs/` | DVD-Arbeitsbereich |
| `tools/10s-slices/` | MP4-Aufteilung in 10-Sekunden-Segmente |
| `tools/concat-mp4/` | MP4-Dateien zusammenfügen |
| `tools/convert-2-mp3/` | Audioextraktion bzw. MP3-Konvertierung |
| `tools/convert-2-mp4/` | MP4-Konvertierung |
| `tools/convert-2-3d/` | 3D-Videokonvertierung |
| `tools/convert-2-x265/` | H.265-Konvertierung |
| `tools/mp4-to-jpg/` | Einzelbilder aus MP4 erzeugen |
| `tools/mp4-to-monochrome/` | Schwarzweiß-Videokonvertierung |
| `tools/files2dir/` | Dateien in Einzelordner sortieren |
| `export/input/` | Eingehende Exportdaten |
| `export/output/` | Verarbeitete Exportdaten |
| `import/` | Importaufträge |
| `import-failed/` | Fehlgeschlagene oder unterbrochene Importe |
| `mp3-in/` | Musik-Eingang |
| `mp3-out/` | Erkannte und sortierte Musik |
| `mp3-unknown/` | Nicht erkannte Musik |
| `CAM/` | Kameraaufnahmen |
| `snapshot/` | Sicherungen |
| `snapshot-import/` | Wiederherzustellende Sicherungen |
| `randomPlay/` | Wiedergabelisten |
| `data-backups/` | Datensicherungen |
| `logs/` | Protokolle |
| `trash/` | Zurückgestellte Dateien |

### 4.1 Automatische Migration

Beim Start übernimmt der Daemon ältere Namen und Ordner, unter anderem:

- `data/` nach `data/live/`
- `data-archive-online/` nach `data/online/`
- `data-archive-offline/` nach `data/offline/`
- `CDs/` und `DVDs/` nach `optical/`
- bisherige Video-Werkzeugordner nach `tools/`
- `exported/` nach `export/output/`
- `friends.txt`, `friends-archive/` und `global-archive/` nach `friends/`

Wenn Zielordner bereits existieren, werden Inhalte zusammengeführt. Der Umzug ist auf das Vermeiden von Überschreibungen ausgelegt. Vor einer Migration sollte dennoch ein Backup vorhanden sein.

## 5. Konfiguration

### 5.1 Aufbau

Die Datei `../music/ripfs.conf` verwendet pro Einstellung eine Zeile im Format:

```text
schluessel:wert
```

Zeilen, die mit `#` beginnen, sind Kommentare. Die Namen der Schlüssel müssen exakt stimmen. Doppelte Einträge sollten vermieden werden; der Daemon liest den ersten passenden Eintrag.

Vor Änderungen empfiehlt sich eine Kopie der Konfiguration.

### 5.2 Betrieb und Speicher

| Schlüssel | Bedeutung |
|---|---|
| `ipfs_online_at_startup` | Verbindung zum globalen IPFS-Netzwerk |
| `start_rips_at_startup` | Automatik beim Start freigeben |
| `restartEngine` | Automatik nach ausreichendem Speicherplatz wieder starten |
| `maxSpace` | Grenze der Speicherbelegung in Prozent |
| `gatewayLAN` | Gateway nur lokal oder im LAN erreichbar |
| `worldWritable` | Dateiberechtigungen; `1` verwendet weitreichende Schreibrechte |
| `updateInterval` | Prüfintervall für Daemon-Updates in Stunden |
| `updateRepo` | GitHub-Repository für Updates |
| `updateBranch` | GitHub-Branch |
| `updateFile` | Programmdatei |

Wichtige Werte:

- `maxSpace:95` setzt die Speichergrenze auf 95 Prozent.
- `maxSpace:0` oder ein leerer Wert deaktiviert die normale Speicherbereinigung und hält die Automatik an.
- `gatewayLAN:0` bindet das Gateway an localhost.
- `gatewayLAN:1` erlaubt den Zugriff aus dem lokalen Netzwerk.
- `worldWritable:1` ist eine weitreichende Rechtevergabe. Nur einsetzen, wenn dies wirklich benötigt wird.
- `updateInterval:0` deaktiviert regelmäßige Versionsprüfungen; `1` bedeutet stündlich, `24` täglich.

### 5.3 Import

| Schlüssel | Zweck |
|---|---|
| `useOptical` | Optische Laufwerke berücksichtigen |
| `autoimport_DVD` | DVD-Import |
| `autoimport_CD` | Audio-CD-Erkennung bzw. Import |
| `cam_on_at_startup` | Kameraüberwachung beim Start |
| `autoimport_CAM` | Kameraaufnahmen automatisch importieren |
| `importShazam` | erkannte Musik übernehmen |
| `moveExported` | Exportdaten weiterverarbeiten |
| `createMp3Sampler` | MP3-Sampler erstellen |
| `importRetries` | Wiederholungen fehlgeschlagener Importe |
| `importRetryMinutes` | Wartezeit zwischen Wiederholungen |
| `unknownKeepDays` | Aufbewahrungsdauer unbekannter Musik |
| `convertMp4ToMp3` | MP3 aus importierten MP4-Dateien erzeugen |
| `makeOutputShow` | Bildershow mit MP3-Ton verbinden |

Für `autoimport_CD` sind die dokumentierten Werte `0` (aus), `1` (Audio-CD importieren) und `2` (Audio-CD erkennen und importieren).

### 5.4 YouTube und yt-dlp

| Schlüssel | Zweck |
|---|---|
| `ytHits` | maximale Treffer je Suchbegriff |
| `ytSleepRequests` | Pause zwischen Suchanfragen |
| `ytSleepInterval` | untere Grenze der Pause zwischen Videos |
| `ytMaxSleepInterval` | obere Grenze der Pause zwischen Videos |
| `ytPlayerClient` | optionaler YouTube-Player-Client |
| `fetchListHiddenDirs` | versteckte Suchlisten-Verzeichnisse berücksichtigen |
| `ytdlpUpdateHours` | Prüfintervall für yt-dlp |
| `ytdlpDeno` | Deno bei fehlender geeigneter JS-Laufzeit installieren |

Die aktuelle Standardkonfiguration im Quelltext sieht unter anderem `ytHits:10`, `ytSleepRequests:30`, `ytSleepInterval:90`, `ytMaxSleepInterval:180`, `ytdlpUpdateHours:24` und `ytdlpDeno:1` vor.

Ein leerer `ytPlayerClient` überlässt die Auswahl yt-dlp. Wenn ein gesetzter Client keine Formate liefert, versucht der Daemon laut Quellkommentar einen erneuten Abruf mit Standard-Clients.

yt-dlp wird aus dem GitHub-Projekt bezogen. Die SHA-256-Prüfsumme wird vor der Installation geprüft. Eine geeignete JavaScript-Laufzeit kann erforderlich sein; Deno kann über `ytdlpDeno:1` ergänzt werden.

### 5.5 Freunde und Datenaustausch

| Schlüssel | Zweck |
|---|---|
| `randomFriends` | zufällige Freunde suchen, wenn die Liste leer ist |
| `shareFriends` | Freundeslisten austauschen |
| `shareData` | Archivdaten freigeben |
| `dailySyncFriends` | tägliche Synchronisierung |
| `handleFriendsData` | Umgang mit empfangenen Daten |
| `maxFriendBytes` | Größenlimit je Freund |
| `cleanFriendsData` | Daten bei Speicherknappheit zur Bereinigung vormerken |

`handleFriendsData` steuert die Verarbeitungsart: `0` keine Verarbeitung, `1` importieren, `2` exportieren, `3` mit dem Archiv verknüpfen.

Ein gesetztes `group` hat Vorrang vor `key`. Aus `group` wird ein MD5-basierter Schlüssel abgeleitet und als `key` in die Konfiguration geschrieben. Ein manueller Schlüssel muss dem zulässigen Zeichenformat entsprechen.

### 5.6 Audio

| Schlüssel | Zweck |
|---|---|
| `playRandomMusic` | Zufallswiedergabe aktivieren |
| `fillRandomList` | Wiedergabeliste automatisch füllen |
| `audioOutput` | mpg123-Ausgabemodul |
| `audioDevice` | konkretes Audiogerät |
| `playerSudo` | Player mit sudo starten |
| `audioVolume` | digitale Lautstärke |
| `mixerControl` | ALSA-Mixer-Regler |
| `mixerVolume` | Mixer-Lautstärke |
| `mixerCard` | Soundkartennummer |

Leere Werte bei `audioOutput` und `audioDevice` lassen die automatische Geräteauswahl zu.

### 5.7 Website, Spiegelung und DNS

| Schlüssel | Zweck |
|---|---|
| `showArchiveOnline` | Online-Archiv auf der Website anzeigen |
| `autoSnapshot` | automatische Sicherungen |
| `iconCid` | IPFS-CID des Website-Symbols |
| `jsCid` | IPFS-CID der JavaScript-Dateien |
| `notesCid` | IPFS-CID der Grafikdatei |
| `mirrorURL` | URL für eine automatische Spiegelung |
| `mirrorLevel` | maximale Linktiefe |
| `mirrorMaxGB` | maximale Downloadgröße |
| `mirrorMaxHours` | maximale Laufzeit |
| `duckdnsToken` | DuckDNS-Zugriffstoken |
| `duckdnsDomain` | Domainnamen ohne `.duckdns.org` |


## 6. Daemon, Automatik und Zeitsteuerung

### 6.1 Automatik-Schalter

Die Datei `ipfs-urls.delete-this-file-2-START-AUTOMATION` im Arbeitsverzeichnis bedeutet: Automatik AUS, solange sie existiert. Wird sie entfernt, ist die Automatik grundsätzlich wieder freigegeben.

Die Datei `ipfs-urls.delete-this-file-2-STOP-AUTOMATION` wird vom Daemon für die Betriebssteuerung verwendet. Diese Dateien sind Steuerdateien und sollten nicht versehentlich gelöscht oder umbenannt werden.

### 6.2 Zeitsteuerung

Der Daemon prüft im laufenden Betrieb regelmäßig Aufgaben. Der Quelltext ordnet Aufgaben unter anderem diesen Intervallen zu:

| Intervall | Beispiele aus dem Scheduler |
|---|---|
| Jede Minute | Importvorbereitung, Wiedergabeliste, Videojobs, Kamera- und Medienjobs |
| Alle 5 Minuten | Speicherverwaltung, Dateisortierung, MP4-Zusammenführung, Snapshot-Import, Export, Spiegelung |
| Alle 15 Minuten | Wiederholungsimporte, DuckDNS, Musikerkennung, Freundesjobs und Listenpflege |
| Stündlich | Archiv- und Backupjobs, Updateprüfung, yt-dlp, Website-Ressourcen |
| Täglich um 00:00 | Systempflege und tägliche Freundes-Synchronisierung |

Nicht jeder Job führt bei jedem Durchlauf Arbeit aus. Meist müssen passende Eingabedateien oder aktivierte Einstellungen vorhanden sein.

### 6.3 Job einzeln testen

Der Daemon bietet einen Job-Aufruf für Tests:

```bash
ripfsd.sh job <funktionsname>
```

Nur Funktionsnamen verwenden, die im aktuellen Script vorhanden sind. Dieser Aufruf ist für Diagnose und Wartung gedacht.

## 7. Medienimport und YouTube

### 7.1 Allgemeiner Import

Dateien werden in die vorgesehenen Eingangsordner gelegt. Der Daemon bereitet sie vor und startet die Verarbeitung, sofern die Automatik freigegeben ist.

Der temporäre Arbeitsbereich ist `../music/.import/`. Unterbrochene oder fehlgeschlagene Vorgänge werden in `../music/import-failed/` gesichert bzw. für Wiederholungen vorgemerkt.

### 7.2 MP3

- `mp3-in/`: Eingang
- `mp3-out/`: erkannte und sortierte Titel
- `mp3-unknown/`: nicht erkannte Titel

Nicht erkannte Dateien sollten geprüft werden, bevor sie manuell gelöscht werden.

### 7.3 YouTube

Die Suchbegriffe werden aus den vorgesehenen Suchlisten unter dem Datenbereich gebildet. Die Abrufe erfolgen schrittweise mit Wartezeiten. Die Anzahl der Treffer und die Pausen werden über die YouTube-Schlüssel in `ripfs.conf` geregelt.

Für die manuelle Aktualisierung:

```bash
ripfsd.sh ytdlp-update
```

Bei Problemen zuerst Version, JavaScript-Laufzeit, Netzwerkzugang und die yt-dlp-Protokolle prüfen. Ein anderer `ytPlayerClient` kann testweise helfen; ein leerer Wert lässt yt-dlp selbst wählen.

### 7.4 CD, DVD und Kamera

Optische Datenträger benötigen ein vorhandenes Laufwerk und aktivierte Optionen. Für die Kameraüberwachung wird `motion` benötigt. Die Kameraaufnahmen werden zunächst in `CAM/` gesammelt und können bei aktivierter Importoption weiterverarbeitet werden.

## 8. Musik und Audio

### 8.1 Zufallswiedergabe

Die Wiedergabe nutzt `mpg123`. Die wichtigsten Einstellungen sind:

```text
playRandomMusic:1
fillRandomList:1
```

Der Daemon sucht nach einer gültigen `audio.m3u`-Playlist im Bereich `randomPlay/`. Fehlt eine Playlist, wartet die Wiedergabe-Schleife und prüft später erneut.

### 8.2 Lautstärke

```bash
ripfsd.sh volume
ripfsd.sh volume show
ripfsd.sh volume 60
ripfsd.sh volume +5
ripfsd.sh volume -10
```

Der Wert wird auf 0 bis 100 Prozent begrenzt. Ist `mixerControl` gesetzt, wird der ALSA-Mixer verwendet und die Änderung wirkt unmittelbar. Ohne Mixer-Konfiguration wird `audioVolume` für mpg123 geändert; die digitale Lautstärke wirkt ab dem nächsten Titel.

### 8.3 Audiogeräte automatisch erkennen

```bash
ripfsd.sh audio-autoconf
ripfsd.sh audio-test
```

`audio-autoconf` sucht nach einer funktionierenden Kombination aus Ausgabemodul und Audiogerät und trägt gefundene Werte in `ripfs.conf` ein. `audio-test` gibt Soundkarten, Geräte, belegte Ressourcen und verfügbare Player-Module aus und testet erkannte ALSA-Geräte.

Für die Mixer-Steuerung wird `alsa-utils` benötigt. Bei fehlenden Audioberechtigungen kann die Benutzer-Gruppenzugehörigkeit relevant sein.

## 9. Videoverarbeitung

### 9.1 MP4 zusammenfügen

```bash
ripfsd.sh mergemp4
ripfsd.sh mergemp4 video1.mp4 video2.mp4
ripfsd.sh mergemp4 video1.mp4 video2.mp4 ergebnis.mp4
```

Ohne Dateiangaben werden MP4-Dateien im aktuellen Verzeichnis verarbeitet. Die Ausgabe heißt standardmäßig `output.mp4`.

Je nach Aufruf bzw. unterstützter Option kann die Verarbeitung beeinflusst werden:

- `--copy`: möglichst ohne Neukodierung zusammenfügen
- `--encode`: neu kodieren und Eigenschaften vereinheitlichen
- `--width N`: Zielbreite
- `--height N`: Zielhöhe
- `--fps N`: Bildrate

### 9.2 Schwarzweiß

```bash
ripfsd.sh monochrome
```

Die Verarbeitung betrifft MP4-Dateien im aktuellen Verzeichnis. Nach erfolgreicher Verarbeitung werden Original und Schwarzweißfassung mit den Zusätzen `-color` und `-monochrome` unterschieden.

### 9.3 Automatische Werkzeugordner

Die Werkzeugordner liegen unter `tools/`. Dazu gehören MP4-Konvertierung, 3D-Konvertierung, H.265, MP4-zu-JPG und 10-Sekunden-Slices.

Im Ordner `tools/mp4-to-jpg/` abgelegte MP4-Dateien werden in Einzelbilder umgewandelt. Der aktuelle Code erzeugt ein JPG pro zehn Sekunden und speichert die Bilder in einem Unterordner mit dem Videonamen.

Im Ordner `tools/10s-slices/` werden ältere MP4-Eingaben in 10-Sekunden-Segmente aufgeteilt. Die Verarbeitung nutzt ffmpeg. Fehlgeschlagene Eingaben bleiben erhalten.

## 10. IPFS-Archiv, Website und Wiederherstellung

### 10.1 CID-Listen

Die Listen verknüpfen eine IPFS-CID mit dem ursprünglichen lokalen Pfad. Das Format lautet:

```text
<CID>;<Pfad>
```

Eine CID identifiziert den Inhalt im IPFS-Netzwerk. Die lokale Liste hilft dabei, die ursprüngliche Verzeichnisstruktur wiederherzustellen.

### 10.2 Dateien in IPFS ablegen

```bash
ripfsd.sh move
```

Der Befehl verarbeitet den vorgesehenen `.import`-Bereich, legt Dateien in IPFS ab und erzeugt Listen bzw. Website-Daten. Da erfolgreiche Verarbeitung Quelldaten verändern oder entfernen kann, müssen Eingabedaten vorher gesichert sein.

### 10.3 Wiederherstellen

Im Verzeichnis einer passenden `ipfs-urls.txt`-Liste:

```bash
ripfsd.sh rebuild
```

Der Daemon lädt referenzierte Inhalte aus IPFS und stellt die Verzeichnisstruktur wieder her. Bereits vorhandene Dateien sollen nicht überschrieben werden.

### 10.4 Lokales Gateway

Der lokale IPFS-Gateway-Port ist im aktuellen Script auf 8080 gesetzt. Bei `gatewayLAN:0` bindet er an localhost; bei `gatewayLAN:1` an alle IPv4-Schnittstellen.

Beispiel für den lokalen Aufruf:

```text
http://localhost:8080
```

Wenn das Gateway im LAN erreichbar ist, sollte der Zugriff auf vertrauenswürdige lokale Netze begrenzt werden.

## 11. Freunde und Datenaustausch

Die Freundesliste liegt unter `../music/friends/friends.txt`. Daten einzelner Freunde werden unter `../music/friends/archive/` abgelegt; zusammengeführte Daten befinden sich unter `../music/friends/global/`.

Der Umfang des Austauschs hängt von `shareFriends`, `shareData`, `dailySyncFriends`, `handleFriendsData` und `maxFriendBytes` ab. Vor dem Freigeben persönlicher Dateien sollte geprüft werden, welche Daten tatsächlich im Archiv landen.

`group` kann verwendet werden, um ein nicht direkt sichtbares Unterverzeichnis für das verbreitete Archiv abzuleiten. Der aus `group` berechnete Schlüssel wird als `key` in der Konfiguration hinterlegt.

## 12. Webseiten spiegeln und DuckDNS

### 12.1 Webseiten spiegeln

```bash
ripfsd.sh web2ipfs beispiel.de
ripfsd.sh web2ipfs beispiel.de --silent
ripfsd.sh web2ipfs beispiel.de --mirror
```

Ohne Protokoll versucht das Programm zunächst HTTPS und danach HTTP. `--silent` reduziert die sichtbare wget-Ausgabe; Details stehen im Spiegelungsprotokoll. `--mirror` veröffentlicht die erzeugte CID unter dem IPNS-Namen dieses Knotens und aktualisiert die vorgesehenen lokalen Statusdateien.

Die Grenzen werden über `mirrorLevel`, `mirrorMaxGB` und `mirrorMaxHours` gesteuert. Laut aktuellem Quellkommentar gelten Standardgrenzen, wenn die Werte leer sind; `0` bedeutet unbegrenzt. Unbegrenzte Spiegelungen können sehr viel Speicher und Bandbreite verbrauchen.


### 12.2 DuckDNS

DuckDNS wird nur verwendet, wenn sowohl `duckdnsToken` als auch `duckdnsDomain` gesetzt sind. Die Domain wird ohne `.duckdns.org` eingetragen; mehrere Domains können laut Quellkommentar durch Kommas getrennt werden. Der Daemon plant die Aktualisierung im 15-Minuten-Rhythmus.

## 13. Bedienbefehle

| Befehl | Funktion |
|---|---|
| `ripfsd.sh` | Daemon starten |
| `ripfsd.sh version` | lokale Version anzeigen |
| `ripfsd.sh volume [0-100\|+N\|-N\|show]` | Lautstärke anzeigen/ändern |
| `ripfsd.sh audio-autoconf` | funktionierende Audioeinstellungen suchen |
| `ripfsd.sh audio-test` | Audio-Geräte diagnostizieren |
| `ripfsd.sh web2ipfs <URL\|Domain> [--silent] [--mirror]` | Website spiegeln |
| `ripfsd.sh mergemp4 [Dateien...]` | MP4-Dateien zusammenfügen |
| `ripfsd.sh monochrome` | MP4-Dateien im aktuellen Ordner monochrom verarbeiten |
| `ripfsd.sh symbolizer <Quelle> <Ziel> [Modus] [Zeitlimit]` | Dateien synchronisieren/verknüpfen |
| `ripfsd.sh cid <Datei>` | CID berechnen, ohne regulären Import |
| `ripfsd.sh migrate-urls` | vorhandene URL-Listen vereinheitlichen |
| `ripfsd.sh rebuild` | Inhalte aus CID-Liste wiederherstellen |
| `ripfsd.sh move` | Importdaten in IPFS ablegen und Website-Daten erzeugen |
| `ripfsd.sh update` | Updateprüfung sofort ausführen |
| `ripfsd.sh ytdlp-update` | yt-dlp und ggf. Deno aktualisieren |
| `ripfsd.sh job <Funktionsname>` | einzelnen Job testweise ausführen |

### 13.1 Symbolizer-Modi

Allgemeine Syntax:

```bash
ripfsd.sh symbolizer <Quelle> <Ziel> [Modus] [Zeitlimit]
```

Im Quelltext dokumentierte Modi:

| Modus | Bedeutung |
|---|---|
| `rsync` | Dateien vom Quell- zum Zielverzeichnis übertragen |
| `archive` | Dateien verschieben und Quelle verknüpfen |
| `snap` | Ziel an Quelle angleichen |
| `rebuild` | symbolische Verknüpfungen wiederherstellen |
| `safe` | Arbeitsmodus automatisch auswählen |
| `blackhole` | Dateien verschieben und Verknüpfungen entfernen |
| `justLink` | Verknüpfungen auf vorhandene Zieldateien anlegen |
| `alternate` | Modus abhängig von der Speicherbelegung wählen |

Beispiel:

```bash
ripfsd.sh symbolizer ../quelle ../ziel rsync
```

Das Standard-Zeitlimit beträgt laut README 3600 Sekunden. Modi wie `archive`, `snap` und `blackhole` können Quelldaten verändern. Quelle und Ziel sorgfältig prüfen und vorab sichern.

### 13.2 CID berechnen

```bash
ripfsd.sh cid video.mp4
```

Der Befehl verwendet `ipfs add --only-hash` bzw. die entsprechende aktuelle Aufrufvariante und legt die Datei nicht regulär in den lokalen IPFS-Store ab.

## 14. Protokolle und Diagnose

Die Protokolle befinden sich unter `../music/logs/`.

| Datei | Inhalt |
|---|---|
| `ripfsd-boot.log` | Startmeldungen |
| `music.log` | Musikwiedergabe |
| `import_stage1.log` | Importvorbereitung |
| `import_run.log` | Importverarbeitung |
| `mirror_wget.log` | Webseitenabruf |
| `audio_autoconf.log` | Audio-Autokonfiguration |
| `duckdns.log` | DuckDNS-Aktualisierung |

Letzte Meldungen anzeigen:

```bash
tail -n 50 ../music/logs/ripfsd-boot.log
```

Ein Protokoll fortlaufend beobachten:

```bash
tail -f ../music/logs/music.log
```

Für einen ersten Überblick:

```bash
ripfsd.sh version
pgrep -af ripfsd.sh
df -h
```

## 15. Fehlersuche

### 15.1 Daemon startet nicht

Mögliche Ursachen: Datei nicht ausführbar, falscher Installationspfad, fehlende Berechtigungen oder bereits laufende Instanz.

```bash
chmod +x ripfsd.sh
ripfsd.sh version
pgrep -af ripfsd.sh
```

### 15.2 Konfiguration fehlt oder greift nicht

```bash
ls -l ../music/ripfs.conf
cat ../music/ripfs.conf
```

Schlüssel exakt schreiben, doppelte Einträge vermeiden und die richtige Konfigurationsdatei bearbeiten.

### 15.3 Import bleibt stehen

```bash
ls -lah ../music/.import/
ls -l ../music/ipfs-urls-import-searchlist.txt
tail -n 100 ../music/logs/import_run.log
```

Zusätzlich `import-failed/`, IPFS-Erreichbarkeit, freien Speicher und benötigte Programme kontrollieren.

### 15.4 YouTube-Download funktioniert nicht

```bash
yt-dlp --version
ripfsd.sh ytdlp-update
```

Netzwerkzugriff, yt-dlp-Version, JavaScript-Laufzeit, Suchliste und Wartezeiten prüfen. `ytPlayerClient` testweise leeren oder einen anderen unterstützten Client versuchen.

### 15.5 Musik wird nicht abgespielt

```bash
mpg123 --version
ripfsd.sh audio-test
ripfsd.sh audio-autoconf
ripfsd.sh volume show
```

Prüfen, ob eine gültige Playlist existiert, das Audiogerät frei ist und die Benutzerrechte stimmen.

### 15.6 Videoverarbeitung schlägt fehl

```bash
ffmpeg -version
ffprobe -version
```

Eingabedatei einzeln testen, freien Speicher kontrollieren und bei inkompatiblen MP4-Eigenschaften die Neukodierung verwenden.

### 15.7 Speicherplatz knapp

```bash
df -h
du -sh ../music/
```

`maxSpace`, Backups, temporäre Dateien und IPFS-Speicherbelegung kontrollieren. Nicht unüberlegt Dateien oder IPFS-Pins löschen.

### 15.8 Freundesdaten werden nicht synchronisiert

```bash
cat ../music/friends/friends.txt
```

`shareFriends`, `shareData`, `dailySyncFriends`, `handleFriendsData` und `maxFriendBytes` kontrollieren.

### 15.9 Spiegelung funktioniert nicht

```bash
tail -n 100 ../music/logs/mirror_wget.log
```

URL, Netzwerk, IPFS, Spiegelungsgrenzen und Laufzeit prüfen. Der aktuelle Daemon-Quelltext führt `mirrorURL` als Konfigurationsschlüssel auf.

### 15.10 Update funktioniert nicht

```bash
ripfsd.sh version
ripfsd.sh update
```

`updateInterval`, `updateRepo`, `updateBranch` und `updateFile` kontrollieren. Außerdem müssen GitHub erreichbar und die Datei abrufbar sein.

## 16. Sicherheit und bewährte Vorgehensweisen

1. Vor Updates und Strukturmigrationen eine Sicherung anlegen.
2. `worldWritable:1` nur verwenden, wenn weitreichende Schreibrechte ausdrücklich benötigt werden.
3. `gatewayLAN:1` nur in vertrauenswürdigen lokalen Netzen aktivieren.
4. DuckDNS-Token und GitHub-Zugangsdaten nicht veröffentlichen. Die GitHub-Token-Datei ist laut Quellkommentar unter `../music` unabhängig von der Konfiguration im Benutzer-Konfigurationsbereich mit restriktiven Rechten abzulegen.
5. Spiegelungsgrenzen nicht ohne Grund auf unbegrenzt setzen.
6. Vor `move`, `rebuild` oder Symbolizer-Modi mit Dateiänderungen Quelle und Ziel kontrollieren.
7. Vor Freigaben über Freunde prüfen, welche Inhalte tatsächlich geteilt werden.
8. Protokolle regelmäßig kontrollieren und bei Fehlern zunächst die betroffene Funktion isoliert untersuchen.

---

## Versions- und Quellenhinweis

Diese README wurde mit dem aktuellen GitHub-Quelltext auf dem Branch `main` von `ripfsd.sh` abgeglichen. Der im Daemon deklarierte Versionswert lautet **1.12.28**. Der Daemon-Quelltext ist für unterstützte Befehle und Konfigurationsschlüssel maßgeblich.

Aktuell dokumentierte zusätzliche Funktionen und Einstellungen umfassen unter anderem:

- `ripfsd.sh ytdlp-update`: yt-dlp und bei Bedarf Deno von GitHub installieren bzw. aktualisieren.
- `ripfsd.sh audio-autoconf` und `ripfsd.sh audio-test`: Audioausgabe automatisch konfigurieren und Geräte testen.
- `ripfsd.sh volume`: Lautstärke anzeigen, setzen oder relativ verändern.
- `gatewayLAN`, `worldWritable`, `maxFriendBytes`, `mirrorURL`, `mirrorLevel`, `mirrorMaxGB`, `mirrorMaxHours`.
- `fetchListHiddenDirs`, `importRetries`, `importRetryMinutes`.
- `updateInterval`, `updateRepo`, `updateBranch`, `updateFile`.
- `duckdnsToken` und `duckdnsDomain`.

Die automatische Webseiten-Spiegelung wird über `mirrorURL` ausgelöst. Die IPNS-Adresse dieses Knotens wird dabei mit der erzeugten CID aktualisiert; `mirrorURL` wird nach erfolgreicher Spiegelung geleert.

- Projekt: https://github.com/rennschnecke123/toolipfs
- Aktueller Daemon: https://github.com/rennschnecke123/toolipfs/blob/main/ripfsd.sh
- Repository-README: https://github.com/rennschnecke123/toolipfs/blob/main/README.md

**Stand dieser Dokumentation:** 21. Dezember 2026.
