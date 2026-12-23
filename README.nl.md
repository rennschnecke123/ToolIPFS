# ToolIPFS – Handleiding en naslagwerk (Nederlands)

**Versie:** 1.12.28  
**Documentatiebasis:** 21 december 2026  
**Project:** https://github.com/rennschnecke123/toolipfs

> Deze handleiding beschrijft de functies en configuratie van ToolIPFS. De lokaal geïnstalleerde versie van `ripfsd.sh` is bij afwijkingen altijd leidend.

## Inhoud
- [1. Overzicht](#1-overzicht)
- [2. Systeemvereisten](#2-systeemvereisten)
- [3. Installatie en eerste start](#3-installatie-en-eerste-start)
- [4. Mappenstructuur](#4-mappenstructuur)
- [5. Configuratie](#5-configuratie)
- [6. Daemon, automatisering en planning](#6-daemon-automatisering-en-planning)
- [7. Media-import en YouTube](#7-media-import-en-youtube)
- [8. Muziek en audio](#8-muziek-en-audio)
- [9. Videobewerking](#9-videobewerking)
- [10. IPFS-archief, websites en herstel](#10-ipfs-archief-websites-en-herstel)
- [11. Vrienden en gegevensuitwisseling](#11-vrienden-en-gegevensuitwisseling)
- [12. Website-mirror en DuckDNS](#12-website-mirror-en-duckdns)
- [13. Commandoreferentie](#13-commandoreferentie)
- [14. Logs en diagnose](#14-logs-en-diagnose)
- [15. Probleemoplossing](#15-probleemoplossing)
- [16. Beveiliging en aanbevolen werkwijzen](#16-beveiliging-en-aanbevolen-werkwijzen)

## 1. Overzicht

### ToolIPFS in het kort

ToolIPFS is een Bash-gebaseerde omgeving voor het organiseren, verwerken, archiveren en uitwisselen van mediabestanden met behulp van IPFS/Kubo. Het centrale programma is ripfsd.sh. Het script combineert lokale bestandsverwerking met IPFS-opslag, takenplanning, audio- en videohulpmiddelen, vriendenuitwisseling en het publiceren of spiegelen van websites.

### Belangrijkste functies

De omgeving kan mediabestanden importeren en ordenen, IPFS-CID-lijsten maken, gegevens opnieuw opbouwen vanuit zulke lijsten, websitebestanden naar IPFS overbrengen, periodieke onderhoudstaken uitvoeren en audio- en videobewerkingen starten. Afhankelijk van de configuratie kunnen optische media, camera-import, Shazam-herkenning, YouTube-downloads, vriendenmappen en DuckDNS worden gebruikt.

### Werkwijze en gegevensstromen

Bestanden komen binnen via importmappen of geconfigureerde bronnen. De daemon verwerkt taken volgens de instellingen en de geplande intervallen. IPFS-identificatoren (CID's) verwijzen naar inhoud; de lokale mappenstructuur en de bijbehorende lijsten helpen die inhoud terug te vinden of te herstellen. Controleer altijd eerst welke bewerkingen bronbestanden verplaatsen of wijzigen.

## 2. Systeemvereisten

### Basisomgeving

Gebruik een Linux-systeem met Bash en voldoende vrije schijfruimte. De precieze benodigde ruimte hangt af van de mediacollectie, de IPFS-repository, tijdelijke conversiebestanden, back-ups en eventuele website-mirrors. Houd extra ruimte vrij voor grote videobestanden en herstelbewerkingen.

### Programma-afhankelijkheden

De gebruikte hulpmiddelen omvatten IPFS/Kubo, rsync, ffmpeg en ffprobe, ImageMagick, mpg123, yt-dlp, Deno of een ondersteunde JavaScript-runtime, wget of curl, flock, motion, songrec en alsa-utils. Niet elke functie gebruikt alle pakketten. Ontbrekende programma's kunnen daarom pas zichtbaar worden wanneer de bijbehorende functie wordt gestart.

### Rechten en netwerk

De gebruiker die ripfsd.sh uitvoert, moet lees- en schrijfrechten hebben op de ToolIPFS-mappen en toegang hebben tot de benodigde apparaten. Audio-, camera-, optische-media- en netwerkfuncties kunnen aanvullende groepsrechten of systeeminstellingen vereisen. IPFS-functionaliteit vereist een werkende Kubo-installatie en de juiste daemonconfiguratie.

## 3. Installatie en eerste start

### Voorbereiding

Plaats ripfsd.sh in de beoogde omgeving en controleer de herkomst van het bestand. Maak zo nodig eerst een back-up van bestaande configuratie- en gegevensmappen. Voer het script niet als root uit tenzij de eigen systeeminrichting dat uitdrukkelijk vereist.

### Uitvoerbaar maken en starten

Maak het script uitvoerbaar en start het vanuit de gekozen projectomgeving:

```bash
chmod +x ripfsd.sh
./ripfsd.sh
```

### Eerste initialisatie

Bij de eerste start maakt de daemon ontbrekende mappen en een configuratiebestand aan. Een bestaande configuratie wordt behouden; controleer de aangemaakte standaardwaarden voordat je functies inschakelt. De versie-informatie wordt opgeslagen in ../music/version.txt. Bij migraties kunnen oudere mappen naar de nieuwe structuur worden overgebracht. Controleer na afloop de logbestanden en de mapstructuur.

### Automatisch starten

Een cron-regel kan de daemon bij het opstarten starten. Gebruik hiervoor het absolute pad naar het uitvoerbare script; pas het voorbeeld aan jouw installatie aan:

```bash
@reboot /bin/ripfsd.sh
```

## 4. Mappenstructuur

### Hoofdmappen

ToolIPFS gebruikt afzonderlijke mappen voor live-, online- en offlinegegevens, vriendenuitwisseling, optische media, hulpmiddelen, import en export, audio, camera's, snapshots, back-ups, logs en tijdelijke verwijderde bestanden. De mappenstructuur maakt duidelijk welke bestanden nog moeten worden verwerkt en welke al zijn gepubliceerd of gearchiveerd.

### Overzicht

data/live/     actuele lokale gegevens
data/online/   gegevens die online beschikbaar zijn
data/offline/  offline gegevens
friends/       gegevensuitwisseling met vrienden
friends/archive/  archief van vriendenbestanden
friends/global/   gedeelde globale gegevens
optical/CDs/   audio-cd's
optical/DVDs/  dvd-bronnen
tools/10s-slices/       videosegmenten van 10 seconden
tools/concat-mp4/       samenvoegen van MP4-bestanden
tools/convert-2-mp3/    audio-extractie
 tools/convert-2-mp4/   videoconversie
tools/convert-2-3d/     3D-conversie
tools/convert-2-x265/   HEVC-conversie
tools/mp4-to-jpg/       videoframes als JPG
tools/mp4-to-monochrome/ monochrome video
 tools/files2dir/       bestanden naar mappen verdelen
export/input/    exportbron
export/output/   exportresultaat
import/          inkomende bestanden
import-failed/   mislukte imports
mp3-in/          inkomende MP3-bestanden
mp3-out/         verwerkte MP3-bestanden
mp3-unknown/     niet-herkende audio
CAM/             camerabestanden
snapshot/        snapshots
snapshot-import/ geïmporteerde snapshots
randomPlay/      willekeurige afspeellijsten
data-backups/    gegevensback-ups
logs/            logbestanden
trash/           tijdelijke prullenbak

### Veilig migreren

Bij het overzetten van oudere mappen probeert ToolIPFS bestaande gegevens te behouden. Vertrouw niet blind op een automatische migratie: vergelijk bron en doel, controleer vrije ruimte en maak vooraf een afzonderlijke back-up. Bestaande bestanden mogen niet bewust worden overschreven.

## 5. Configuratie

### Bestandsformaat

Het configuratiebestand staat standaard op ../music/ripfs.conf. Iedere instelling gebruikt het formaat sleutel:waarde. Regels die met # beginnen zijn commentaar. Sleutelnamen zijn hoofdlettergevoelig. Gebruik één definitie per sleutel: wanneer een sleutel dubbel voorkomt, kan de daemon de eerste passende regel lezen. Maak na wijzigingen een kopie van het configuratiebestand.

### Algemene instellingen

ipfs_online_at_startup — IPFS bij het starten online brengen.
start_rips_at_startup — ripfs-gerelateerde starttaken uitvoeren.
restartEngine — engine of daemon opnieuw starten volgens de instelling.
maxSpace — maximale gereserveerde of gebruikte ruimte.
gatewayLAN — LAN-gatewayinstelling.
worldWritable — brede schrijfrechten; schakel dit alleen bewust in.
updateInterval — interval voor updatecontroles.
updateRepo — repository voor updates.
updateBranch — te volgen branch.
updateFile — updatebestand of script.

### Media-instellingen

useOptical, autoimport_DVD en autoimport_CD regelen optische media. cam_on_at_startup en autoimport_CAM regelen camera-start en import. importShazam schakelt herkenning in. moveExported bepaalt of geëxporteerde bestanden worden verplaatst. createMp3Sampler maakt een sampler. importRetries en importRetryMinutes bepalen herhaalpogingen. unknownKeepDays bepaalt hoelang onbekende bestanden worden bewaard. convertMp4ToMp3 en makeOutputShow sturen conversie- en uitvoerfuncties aan.

### Audio-CD-modus

autoimport_CD kent drie waarden: 0 schakelt automatische import uit; 1 importeert een audio-cd; 2 probeert de cd te herkennen en importeert deze vervolgens. Controleer apparaatnamen en rechten voordat je de automatische import activeert.

### YouTube-instellingen

Relevante sleutels zijn ytHits:10, ytSleepRequests:30, ytSleepInterval:90, ytMaxSleepInterval:180, ytPlayerClient, fetchListHiddenDirs, ytdlpUpdateHours:24 en ytdlpDeno:1. De precieze werking van ytPlayerClient en fetchListHiddenDirs hangt af van de gebruikte scriptversie. yt-dlp wordt via GitHub bijgewerkt met SHA-256-controle. Met ytdlpDeno:1 kan Deno als JavaScript-runtime worden gebruikt.

### Vriendeninstellingen

randomFriends, shareFriends, shareData en dailySyncFriends regelen selectie, delen en synchronisatie. handleFriendsData bepaalt de verwerking: 0 = niet verwerken, 1 = importeren, 2 = exporteren, 3 = koppelen aan het archief. maxFriendBytes begrenst de gegevensomvang; cleanFriendsData regelt opruimacties.

### Audio-uitvoer

playRandomMusic en fillRandomList regelen willekeurig afspelen en het vullen van lijsten. audioOutput en audioDevice kiezen de uitvoer. playerSudo bepaalt of de speler met sudo wordt gestart. audioVolume stelt softwarevolume in. mixerControl, mixerVolume en mixerCard regelen de ALSA-mixer.

### Website en DNS

showArchiveOnline, autoSnapshot, iconCid, jsCid en notesCid sturen onderdelen van de online presentatie aan. mirrorURL, mirrorLevel, mirrorMaxGB en mirrorMaxHours begrenzen de mirrorfunctie. duckdnsToken en duckdnsDomain worden gebruikt voor DuckDNS. Let op: documentatieversies kunnen ook de sleutel mirrorIPNS noemen, terwijl commentaar in de daemon mirrorURL vermeldt. Controleer daarom de daadwerkelijk geïnstalleerde ripfsd.sh voordat je deze instelling wijzigt.

## 6. Daemon, automatisering en planning

### Daemon en dubbele instanties

ripfsd.sh is de centrale daemon en command-line ingang. De daemon voert periodieke taken uit en bewaakt de ingestelde processen. flock wordt gebruikt om te voorkomen dat meerdere exemplaren dezelfde daemon- of taakverwerking gelijktijdig uitvoeren. Als een taak vastloopt, onderzoek dan eerst het logbestand voordat je processen geforceerd beëindigt.

### Automatisering aan- en uitzetten

Het markerbestand ipfs-urls.delete-this-file-2-START-AUTOMATION schakelt automatisering uit zolang het aanwezig is. Door dit bestand te verwijderen, kan de automatisering weer doorgaan. Het markerbestand ipfs-urls.delete-this-file-2-STOP-AUTOMATION is een aanvullende stopmarkering. Controleer beide markeringen wanneer geplande taken niet starten.

### Taakintervallen

De scheduler kent taken op verschillende intervallen: iedere minuut, iedere vijf minuten, iedere vijftien minuten, ieder uur en dagelijks. De concrete taken hangen af van de scriptversie en configuratie. Gebruik de logbestanden om te bevestigen welke taak daadwerkelijk is uitgevoerd.

### Cron en absolute paden

Cron draait met een beperkte omgeving. Gebruik daarom absolute paden naar scripts en programma's waar nodig. Het voorbeeld @reboot /bin/ripfsd.sh is alleen juist wanneer het script daadwerkelijk op die locatie staat. Controleer ook PATH, gebruikersrechten en de beschikbaarheid van IPFS bij het opstarten.

## 7. Media-import en YouTube

### Importproces

Bestanden kunnen via importmappen en geconfigureerde bronnen binnenkomen. De daemon verwerkt de bestanden, kan metadata of herkenning uitvoeren en verplaatst of exporteert resultaten volgens de configuratie. Mislukte items kunnen in import-failed/ terechtkomen. Controleer deze map regelmatig en verwijder mislukte bestanden niet voordat de oorzaak bekend is.

### Shazam en onbekende bestanden

Wanneer importShazam is ingeschakeld en de vereiste hulpmiddelen beschikbaar zijn, kan herkenning worden gebruikt om onbekende audio te identificeren. Niet-herkende bestanden kunnen tijdelijk in mp3-unknown/ worden bewaard. unknownKeepDays bepaalt de bewaartermijn. Resultaten van automatische herkenning moeten steekproefsgewijs worden gecontroleerd.

### YouTube en yt-dlp

YouTube-functionaliteit gebruikt yt-dlp. Het script kan de tool bijwerken vanaf GitHub en controleert daarbij de SHA-256-hash. Gebruik de ingestelde wachttijden om opeenvolgende verzoeken te spreiden. Deno kan als runtime worden ingezet wanneer ytdlpDeno is ingeschakeld. Platformwijzigingen kunnen ertoe leiden dat downloads tijdelijk niet werken; controleer dan eerst yt-dlp-versie, runtime en logs.

### Import veilig uitvoeren

Test nieuwe importinstellingen met een kleine selectie bestanden. Houd bronbestanden beschikbaar totdat de uitvoer is gecontroleerd. Let op bestandsnamen met speciale tekens, beschadigde media, dubbele bestanden en onvoldoende vrije ruimte.

## 8. Muziek en audio

### Afspelen

ToolIPFS kan mpg123 gebruiken voor audioafspelen en willekeurige muzieklijsten. playRandomMusic schakelt willekeurig afspelen in; fillRandomList vult de daarvoor gebruikte lijst. audioOutput en audioDevice bepalen de uitvoerroute. Controleer de gekozen ALSA- of andere audioapparaatnaam op het systeem.

### Volume en mixer

De opdracht volume accepteert waarden van 0 tot 100, relatieve wijzigingen met +N of -N en show om de huidige instelling te tonen. Als mixerControl actief is, kan het ALSA-mixervolume direct worden aangepast. Zonder mixerControl wordt het softwarevolume van mpg123 ingesteld voor het volgende nummer. mixerVolume en mixerCard bepalen de mixerinstellingen.

### Audio automatisch configureren

audio-autoconf voert een diagnose of automatische configuratie van de audio-uitvoer uit. audio-test controleert de afspeelroute. Als er geen geluid is, controleer dan eerst apparaatselectie, gebruikersgroepen, mixerstatus, sudo-instellingen en de beschikbaarheid van mpg123 en alsa-utils.

### Optische media

Voor audio-cd's bepaalt autoimport_CD of de functie uit staat, direct importeert of eerst probeert te herkennen. Voor dvd's gebruikt de daemon de optische-media-instellingen en de map optical/DVDs/. Controleer dat het juiste apparaat beschikbaar is en dat de gebruiker toegang heeft.

## 9. Videobewerking

### MP4 samenvoegen

De opdracht mergemp4 kan meerdere MP4-bestanden samenvoegen. De standaarduitvoer heet output.mp4. Afhankelijk van de bronbestanden kan kopiëren zonder hercodering of opnieuw coderen worden gekozen. Gebruik gelijke codecs, resoluties en tijdsbases waar mogelijk om compatibiliteitsproblemen te voorkomen.

```bash
ripfsd.sh mergemp4 [bestanden...]
ripfsd.sh mergemp4 --copy clip1.mp4 clip2.mp4
ripfsd.sh mergemp4 --encode --width 1920 --height 1080 --fps 25 clip1.mp4 clip2.mp4
```

### Beschikbare opties

--copy probeert streams zonder hercodering samen te voegen. --encode activeert hercodering. --width N en --height N stellen de uitvoerafmetingen in; --fps N stelt de beeldsnelheid in. Controleer het eindresultaat met ffprobe en speel het bestand volledig af voordat je het origineel verwijdert.

### Segmenten en frames

De map tools/10s-slices/ is bedoeld voor het opdelen van oudere MP4-bronnen in segmenten van tien seconden met ffmpeg. Mislukte invoerbestanden blijven beschikbaar voor onderzoek. tools/mp4-to-jpg/ genereert elke tien seconden een JPG-frame in een submap met de videonaam.

### Andere conversies

De hulpmappen ondersteunen onder meer MP4-naar-MP3, MP4-naar-3D, HEVC/x265, monochrome video en het verdelen van bestanden over mappen. Controleer altijd de benodigde codec-ondersteuning, beschikbare ruimte en uitvoerkwaliteit. Hercompressie kan kwaliteit verliezen en veel processortijd vragen.

## 10. IPFS-archief, websites en herstel

### CID's en IPFS

Een CID identificeert inhoud in IPFS. De opdracht cid <bestand> berekent een CID met een only-hash-methode of een equivalent daarvan. Dit berekent de identificator zonder het bestand aan de lokale IPFS-opslag toe te voegen. Een CID alleen garandeert niet dat de inhoud ergens beschikbaar blijft; er moet een node zijn die de inhoud bewaart en aanbiedt.

### URL-lijsten

IPFS-lijsten gebruiken het formaat <CID>;<Pad>. Bewaar deze lijsten zorgvuldig: ze kunnen nodig zijn om bestanden terug te vinden of de directorystructuur opnieuw op te bouwen. Verander de scheidingstekens of de volgorde niet tenzij de gebruikte scriptversie dat expliciet ondersteunt.

### Move en rebuild

move verwerkt .import-invoer, voegt inhoud toe aan IPFS en genereert lijsten of websitegegevens. Afhankelijk van de taak kunnen bronbestanden worden verplaatst of gewijzigd; maak daarom eerst een back-up. rebuild downloadt inhoud waarnaar wordt verwezen en herstelt de directorystructuur. Bestaande bestanden worden niet overschreven.

### Symbolizer

De symbolizer koppelt een bron aan een doel en ondersteunt de modi rsync, archive, snap, rebuild, safe, blackhole, justLink en alternate. De standaardtimeout is 3600 seconden. Sommige modi, waaronder archive, snap en blackhole, kunnen brongegevens wijzigen. Begrijp de gekozen modus en test met kopieën voordat je echte archieven verwerkt.

## 11. Vrienden en gegevensuitwisseling

### Delen en synchroniseren

De friends/-mappen bevatten gegevens voor uitwisseling met andere gebruikers. shareFriends, shareData, randomFriends en dailySyncFriends bepalen welke gegevens worden gedeeld of gesynchroniseerd. maxFriendBytes begrenst de hoeveelheid gegevens. Houd rekening met bandbreedte, opslagruimte en de privacy van gedeelde bestanden.

### Verwerking van vriendenbestanden

handleFriendsData gebruikt de waarden 0 tot en met 3: geen verwerking, importeren, exporteren of koppelen aan het archief. friends/archive/ bewaart archiefgegevens en friends/global/ bevat globale gedeelde gegevens. Controleer herkomst en inhoud voordat bestanden in je eigen bibliotheek worden opgenomen.

### Opschonen

cleanFriendsData kan opruimacties uitvoeren. Controleer de configuratie en maak een back-up voordat je opschonen activeert. Verwijder geen bestanden waarvan de enige beschikbare kopie bij een vriend of in een externe IPFS-node staat.

## 12. Website-mirror en DuckDNS

### Website naar IPFS

web2ipfs probeert eerst HTTPS en daarna HTTP. De opdracht kan een website ophalen en de inhoud naar IPFS overbrengen. De optie --silent vermindert de wget-uitvoer. De optie --mirror publiceert de gegenereerde CID onder de IPNS-naam van de node en werkt lokale statusbestanden bij.

```bash
ripfsd.sh web2ipfs <domein> [--silent] [--mirror]
```

### Mirrorlimieten

mirrorURL, mirrorLevel, mirrorMaxGB en mirrorMaxHours bepalen de mirrorbron, het niveau en de grenzen voor opslag en looptijd. Houd de limieten conservatief om te voorkomen dat een grote website onverwacht veel ruimte of netwerkverkeer gebruikt. Controleer na publicatie of de CID en de gatewayweergave kloppen.

### DuckDNS

duckdnsToken en duckdnsDomain worden gebruikt om een dynamische DNS-naam bij te werken. Behandel het token als een wachtwoord: plaats het niet in openbare repositories, screenshots of gedeelde logs. Controleer de DNS-resolutie en het logbestand duckdns.log wanneer de naam niet naar het juiste IP-adres verwijst.

### Mirrorcontrole

De logs mirror_wget.log en duckdns.log helpen bij het opsporen van download- en DNS-problemen. Een succesvolle download betekent niet automatisch dat de publicatie via IPFS of IPNS correct is. Controleer de resulterende CID, de node-status en de bereikbaarheid via een gateway.

## 13. Commandoreferentie

### Overzicht

De volgende opdrachten zijn beschikbaar via ripfsd.sh. De exacte opties kunnen per release verschillen; gebruik de lokale scriptversie als doorslaggevende referentie.

```bash
ripfsd.sh move
ripfsd.sh rebuild
ripfsd.sh web2ipfs <domein> [--silent] [--mirror]
ripfsd.sh symbolizer <bron> <doel> [modus] [timeout]
ripfsd.sh cid <bestand>
ripfsd.sh migrate-urls
ripfsd.sh update
ripfsd.sh ytdlp-update
ripfsd.sh job <functie>
ripfsd.sh volume [0-100|+N|-N|show]
ripfsd.sh audio-autoconf
ripfsd.sh audio-test
ripfsd.sh mergemp4 [bestanden...]
ripfsd.sh monochrome
```

### Opdrachtbetekenis

move verwerkt importgegevens en bouwt IPFS-lijsten op. rebuild herstelt bestanden en mappen vanuit verwijzingen. web2ipfs haalt een website op en publiceert deze naar IPFS. symbolizer voert een gekozen synchronisatie- of archiefmodus uit. cid berekent een CID zonder de inhoud toe te voegen aan de lokale store. migrate-urls migreert URL-lijsten. update werkt ToolIPFS bij; ytdlp-update werkt yt-dlp bij. job voert een benoemde taak uit. volume beheert het volume. audio-autoconf en audio-test diagnosticeren audio. mergemp4 voegt MP4-bestanden samen. monochrome start de monochrome videoconversie.

### Voorzichtig uitvoeren

Voer onbekende opdrachten eerst uit met testbestanden. Controleer de argumentvolgorde en het effect op bronbestanden. Gebruik geen destructieve of archiverende modus op je enige kopie.

## 14. Logs en diagnose

### Belangrijke logbestanden

ripfsd-boot.log registreert het opstarten. music.log bevat algemene muziek- en daemonmeldingen. import_stage1.log en import_run.log helpen bij importproblemen. mirror_wget.log registreert website-downloads. audio_autoconf.log bevat meldingen van audio-autoconfiguratie. duckdns.log bevat DNS-update-informatie.

### Diagnosevolgorde

Controleer eerst of de daemon actief is en of er een stopmarker aanwezig is. Lees daarna het relevante logbestand, controleer de configuratiesleutel en verifieer de afhankelijkheden. Controleer ten slotte rechten, vrije ruimte, netwerkverbinding en apparaatnamen. Verander telkens één instelling zodat het effect herkenbaar blijft.

### Herhaalbare tests

Gebruik kleine testbestanden en noteer de opdracht, configuratie en foutmelding. Herhaal de test na één gerichte wijziging. Bewaar logs wanneer je een bug meldt, maar verwijder tokens, privé-URL's en andere gevoelige gegevens voordat je ze deelt.

## 15. Probleemoplossing

### Daemon start niet

Controleer of ripfsd.sh uitvoerbaar is, of het pad in cron klopt en of de gebruiker toegang heeft tot de projectmappen. Kijk in ripfsd-boot.log. Controleer of een lockbestand of een nog actief proces de start verhindert. Controleer ook of de benodigde shell en programma's beschikbaar zijn.

### Automatisering voert geen taken uit

Controleer beide markerbestanden voor automatisering. Controleer de cron- of scheduleromgeving, absolute paden, gebruikersrechten en de tijdstempels in de logs. Een aanwezige START-AUTOMATION-marker betekent dat automatisering uit staat.

### IPFS-inhoud ontbreekt

Controleer of Kubo actief is, of de CID correct is en of ten minste één node de inhoud bewaart. Een met only-hash berekende CID betekent niet dat de inhoud lokaal is opgeslagen. Controleer gateway- en netwerktoegang.

### Import mislukt

Controleer import_run.log en import_stage1.log, vrije ruimte, bestandstype, rechten en de beschikbaarheid van ffmpeg of herkenningshulpmiddelen. Verplaats mislukte bestanden pas nadat je een kopie hebt gemaakt en de oorzaak hebt vastgesteld.

### Audio werkt niet

Controleer audioDevice, audioOutput, mixerCard en mixerControl. Test de ALSA-apparaten buiten ToolIPFS en controleer of mpg123 en alsa-utils zijn geïnstalleerd. Controleer gebruikersgroepen en eventuele sudo-instellingen.

### Video-conversie faalt

Controleer ffmpeg/ffprobe, codec-ondersteuning, invoerbestand en beschikbare schijfruimte. Gebruik eerst --copy wanneer streams compatibel zijn; probeer anders --encode met expliciete afmetingen en beeldsnelheid. Bekijk de volledige foutmelding en controleer de uitvoer met ffprobe.

### YouTube-download faalt

Werk yt-dlp bij, controleer de SHA-256-verificatie, de ingestelde runtime en Deno-instelling. Verhoog niet meteen alle verzoekfrequenties; houd rekening met tijdelijke platformbeperkingen. Controleer de yt-dlp-uitvoer en de daemonlogs.

### Mirror of DuckDNS faalt

Controleer de bron-URL, HTTPS/HTTP-bereikbaarheid, mirrorlimieten en DNS-token. Controleer dat het token niet verlopen is en dat het domein correct gespeld is. Bekijk mirror_wget.log en duckdns.log.

### Migratie of rebuild levert afwijkingen op

Stop verdere wijzigingen, maak een kopie van de huidige toestand en vergelijk de CID-lijst, bronbestanden en doelmappen. rebuild hoort bestaande bestanden niet te overschrijven. Controleer ontbrekende content en de beschikbaarheid van de betreffende IPFS-nodes.

## 16. Beveiliging en aanbevolen werkwijzen

### Back-ups en herstel

Bewaar minstens één onafhankelijke back-up van configuratie, CID-lijsten en onvervangbare mediabestanden. Test herstelprocedures met een kleine dataset. Een IPFS-CID is geen back-up op zichzelf: de inhoud moet daadwerkelijk door een node worden bewaard.

### Toegangsrechten

Gebruik worldWritable alleen wanneer je de gevolgen begrijpt. Beperk schrijfrechten op configuratie, scripts en gedeelde mappen. Voer de daemon uit onder een normale gebruiker waar mogelijk. Gebruik sudo alleen voor functies die dat echt nodig hebben.

### Geheimen en privacy

Bescherm DuckDNS-tokens en eventuele toegangsgegevens. Publiceer geen persoonlijke mediabestanden of privégegevens zonder toestemming. Controleer de inhoud van friends/ en de mirrorbron voordat je deze deelt of publiek beschikbaar maakt.

### Updates en verificatie

Werk ToolIPFS en afhankelijkheden bewust bij. Controleer de herkomst van scripts en hashes. Bewaar de vorige werkende versie en configuratie totdat de nieuwe versie is getest. Noteer versie, datum en wijzigingen.

### Veilige dagelijkse routine

Controleer periodiek de logs, vrije schijfruimte, back-ups, mislukte imports en bereikbaarheid van IPFS-inhoud. Test destructieve opdrachten uitsluitend op kopieën. Bij twijfel: stop de automatisering, maak een back-up en onderzoek eerst het effect van de beoogde opdracht.

## Aanvullende opmerking over paden

Verwijzingen naar projectmappen in deze handleiding beginnen bij `../music/` of zijn relatief aan de projectstructuur. Dit maakt de documentatie beter verplaatsbaar binnen de thuismap. Cron-voorbeelden gebruiken daarentegen een absoluut pad, omdat cron geen projectrelatieve paden kent.

## Licentie en bijdragen

Raadpleeg de projectrepository voor de actuele licentie, broncode, wijzigingen en bijdragen.