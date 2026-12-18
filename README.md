# ToolIPFS – Anwenderhandbuch

**Version:** 1.12.28\
**Betriebssystem:** Linux\
**Hauptverzeichnis:** `../music/`  
**Konfigurationsdatei:** `../music/ripfs.conf`

Diese Anleitung beschreibt die Gesamtsoftware ToolIPFS, ihre Funktionen,
die Medienverwaltung, die Konfiguration und die Fehlersuche. Der
Hintergrunddienst der Software heißt `ripfsd.sh`. Die Anleitung richtet
sich an Anwender und enthält keine Code- oder Entwicklungsanalyse.

## Inhaltsverzeichnis

1.  Überblick
2.  Voraussetzungen
3.  Installation und erster Start
4.  Verzeichnisstruktur
5.  Konfiguration
6.  Automatik und Steuerung
7.  Medien importieren und verwalten
8.  Musikverwaltung und Audiowiedergabe
9.  Videoverarbeitung
10. IPFS-Archiv und Website
11. Sicherung und Wiederherstellung
12. Freunde und Datenaustausch
13. Webseiten spiegeln
14. Weitere Bedienbefehle
15. Protokolle und Statuskontrolle
16. Fehlersuche

------------------------------------------------------------------------

## 1. Überblick

ToolIPFS ist eine Linux-Software zur Verwaltung von Dateien und Medien
mit Anbindung an das dezentrale IPFS-Netzwerk. Der Hintergrunddienst
`ripfsd.sh` übernimmt dabei die laufende Verwaltung und Automatisierung.

Zu den Funktionen gehören:

-   Verwaltung und Überwachung des IPFS-Dienstes
-   Import und Archivierung von MP3- und MP4-Dateien
-   Erstellung von Musik- und Videoplaylisten
-   Zufällige Musikwiedergabe
-   Erkennung von Musiktiteln
-   Verarbeitung und Konvertierung von Videos
-   Veröffentlichung von Sammlungen als Website
-   Sicherungen und Wiederherstellung aus IPFS
-   Datenaustausch mit anderen IPFS-Nutzern
-   Spiegelung von Webseiten
-   Überwachung des verfügbaren Speicherplatzes
-   Aktualisierung des Programms

Die meisten Aufgaben laufen selbstständig im Hintergrund. Über die
Konfigurationsdatei und vorgesehene Steuerdateien lässt sich festlegen,
welche Funktionen aktiv sein sollen.

## 2. Voraussetzungen

Je nach genutzter Funktion werden verschiedene Programme benötigt.

  Programm      Verwendung
  ------------- ---------------------------------------
  IPFS          Dezentrale Speicherung und Verteilung
  Bash          Ausführung des Programms
  rsync         Dateiübertragung und Synchronisierung
  ffmpeg        Audio- und Videoverarbeitung
  ffprobe       Ermittlung von Medieninformationen
  ImageMagick   Bildverarbeitung
  mpg123        Musikwiedergabe
  yt-dlp        YouTube-Downloads
  wget          Webseiten herunterladen
  curl          Netzwerkzugriffe und Aktualisierungen
  sudo          Ausführung bestimmter Systemaufgaben
  motion        Kameraüberwachung, falls verwendet
  songrec       Musikerkennung, falls verwendet

Nicht jede Funktion benötigt sämtliche Programme. Fehlt eine benötigte
Anwendung, kann die betreffende Funktion nicht ausgeführt werden. Andere
Funktionen können davon unabhängig weiterarbeiten.

## 3. Installation und erster Start

### 3.1 Programm bereitstellen

Die Datei `ripfsd.sh` auf dem Linux-System ablegen und ausführbar
machen:

``` bash
chmod +x ripfsd.sh
```

Anschließend starten:

``` bash
./ripfsd.sh
```

Der tatsächliche Installationspfad kann abweichen.

### 3.2 Erster Start

Beim ersten Start wird das Arbeitsverzeichnis `../music/` angelegt.
Die zentrale Konfigurationsdatei lautet:

``` text
../music/ripfs.conf
```

Fehlt die Datei, wird eine Standardkonfiguration angelegt. Beim
erstmaligen Anlegen der Konfiguration wird die automatische Verarbeitung
zunächst angehalten. Die Einstellungen sollten daher vor dem regulären
Betrieb überprüft werden.

### 3.3 Automatischer Start

Ein automatischer Start kann über einen Autostart- oder Cron-Eintrag
eingerichtet werden. Beispiel:

``` bash
@reboot mkdir -p "../music/logs" && /bin/ripfsd.sh >> "../music/logs/ripfsd-boot.log" 2>&1
```

Der Programm-Pfad muss zum tatsächlichen Installationsort passen.

## 4. Verzeichnisstruktur

ToolIPFS verwendet eine überarbeitete, gegliederte Verzeichnisstruktur. Die folgenden Angaben beziehen sich auf das Arbeitsverzeichnis `../music/`.

| Verzeichnis | Funktion |
|---|---|
| `data/live/` | Aktive Datensammlungen und sichtbare Sammlungen |
| `data/online/` | Online-Archiv |
| `data/offline/` | Offline-Archiv |
| `friends/` | Freundesliste und Datenaustausch |
| `friends/archive/` | Archivdaten von Freunden |
| `friends/global/` | Zusammengeführte Freundesdaten |
| `optical/CDs/` | Audio-CD-Import |
| `optical/DVDs/` | DVD-Import |
| `tools/10s-slices/` | Aufteilung von Videos in Abschnitte |
| `tools/concat-mp4/` | Zusammenfügen von MP4-Dateien |
| `tools/convert-2-mp3/` | Audio-Konvertierung |
| `tools/convert-2-mp4/` | MP4-Konvertierung |
| `tools/convert-2-3d/` | 3D-Videokonvertierung |
| `tools/convert-2-x265/` | H.265-Konvertierung |
| `tools/mp4-to-jpg/` | Einzelbilder aus Videos |
| `tools/mp4-to-monochrome/` | Schwarzweiß-Videokonvertierung |
| `tools/files2dir/` | Dateien in Einzelordner sortieren |
| `export/input/` | Eingehende Exportdaten |
| `export/output/` | Fertig verarbeitete Exportdaten |
| `import/` | Für die Verarbeitung vorgesehene Importe |
| `import-failed/` | Fehlgeschlagene Importe und Wiederholungen |
| `mp3-in/`, `mp3-out/`, `mp3-unknown/` | Musikimport, erkannte und nicht erkannte Titel |
| `CAM/` | Kameraaufnahmen |
| `snapshot/`, `snapshot-import/` | Sicherungen und Wiederherstellung |
| `data-backups/` | Datensicherungen |
| `randomPlay/` | Zufalls-Wiedergabelisten |
| `logs/` | Protokolldateien |
| `trash/` | Zurückgestellte bzw. zu bereinigende Dateien |

Beim Start führt ToolIPFS eine Layout-Migration durch. Ältere Ordner wie `data-archive-online/`, `data-archive-offline/`, `exported/`, `CDs/` und `DVDs/` werden in die neue Struktur überführt. Bereits vorhandene Zielordner werden dabei zusammengeführt; vorhandene Dateien sollen nicht überschrieben werden.

## 5. Konfiguration

### 5.1 Konfigurationsdatei

Die zentrale Datei ist `../music/ripfs.conf`. Das Format lautet:

``` text
einstellung:wert
```

Beispiel:

``` text
playRandomMusic:1
```

Kommentare beginnen mit `#`. Vor größeren Änderungen empfiehlt sich eine
Kopie der Konfigurationsdatei. Die Schreibweise der Einstellungsnamen
muss exakt stimmen. Doppelte Einträge sollten vermieden werden;
verwendet wird der erste passende Eintrag.

### 5.2 Allgemeine Einstellungen

  -----------------------------------------------------------------------
  Einstellung                         Bedeutung
  ----------------------------------- -----------------------------------
  `ipfs_online_at_startup`            Verbindung zum globalen
                                      IPFS-Netzwerk

  `start_rips_at_startup`             Automatische Verarbeitung beim
                                      Start

  `restartEngine`                     Automatik nach ausreichendem
                                      Speicherplatz wieder starten

  `maxSpace`                          Maximale Speicherbelegung in
                                      Prozent

  `gatewayLAN`                        IPFS-Gateway nur lokal oder im LAN
                                      erreichbar

  `worldWritable`                     Berechtigungen für Dateien und
                                      Verzeichnisse
  -----------------------------------------------------------------------

Hinweise:

-   `maxSpace:95`: Bei einer Belegung über 95 Prozent greift die
    Speicherplatzverwaltung ein.
-   `maxSpace:0`: Deaktiviert die automatische Speicherbereinigung und
    stoppt die Automatik.
-   `gatewayLAN:0`: Gateway auf den lokalen Rechner beschränken.
-   `gatewayLAN:1`: Erreichbarkeit über das lokale Netzwerk erlauben.
-   `worldWritable:1`: Weitreichende Schreibrechte. Nur verwenden, wenn
    ausdrücklich benötigt.

### 5.3 Import-Einstellungen

  Einstellung            Bedeutung
  ---------------------- ------------------------------------------
  `useOptical`           CD/DVD-Laufwerk verwenden
  `autoimport_DVD`       DVDs automatisch importieren
  `autoimport_CD`        Audio-CDs importieren oder erkennen
  `cam_on_at_startup`    Kameraüberwachung starten
  `autoimport_CAM`       Kameraaufnahmen automatisch importieren
  `importShazam`         Erkannte Musik importieren
  `moveExported`         Exportierte Daten weiterverarbeiten
  `createMp3Sampler`     Zufälligen MP3-Sampler erstellen
  `importRetries`        Anzahl der Importwiederholungen
  `importRetryMinutes`   Wartezeit zwischen Wiederholungen
  `unknownKeepDays`      Aufbewahrungsdauer nicht erkannter Musik
  `convertMp4ToMp3`      MP3 aus importierten MP4-Dateien erzeugen
  `makeOutputShow`       Bilder-Show mit MP3-Ton verbinden

Für `autoimport_CD` gelten die Werte `0` (kein automatischer Import),
`1` (Audio-CD importieren) und `2` (Audio-CD erkennen und importieren).

### 5.4 YouTube-Einstellungen

  Einstellung             Bedeutung
  ----------------------- ----------------------------------------------
  `ytHits`                Maximale Treffer pro Suchbegriff
  `ytSleepRequests`       Pause zwischen Suchanfragen
  `ytSleepInterval`       Untere Grenze der Pause zwischen Videos
  `ytMaxSleepInterval`    Obere Grenze der Pause zwischen Videos
  `ytPlayerClient`        Verwendeter YouTube-Player-Client
  `fetchListHiddenDirs`   Versteckte Suchverzeichnisse berücksichtigen
  `ytdlpUpdateHours`      Prüfintervall für yt-dlp in Stunden
  `ytdlpDeno`             Deno bei fehlender JavaScript-Laufzeit installieren

Bei Downloadproblemen kann ein anderer Wert für `ytPlayerClient` ausprobiert werden. Ein leerer Wert überlässt die Auswahl der Player-Clients yt-dlp. `ytdlpUpdateHours:0` schaltet die regelmäßige Versionsprüfung aus. `ytdlpDeno:1` erlaubt die Installation von Deno, wenn keine geeignete Laufzeit vorhanden ist. yt-dlp wird von GitHub bezogen; die SHA-256-Prüfsumme wird vor der Installation geprüft. Mit `ripfsd.sh ytdlp-update` lässt sich die Aktualisierung manuell starten.

### 5.5 Freunde und Datenaustausch

  -----------------------------------------------------------------------
  Einstellung                         Bedeutung
  ----------------------------------- -----------------------------------
  `randomFriends`                     Zufällige Freunde suchen

  `shareFriends`                      Freundeslisten weitergeben

  `shareData`                         Archivdaten freigeben

  `dailySyncFriends`                  Tägliche Synchronisierung

  `handleFriendsData`                 Umgang mit Daten von Freunden

  `maxFriendBytes`                    Maximale Datenmenge pro Freund

  `cleanFriendsData`                  Freundesdaten bei Speicherknappheit
                                      zur Bereinigung vormerken
  -----------------------------------------------------------------------

`handleFriendsData`: `0` = keine Verarbeitung, `1` = importieren, `2` =
exportieren, `3` = mit dem Archiv verknüpfen.

### 5.6 Musik- und Audioeinstellungen

  Einstellung         Bedeutung
  ------------------- -------------------------------
  `playRandomMusic`   Zufallswiedergabe einschalten
  `fillRandomList`    Playlist automatisch füllen
  `audioOutput`       Audio-Ausgabemodul
  `audioDevice`       Konkretes Audiogerät
  `playerSudo`        Player mit sudo starten
  `audioVolume`       Digitale Lautstärke
  `audioRemote`       Live-Lautstärkeregelung
  `mixerControl`      Name des ALSA-Mixer-Reglers
  `mixerVolume`       Lautstärke des Mixer-Reglers
  `mixerCard`         Nummer der Soundkarte

Leere Werte bei `audioOutput` und `audioDevice` bedeuten, dass die
automatische Geräteauswahl verwendet wird.

### 5.7 Website und Sicherungen

  Einstellung           Bedeutung
  --------------------- -------------------------------------------------------
  `showArchiveOnline`   Archiv auf der Website anzeigen
  `autoSnapshot`        Automatische Sicherungen
  `iconCid`             IPFS-Adresse des Website-Symbols
  `jsCid`               IPFS-Adresse der JavaScript-Dateien
  `notesCid`            IPFS-Adresse der Grafikdatei
  `mirrorURL`           Adresse einer zu spiegelnden Website
  `mirrorIPNS`          IPNS-Adresse oder Domain einer zu spiegelnden Website
  `mirrorLevel`         Maximale Linktiefe
  `mirrorMaxGB`         Maximale Downloadgröße
  `mirrorMaxHours`      Maximale Spiegeldauer
  `duckdnsToken`        DuckDNS-Zugriffstoken
  `duckdnsDomain`       DuckDNS-Domain(s), ohne `.duckdns.org`

Bei den Spiegelungsgrenzen bedeutet `0`, dass keine entsprechende Grenze
gesetzt wird.

### 5.8 Aktualisierung

  Einstellung        Bedeutung
  ------------------ -----------------------------------------------
  `updateInterval`   Abstand zwischen Versionsprüfungen in Stunden
  `updateRepo`       GitHub-Repository
  `updateBranch`     GitHub-Branch
  `updateFile`       Name der Programmdatei

`updateInterval:0` deaktiviert die automatische Aktualisierung; `1` prüft stündlich, `24` täglich. Die neue Version wird vor dem Austausch auf Bash-Syntax und Versions-Selbsttest geprüft. Die bisherige Fassung wird in `script-backups/` gesichert; die letzten fünf Sicherungen bleiben erhalten.

Die laufende Versionsnummer wird in `../music/version.txt` abgelegt.

## 6. Automatik und Steuerung

Das Programm führt Aufgaben selbstständig aus. Hintergrundprozesse
prüfen regelmäßig, ob neue Dateien oder Arbeitsaufträge vorhanden sind.

### 6.1 Automatik starten und stoppen

Die Datei `ipfs-urls.delete-this-file-2-START-AUTOMATION` im
Arbeitsverzeichnis schaltet die Automatik aus, wenn sie vorhanden ist.
Wird sie entfernt, ist die Automatik grundsätzlich wieder freigegeben.

Die Datei `ipfs-urls.delete-this-file-2-STOP-AUTOMATION` wird vom
Programm zur Steuerung des Betriebszustands verwendet.

### 6.2 Regelmäßige Aufgaben

  -----------------------------------------------------------------------
  Intervall                           Beispiele
  ----------------------------------- -----------------------------------
  Jede Minute                         Wiedergabeliste, Import,
                                      Konvertierungen, Dateiverarbeitung

  Alle 5 Minuten                      Speicherverwaltung, Archivaufgaben,
                                      Videozusammenführung

  Alle 15 Minuten                     Wiederholungsimporte,
                                      Musikerkennung, Freundesabgleich

  Stündlich                           Archivierung, Veröffentlichung,
                                      Sicherungen, Aktualisierung

  Täglich um 00:00 Uhr                Systemaktualisierung und täglicher
                                      Abgleich
  -----------------------------------------------------------------------

Welche Aufgabe tatsächlich läuft, hängt von der Konfiguration und den
vorhandenen Eingabedateien ab.

## 7. Medien importieren und verwalten

### 7.1 Allgemeiner Import

Dateien werden in die vorgesehenen Importverzeichnisse gelegt.
Anschließend werden sie je nach Funktion automatisch sortiert,
verarbeitet und in IPFS abgelegt.

Der temporäre Importbereich ist `../music/.import/`.
Fehlgeschlagene oder unterbrochene Importe werden in `import-failed/`
abgelegt.

### 7.2 MP3-Dateien

-   `mp3-in/`: Eingang für Musik
-   `mp3-out/`: erkannte und sortierte Musik
-   `mp3-unknown/`: nicht erkannte Musik

Erfolgreich erkannte Titel werden nach Interpret und Titel sortiert.
Nicht erkannte Dateien bleiben zunächst erhalten.

### 7.3 YouTube-Import

Suchbegriffe werden aus den vorgesehenen Suchlisten zusammengestellt.
Die Verarbeitung erfolgt schrittweise. Trefferzahl und Wartezeiten
lassen sich über die YouTube-Einstellungen anpassen.

### 7.4 CD- und DVD-Import

Voraussetzungen sind ein vorhandenes optisches Laufwerk, ein eingelegter
Datenträger, `useOptical:1` und eine passende aktivierte Importoption.

### 7.5 Kamera-Import

Die Kameraüberwachung kann über `motion` gestartet werden. Aufnahmen
werden zunächst in `CAM/` gesammelt und bei `autoimport_CAM:1`
anschließend in das Importverzeichnis verschoben.

## 8. Musikverwaltung und Audiowiedergabe

### 8.1 Zufallswiedergabe

Die Zufallswiedergabe wird über folgende Einstellungen gesteuert:

``` text
playRandomMusic:1
fillRandomList:1
```

Die Wiedergabeliste wird aus verfügbaren Audio-Playlisten in `data/`
zusammengestellt. Die Wiedergabe erfolgt mit `mpg123`.

### 8.2 Lautstärke anzeigen

``` bash
ripfsd.sh volume
ripfsd.sh volume show
```

### 8.3 Lautstärke einstellen

``` bash
ripfsd.sh volume 60
ripfsd.sh volume +5
ripfsd.sh volume -10
```

Die Lautstärke wird auf 0 bis 100 Prozent begrenzt. Bei digitaler
Lautstärkeregelung wirkt die Änderung ab dem nächsten Titel. Bei
Verwendung eines ALSA-Mixers wirkt sie unmittelbar.

### 8.4 Audio-Geräte automatisch suchen und testen

``` bash
ripfsd.sh audio-autoconf
ripfsd.sh audio-test
```

Die Diagnose zeigt unter anderem erkannte Soundkarten, Audiogeräte,
belegte Geräte und verfügbare Player-Module.

## 9. Videoverarbeitung

### 9.1 Videos zusammenfügen

``` bash
ripfsd.sh mergemp4
ripfsd.sh mergemp4 video1.mp4 video2.mp4
ripfsd.sh mergemp4 video1.mp4 video2.mp4 ergebnis.mp4
```

Ohne Dateiangaben werden MP4-Dateien im aktuellen Verzeichnis in
natürlicher Reihenfolge verarbeitet. Die Ausgabedatei heißt
`output.mp4`.

Optionen:

-   `--copy`: möglichst ohne Neukodierung zusammenfügen
-   `--encode`: Videos vereinheitlichen und neu kodieren
-   `--width N`: Zielbreite festlegen
-   `--height N`: Zielhöhe festlegen
-   `--fps N`: Bildrate festlegen

### 9.2 Schwarzweißvideos

``` bash
ripfsd.sh monochrome
```

Die ursprüngliche Datei wird nach erfolgreicher Verarbeitung mit dem
Zusatz `-color` umbenannt. Die Schwarzweißversion erhält den Zusatz
`-monochrome`.

### 9.3 Automatische Videoverarbeitung

  Verzeichnis            Funktion
  ---------------------- --------------------------------------
  `tools/convert-2-mp3/`       Audio aus Medien konvertieren
  `tools/convert-2-mp4/`       MP4-Konvertierung
  `tools/convert-2-3d/`        3D-Videokonvertierung
  `tools/convert-2-x265/`      H.265-Konvertierung
  `tools/mp4-to-monochrome/`   Schwarzweißvideo
  `tools/mp4-to-jpg/`          Einzelbilder aus Videos
  `tools/10s-slices/`          Aufteilung in 10-Sekunden-Abschnitte

### 9.4 MP4 in JPG-Bilder umwandeln

MP4-Dateien in `tools/mp4-to-jpg/` werden in einzelne JPG-Bilder umgewandelt.
Es wird ein Bild pro zehn Sekunden erzeugt. Die Bilder werden in einem
Unterverzeichnis mit dem Namen der ursprünglichen Videodatei
gespeichert.

## 10. IPFS-Archiv und Website

### 10.1 Medien in IPFS ablegen

Das Programm überträgt vorbereitete Dateien in IPFS und erstellt eine
Liste aus CID und ursprünglichem Dateipfad. Das Format lautet:

``` text
<CID>;<Pfad>
```

### 10.2 Website erstellen

Aus den Sammlungen werden Audio- und Videoplaylisten sowie Website-Daten
erzeugt. Die Website kann Sammlungsübersichten, Audio- und
Videobereiche, Playlisten, Vorschaubilder und eine Archivübersicht
enthalten. Die Veröffentlichung erfolgt über IPFS und IPNS.

### 10.3 Website lokal aufrufen

Die lokale Weiterleitungsdatei liegt unter
`../music/ipfs-urls-local.html`. Das lokale Gateway ist
standardmäßig über Port 8080 erreichbar:

``` text
http://localhost:8080
```

Die tatsächliche Erreichbarkeit hängt von der Gateway-Konfiguration ab.

## 11. Sicherung und Wiederherstellung

### 11.1 Sicherungsübersicht

Sicherungen werden unter anderem im Verzeichnis `snapshot/` abgelegt.
`autoSnapshot` steuert automatische Sicherungen:

-   `0`: keine automatische Sicherung
-   `1`: automatische Sicherung
-   `2`: automatische Sicherung mit zusätzlicher Bereinigung

### 11.2 Wiederherstellung mit rebuild

Für eine Wiederherstellung wird eine Datei `ipfs-urls.txt` benötigt.
Jede Zeile enthält eine CID und den lokalen Pfad:

``` text
<CID>;<Pfad>
```

Im Verzeichnis der Liste ausführen:

``` bash
ripfsd.sh rebuild
```

Das Programm lädt die Inhalte aus IPFS herunter und stellt die
Verzeichnisstruktur wieder her. Bereits vorhandene Dateien werden nicht
überschrieben.

### 11.3 Dateien in IPFS ablegen und Website erstellen

``` bash
ripfsd.sh move
```

Dieser Befehl verarbeitet `.import`, legt Dateien in IPFS ab und
erstellt die zugehörigen Listen und Website-Daten. Quelldateien werden
nach erfolgreicher Übertragung entfernt. Vorher sollte geprüft werden,
ob die Eingabedaten gesichert sind.

## 12. Freunde und Datenaustausch

Die Freundesliste liegt unter `../music/friends/friends.txt`. Daten anderer Teilnehmer werden unter `../music/friends/archive/` gesammelt; zusammengeführte Daten liegen in `../music/friends/global/`.

Je nach Einstellung können Daten importiert, exportiert oder mit einem
Archiv verknüpft werden. Die maximale Datenmenge pro Freund wird über
`maxFriendBytes` begrenzt. Die tägliche Synchronisierung wird über
`dailySyncFriends` gesteuert.

## 13. Webseiten spiegeln

Eine Webseite kann heruntergeladen und anschließend in IPFS
veröffentlicht werden.

``` bash
ripfsd.sh web2ipfs beispiel.de
ripfsd.sh web2ipfs beispiel.de --silent
ripfsd.sh web2ipfs beispiel.de --mirror
```

Alternativ können `mirrorURL` oder `mirrorIPNS` in der Konfiguration
verwendet werden. Die automatische Spiegelung setzt voraus, dass die
Automatik angehalten ist und `restartEngine` auf `0` oder leer steht.

Linktiefe, Downloadgröße und Laufzeit lassen sich über die
Spiegelungseinstellungen begrenzen.

## 14. Weitere Bedienbefehle

### 14.1 Version anzeigen

``` bash
ripfsd.sh version
```

### 14.2 CID einer Datei ermitteln

``` bash
ripfsd.sh cid datei.mp4
```

Die CID wird berechnet, ohne die Datei regulär in IPFS abzulegen.

### 14.3 URL-Listen aktualisieren

``` bash
ripfsd.sh migrate-urls
```

Dieser Befehl vereinheitlicht vorhandene `ipfs-urls.txt`-Dateien.

### 14.4 Aktualisierung sofort prüfen

``` bash
ripfsd.sh update
```

Die Prüfung wird unabhängig vom eingestellten Aktualisierungsintervall
ausgeführt.

### 14.5 yt-dlp aktualisieren

```bash
ripfsd.sh ytdlp-update
```

Der Befehl installiert bzw. aktualisiert yt-dlp von GitHub. Falls keine geeignete JavaScript-Laufzeit vorhanden ist und `ytdlpDeno:1` gesetzt ist, kann zusätzlich Deno installiert werden. Die Prüfsumme des Downloads wird vor der Installation kontrolliert.

### 14.6 Symbolizer verwenden

Allgemeine Syntax:

``` bash
ripfsd.sh symbolizer <Quelle> <Ziel> [Modus] [Zeitlimit]
```

  -----------------------------------------------------------------------
  Modus                               Funktion
  ----------------------------------- -----------------------------------
  `rsync`                             Dateien vom Quell- in das
                                      Zielverzeichnis kopieren

  `archive`                           Dateien verschieben und im
                                      Quellverzeichnis verknüpfen

  `snap`                              Ziel an die Quelle angleichen

  `rebuild`                           Vorhandene symbolische
                                      Verknüpfungen wiederherstellen

  `safe`                              Automatische Auswahl des
                                      Arbeitsmodus

  `blackhole`                         Dateien verschieben und symbolische
                                      Verknüpfungen entfernen

  `justLink`                          Verknüpfungen auf vorhandene
                                      Zieldateien anlegen

  `alternate`                         Arbeitsmodus abhängig von der
                                      Speicherbelegung wählen
  -----------------------------------------------------------------------

Beispiel:

``` bash
ripfsd.sh symbolizer /quelle /ziel rsync
```

Das Standard-Zeitlimit beträgt 3600 Sekunden. Besonders `archive`,
`snap` und `blackhole` verändern Quelldaten. Vor der Verwendung Quelle
und Ziel sorgfältig prüfen.

## 15. Protokolle und Statuskontrolle

Die Protokolle befinden sich unter `../music/logs/`.

  Protokoll              Inhalt
  ---------------------- ------------------------
  `ripfsd-boot.log`      Startmeldungen
  `music.log`            Musikwiedergabe
  `import_stage1.log`    Importvorbereitung
  `import_run.log`       Importverarbeitung
  `mirror_wget.log`      Download einer Website
  `audio_autoconf.log`   Audio-Konfiguration
  `duckdns.log`          DuckDNS-Aktualisierung

Letzte Meldungen anzeigen:

``` bash
tail -n 50 ../music/logs/ripfsd-boot.log
```

Ein Protokoll fortlaufend beobachten:

``` bash
tail -f ../music/logs/music.log
```

Bei Problemen zuerst das Protokoll der betroffenen Funktion prüfen.

## 16. Fehlersuche

Dieses Kapitel beschreibt typische Probleme, mögliche Ursachen und
empfohlene Prüfschritte.

### 16.1 Programm startet nicht

**Mögliche Ursachen:** Programmdatei nicht ausführbar, falscher
Installationspfad, fehlende Berechtigungen oder eine bereits laufende
Instanz.

``` bash
chmod +x ripfsd.sh
ripfsd.sh version
pgrep -af ripfsd.sh
```

Wenn bereits eine Instanz läuft, keine zweite starten.

### 16.2 Konfigurationsdatei fehlt

**Symptom:** Einstellungen werden nicht übernommen oder das Programm
arbeitet mit Standardwerten.

``` bash
ls -l ../music/ripfs.conf
```

Fehlt die Datei, das Programm einmal starten, damit die
Standardkonfiguration angelegt werden kann. Anschließend die gewünschten
Einstellungen prüfen.

### 16.3 Falsche Konfiguration

**Symptom:** Eine Funktion läuft nicht, obwohl sie aktiviert sein
sollte.

**Mögliche Ursachen:** Schreibfehler im Einstellungsnamen, falscher
Wert, doppelter Eintrag, Leerzeichen oder Sonderzeichen im Wert oder
Änderung an der falschen Datei.

``` bash
cat ../music/ripfs.conf
```

Die Schreibweise muss exakt stimmen. Doppelte Einträge vermeiden. Bei
Zahlenwerten auf gültige Werte achten.

### 16.4 Automatik arbeitet nicht

**Symptom:** Neue Dateien werden nicht verarbeitet.

**Mögliche Ursachen:** Automatik angehalten, Importfunktion deaktiviert,
Steuerdatei vorhanden, Speicherplatzgrenze erreicht oder Eingabedateien
im falschen Verzeichnis.

``` bash
ls -la ../music/
```

Die Datei `ipfs-urls.delete-this-file-2-START-AUTOMATION` prüfen. Danach
`start_rips_at_startup`, `restartEngine` und `maxSpace` kontrollieren.
Auch die Protokolle der Importfunktion prüfen.

### 16.5 IPFS ist nicht erreichbar

**Symptom:** Dateien können nicht hinzugefügt oder heruntergeladen
werden; die Website wird nicht veröffentlicht.

**Mögliche Ursachen:** IPFS-Dienst läuft nicht, Netzwerkverbindung
fehlt, IPFS ist nicht initialisiert, Gateway falsch konfiguriert oder
ein benötigter Port ist belegt.

``` bash
ipfs id
ipfs swarm peers
ipfs config Addresses.Gateway
```

Bei fehlenden Peer-Verbindungen Netzwerk und IPFS-Verbindung prüfen. Bei
Gateway-Problemen `gatewayLAN` kontrollieren.

### 16.6 Website wird nicht angezeigt

**Mögliche Ursachen:** IPFS nicht gestartet, Gateway nicht erreichbar,
keine gültigen Sammlungen, Website noch nicht veröffentlicht oder
IPNS-Auflösung schlägt fehl.

``` bash
ipfs id
ipfs name resolve <IPNS-Adresse>
```

Anschließend `ipfs-urls-local.html` und die Protokolle kontrollieren.
Für den Zugriff aus dem LAN zusätzlich `gatewayLAN:1` und die Firewall
prüfen.

### 16.7 Import bleibt stehen

**Mögliche Ursachen:** Importliste fehlt oder ist leer, IPFS nicht
erreichbar, Datei beschädigt, zu wenig Speicherplatz, benötigtes
Programm fehlt oder Import wurde unterbrochen.

``` bash
ls -lah ../music/.import/
ls -l ../music/ipfs-urls-import-searchlist.txt
tail -n 100 ../music/logs/import_run.log
```

Fehlgeschlagene Importe befinden sich unter `import-failed/`.

### 16.8 YouTube-Download funktioniert nicht

**Mögliche Ursachen:** YouTube blockiert die verwendete Client-Kennung,
yt-dlp fehlt oder ist veraltet, Netzwerkproblem, Suchliste fehlt oder
Wartezeiten sind ungünstig eingestellt.

``` bash
yt-dlp --version
```

`ytPlayerClient`, `ytHits`, `ytSleepRequests`, `ytSleepInterval` und
`ytMaxSleepInterval` kontrollieren. Bei einer Meldung wie „not a bot"
kann ein anderer Wert für `ytPlayerClient` getestet werden.

### 16.9 Musik wird nicht abgespielt

**Mögliche Ursachen:** mpg123 fehlt, keine gültige Playlist, falsches
oder belegtes Audiogerät, Soundkarte nicht erkannt, fehlende
Audioberechtigung oder Lautstärke auf null.

``` bash
mpg123 --version
ripfsd.sh audio-test
ripfsd.sh audio-autoconf
ripfsd.sh volume show
```

Wenn ein bestimmtes Gerät funktioniert, kann es unter `audioDevice`
eingetragen werden. Bei deaktiviertem `playerSudo` muss der Benutzer
gegebenenfalls Mitglied der Gruppe `audio` sein.

### 16.10 Lautstärke lässt sich nicht ändern

**Mögliche Ursachen:** Falscher Mixer-Regler, `amixer` fehlt, falsche
Soundkartennummer oder falsche Werte für `mixerVolume` bzw.
`mixerControl`. Digitale Lautstärke kann erst beim nächsten Titel
wirken.

``` bash
ripfsd.sh volume show
```

Bei ALSA-Mixer-Verwendung `mixerControl` und `mixerVolume` prüfen. Für
die Mixer-Verwaltung wird `alsa-utils` benötigt.

### 16.11 Videoverarbeitung schlägt fehl

**Mögliche Ursachen:** ffmpeg fehlt, Datei beschädigt, Codec nicht
unterstützt, Speicherplatz knapp, Pfad falsch oder Eingabedateien haben
inkompatible Eigenschaften.

``` bash
ffmpeg -version
ffprobe -version
```

Zunächst prüfen, ob die Eingabedateien einzeln abspielbar sind. Beim
Zusammenfügen kann `--encode` verwendet werden, um eine Neukodierung zu
erzwingen.

### 16.12 Zu wenig Speicherplatz

**Mögliche Ursachen:** IPFS-Repository zu groß, zu viele temporäre
Dateien, Sicherungen belegen Speicher oder Videoverarbeitung benötigt
zusätzlichen Platz.

``` bash
df -h
du -sh ../music/
```

`maxSpace` kontrollieren. Vor manuellen Löschaktionen wichtige Daten und
Sicherungen prüfen.

### 16.13 Freundesdaten werden nicht synchronisiert

**Mögliche Ursachen:** `friends.txt` leer, IPFS-Verbindung gestört,
`dailySyncFriends` deaktiviert, `handleFriendsData` auf `0` oder
Größenbegrenzung zu niedrig.

``` bash
cat ../music/friends/friends.txt
```

`shareFriends`, `shareData`, `dailySyncFriends`, `handleFriendsData` und
`maxFriendBytes` kontrollieren.

### 16.14 Webseiten-Spiegelung funktioniert nicht

**Mögliche Ursachen:** URL falsch, Webseite nicht erreichbar, IPFS nicht
verfügbar, Downloadgrenze erreicht, Zeitlimit überschritten oder
IPNS-Auflösung fehlgeschlagen.

``` bash
tail -n 100 ../music/logs/mirror_wget.log
```

`mirrorURL`, `mirrorIPNS`, `mirrorLevel`, `mirrorMaxGB` und
`mirrorMaxHours` prüfen. Nach einem fehlgeschlagenen Versuch wartet das
Programm zunächst 60 Minuten bis zum nächsten Versuch.

### 16.15 Automatische Aktualisierung funktioniert nicht

**Mögliche Ursachen:** `updateInterval:0`, GitHub nicht erreichbar,
Repository-Name falsch, Branch oder Dateiname falsch oder fehlende
Zugriffsrechte.

``` bash
ripfsd.sh version
ripfsd.sh update
```

`updateInterval`, `updateRepo`, `updateBranch` und `updateFile`
kontrollieren.

### 16.16 Berechtigungsprobleme

**Symptom:** Dateien können nicht gelesen, verschoben oder geschrieben
werden.

**Mögliche Ursachen:** Dateien gehören einem anderen Benutzer,
Verzeichnisrechte sind zu restriktiv, Dateien wurden mit sudo angelegt
oder `worldWritable` ist unpassend eingestellt.

``` bash
ls -la ../music/
```

`worldWritable` kontrollieren. Nicht pauschal das gesamte System für
alle Benutzer schreibbar machen.

### 16.17 Allgemeine Vorgehensweise bei Fehlern

1.  Prüfen, ob das Programm läuft.
2.  Prüfen, ob die betreffende Eingabedatei vorhanden ist.
3.  Das richtige Arbeitsverzeichnis kontrollieren.
4.  Die zugehörigen Einstellungen in `ripfs.conf` prüfen.
5.  Prüfen, ob benötigte Programme installiert sind.
6.  IPFS-Verbindung und Speicherplatz kontrollieren.
7.  Das passende Protokoll öffnen.
8.  Nach der Korrektur den nächsten automatischen Durchlauf abwarten
    oder den vorgesehenen Einzelbefehl verwenden.

Nützliche Diagnosebefehle:

``` bash
ripfsd.sh version
ripfsd.sh audio-test
ripfsd.sh audio-autoconf
ripfsd.sh volume show
ipfs id
ipfs swarm peers
df -h
```

------------------------------------------------------------------------

## Abschließende Hinweise

-   Vor Änderungen an der Konfiguration eine Sicherung von `ripfs.conf`
    anlegen.
-   Vor Wiederherstellungen und größeren Dateioperationen ausreichend
    Speicherplatz bereitstellen.
-   Importdateien nicht löschen, solange ihre Verarbeitung noch läuft.
-   Bei Problemen zuerst die zugehörigen Protokolle prüfen.
-   Vor Synchronisierungs- und Archivierungsfunktionen Quelle und Ziel
    sorgfältig kontrollieren.
-   IPFS- und Gateway-Einstellungen bestimmen, ob Inhalte nur lokal oder
    auch im Netzwerk erreichbar sind.

------------------------------------------------------------------------

*ToolIPFS – Anwenderhandbuch | Hintergrunddienst: `ripfsd.sh` | Version 1.12.12*


---

**Versionsstand dieser Ausgabe:** 1.12.28 (GitHub-Hauptzweig `main`, geprüft am 18.12.2026). Grundlage sind der aktuelle Quelltext von `ripfsd.sh` und die darin enthaltenen Standardwerte und Bedienkommandos. Die Pfade in diesem Handbuch bleiben entsprechend der Vorgabe relativ als `../music/` dargestellt.
