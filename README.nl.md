# ToolIPFS 1.12.28 — Handleiding (Nederlands)

**Project:** https://github.com/rennschnecke123/toolipfs  
**Daemon en opdrachtregelprogramma:** `ripfsd.sh`  
**Documentatieversie:** 1.12.28 — 21 december 2026

> Paden zijn relatief weergegeven vanaf `../music/`, zodat de projectmap later kan worden verplaatst. Voor cron moet een absoluut pad worden gebruikt.

## Inleiding

ToolIPFS combineert lokaal mediabeheer met IPFS. Afhankelijk van de configuratie kan het muziek en video importeren, bestanden converteren, CID's en URL-lijsten maken, gegevens uitwisselen, websites spiegelen en archieven herstellen. De daemon kan automatisch starten en periodieke taken uitvoeren.

## 1. Overzicht en functies

ToolIPFS is een Bash-gebaseerde omgeving voor het beheren, importeren, verwerken, archiveren en uitwisselen van mediabestanden met IPFS. Het centrale programma is ripfsd.sh. Het verzorgt daemonfuncties, geplande taken, media-import, conversies, IPFS-publicatie en herstel. Niet iedere functie is standaard ingeschakeld.

## 2. Systeemvereisten

Benodigd zijn Bash, IPFS/Kubo, rsync, ffmpeg en ffprobe, ImageMagick, mpg123, yt-dlp, Deno of een ondersteunde JavaScript-runtime, wget of curl, flock, motion, songrec en alsa-utils. Sommige onderdelen zijn optioneel. Zorg voor voldoende vrije schijfruimte en maak regelmatig back-ups.

## 3. Installatie en eerste start

Plaats ripfsd.sh op de gewenste locatie en start het programma:

    chmod +x ripfsd.sh
    ./ripfsd.sh

Bij de eerste start maakt de daemon ontbrekende mappen en configuratiebestanden aan. Een bestaande configuratie blijft behouden. De versie staat in ../music/version.txt. Oudere mappenstructuren kunnen worden gemigreerd. Voor automatisch starten kan cron bijvoorbeeld @reboot /bin/ripfsd.sh gebruiken; pas het absolute pad aan. flock voorkomt dubbele daemoninstanties.

## 4. Mappenstructuur

De werkmap is ../music/ en het configuratiebestand is ../music/ripfs.conf. Belangrijke mappen: data/live/, data/online/, data/offline/, friends/, friends/archive/, friends/global/, optical/CDs/, optical/DVDs/, tools/10s-slices/, tools/concat-mp4/, tools/convert-2-mp3/, tools/convert-2-mp4/, tools/convert-2-3d/, tools/convert-2-x265/, tools/mp4-to-jpg/, tools/mp4-to-monochrome/, tools/files2dir/, export/input/, export/output/, import/, import-failed/, mp3-in/, mp3-out/, mp3-unknown/, CAM/, snapshot/, snapshot-import/, randomPlay/, data-backups/, logs/ en trash/. Bij migratie worden bestaande bestanden niet bewust overschreven.

## 5. Configuratie

Instellingen staan in ../music/ripfs.conf. Syntaxis: key:value. Commentaar begint met #. Sleutels zijn hoofdlettergevoelig. Vermijd dubbele sleutels: de daemon leest de eerste overeenkomstige regel.

Algemeen: ipfs_online_at_startup, start_rips_at_startup, restartEngine, maxSpace, gatewayLAN, worldWritable, updateInterval, updateRepo, updateBranch, updateFile.

Media: useOptical, autoimport_DVD, autoimport_CD, cam_on_at_startup, autoimport_CAM, importShazam, moveExported, createMp3Sampler, importRetries, importRetryMinutes, unknownKeepDays, convertMp4ToMp3, makeOutputShow. autoimport_CD: 0 = uit, 1 = audio-cd importeren, 2 = audio-cd herkennen en importeren.

YouTube: ytHits:10, ytSleepRequests:30, ytSleepInterval:90, ytMaxSleepInterval:180, ytPlayerClient, fetchListHiddenDirs, ytdlpUpdateHours:24, ytdlpDeno:1. yt-dlp wordt vanaf GitHub opgehaald en met SHA-256 gecontroleerd. ytdlpDeno:1 maakt gebruik van Deno mogelijk.

Vrienden: randomFriends, shareFriends, shareData, dailySyncFriends, handleFriendsData, maxFriendBytes, cleanFriendsData. handleFriendsData: 0 = niet verwerken, 1 = importeren, 2 = exporteren, 3 = koppelen aan archief.

Audio: playRandomMusic, fillRandomList, audioOutput, audioDevice, playerSudo, audioVolume, mixerControl, mixerVolume, mixerCard.

Website en DNS: showArchiveOnline, autoSnapshot, iconCid, jsCid, notesCid, mirrorURL, mirrorLevel, mirrorMaxGB, mirrorMaxHours, duckdnsToken, duckdnsDomain. Sommige README-informatie noemt mirrorIPNS, terwijl daemoncommentaren mirrorURL noemen. Controleer daarom de geïnstalleerde daemonversie.

## 6. Daemon, automatisering en planning

De daemon voert taken uit met intervallen van één minuut, vijf minuten, vijftien minuten, één uur en één dag. Het bestand ipfs-urls.delete-this-file-2-START-AUTOMATION schakelt automatisering uit zolang het bestaat. Verwijder het om automatisering te hervatten. ipfs-urls.delete-this-file-2-STOP-AUTOMATION is een extra stopmarkering.

## 7. Media-import en YouTube

Bestanden worden via importmappen of ingestelde optische media en camera's verwerkt. Mislukte imports blijven in import-failed/. YouTube-downloads gebruiken yt-dlp. Limieten en wachttijden beperken de belasting. Werk yt-dlp regelmatig bij en controleer de logbestanden wanneer downloads mislukken.

## 8. Muziek en audio

Audiofuncties gebruiken onder meer mpg123 en ALSA. ToolIPFS kan willekeurige muziek afspelen, afspeellijsten vullen en uitvoerapparaten instellen. Met volume wordt het volume bekeken of gewijzigd. Als mixerControl actief is, wordt de ALSA-mixer direct aangepast. Zonder mixerinstelling wordt het softwarevolume van mpg123 voor het volgende nummer ingesteld.

## 9. Videobewerking

Voor videobewerking worden ffmpeg en ffprobe gebruikt. tools/mp4-to-jpg/ maakt om de tien seconden JPG-afbeeldingen in een submap met de videonaam. tools/10s-slices/ splitst oudere MP4-bestanden in segmenten van tien seconden. Niet-verwerkte bestanden blijven beschikbaar voor controle. Conversiemappen ondersteunen onder meer MP3, MP4, 3D en x265.

## 10. IPFS-archief, website en herstel

IPFS-lijsten gebruiken het formaat <CID>;<Path>. move verwerkt importbestanden, voegt inhoud toe aan IPFS en genereert lijsten en websitegegevens. Bronbestanden kunnen worden verplaatst, aangepast of verwijderd: maak vooraf een back-up. rebuild haalt verwezen inhoud op en herstelt de mappenstructuur; bestaande bestanden worden niet overschreven. cid <file> berekent een CID met ipfs add --only-hash of een gelijkwaardige methode, zonder het bestand aan de lokale IPFS-opslag toe te voegen.

## 11. Vrienden en gegevensuitwisseling

De vriendeninstellingen bepalen of gegevens worden gedeeld, dagelijks gesynchroniseerd, geïmporteerd, geëxporteerd of aan een archief gekoppeld. Stel limieten voor bestandsgrootte en opschoning zorgvuldig in. Controleer welke gegevens voor anderen toegankelijk worden voordat automatisch delen wordt ingeschakeld.

## 12. Websites spiegelen en DuckDNS

web2ipfs probeert eerst HTTPS en daarna HTTP. --silent beperkt de wget-uitvoer. --mirror publiceert de gegenereerde CID onder de IPNS-naam van de node en werkt lokale statusbestanden bij. Spiegelinstellingen omvatten mirrorURL, mirrorLevel, mirrorMaxGB en mirrorMaxHours. DuckDNS gebruikt duckdnsToken en duckdnsDomain. Bescherm het token als een wachtwoord.

## 13. Opdrachten

Belangrijke opdrachten:

    ripfsd.sh move
    ripfsd.sh rebuild
    ripfsd.sh web2ipfs <domain> [--silent] [--mirror]
    ripfsd.sh symbolizer <source> <target> [mode] [timeout]
    ripfsd.sh cid <file>
    ripfsd.sh migrate-urls
    ripfsd.sh update
    ripfsd.sh ytdlp-update
    ripfsd.sh job <function>
    ripfsd.sh volume [0-100|+N|-N|show]
    ripfsd.sh audio-autoconf
    ripfsd.sh audio-test
    ripfsd.sh mergemp4 [files...]
    ripfsd.sh monochrome

mergemp4 ondersteunt --copy, --encode, --width N, --height N en --fps N. Standaarduitvoer: output.mp4. Symbolizer-modi: rsync, archive, snap, rebuild, safe, blackhole, justLink en alternate. De standaardtime-out is 3600 seconden. archive, snap en blackhole kunnen brongegevens wijzigen.

## 14. Logbestanden en diagnose

Belangrijke logs: ripfsd-boot.log, music.log, import_stage1.log, import_run.log, mirror_wget.log, audio_autoconf.log en duckdns.log. Begin bij een fout met het relevante logbestand. Controleer daarna vrije schijfruimte, rechten, netwerkverbinding, IPFS-status en afhankelijkheden.

## 15. Problemen oplossen

Geen daemonactiviteit: controleer uitvoerrechten, het absolute cronpad en eventuele stopmarkeringen. Import mislukt: controleer bronbestanden, schrijfrechten, vrije ruimte en import_stage1.log of import_run.log. YouTube-download mislukt: controleer yt-dlp, Deno, netwerk en wachttijden. Geen audio: voer audio-autoconf en audio-test uit en controleer ALSA. Spiegeling mislukt: controleer DNS, token, URL, IPFS-gateway en mirror_wget.log. Herstel overschrijft bestaande bestanden niet; onderzoek conflicten handmatig.

## 16. Beveiliging en aanbevolen werkwijzen

Bewaar configuratieback-ups en maak een back-up vóór move of een wijzigende symbolizer-modus. Beperk schrijfrechten; schakel worldWritable alleen in wanneer noodzakelijk. Deel geen DuckDNS-token of andere geheimen. Controleer welke gegevens via IPFS of vriendenfuncties worden gepubliceerd. Houd Kubo, yt-dlp en andere afhankelijkheden bijgewerkt. Test herstelprocedures periodiek en controleer logs na grote imports of updates.

## Project en updates

Broncode en updates: https://github.com/rennschnecke123/toolipfs. Controleer vóór installatie of update de inhoud en herkomst van scripts.
