# ToolIPFS -- Manuel utilisateur

**Version :** 1.12.28\
**Date :** 19 décembre 2026\
**Système d'exploitation :** Linux\
**Répertoire de travail :** `../music/`\
**Configuration :** `../music/ripfs.conf`

ToolIPFS associe la gestion locale des médias au réseau décentralisé
IPFS. `ripfsd.sh` est le démon central exécuté en arrière-plan et
l'interface en ligne de commande. Ce manuel décrit l'organisation du
projet, la configuration, l'automatisation, les traitements multimédias,
l'archivage IPFS, la mise en miroir de sites Web, le diagnostic et
l'utilisation en toute sécurité.

> **Convention de chemins :** les chemins de ce manuel commencent à
> `../music/...`. Cette convention permet de déplacer le projet dans le
> répertoire personnel de l'utilisateur. En interne, le démon utilise le
> répertoire `.ipfs/music/` de l'utilisateur. Les entrées cron doivent
> utiliser des chemins absolus et ne doivent pas dépendre du répertoire
> courant.

## Sommaire

1.  Présentation et fonctionnalités
2.  Prérequis
3.  Installation et premier démarrage
4.  Structure des répertoires
5.  Configuration
6.  Démon, automatisation et planification
7.  Importation de médias et YouTube
8.  Musique et audio
9.  Traitement vidéo
10. Archive IPFS, site Web et restauration
11. Amis et échange de données
12. Miroir de sites Web et DuckDNS
13. Commandes
14. Journaux et diagnostics
15. Dépannage
16. Sécurité et bonnes pratiques

------------------------------------------------------------------------

## 1. Présentation et fonctionnalités

ToolIPFS associe la gestion locale des médias à IPFS. Le démon
`ripfsd.sh` surveille les répertoires de travail, lance les tâches
planifiées et gère l'importation, l'archivage, la lecture, les
sauvegardes et la publication.

Les fonctionnalités comprennent l'initialisation IPFS et la gestion de
la passerelle ; l'importation et la conversion MP3/MP4 ; la recherche et
le téléchargement YouTube avec yt-dlp ; l'importation de CD, DVD et
fichiers de caméra lorsque le matériel et les logiciels nécessaires sont
disponibles ; la lecture aléatoire avec mpg123 ; l'assemblage vidéo, la
conversion monochrome et le découpage en segments de dix secondes ; les
listes IPFS et les données de site Web ; les instantanés, sauvegardes et
restaurations ; les listes Friends et l'échange de données ; la mise en
miroir de sites Web ; les mises à jour DuckDNS ; ainsi que la
vérification et la mise à jour des versions.

Les fonctions disponibles dépendent de la configuration, des logiciels
installés et des données d'entrée. Elles ne sont pas toutes activées par
défaut.

## 2. Prérequis

  -----------------------------------------------------------------------
  Programme                           Utilisation
  ----------------------------------- -----------------------------------
  Bash                                Exécution du démon

  IPFS/Kubo                           Stockage décentralisé, passerelle
                                      et réseau

  rsync                               Transfert et synchronisation de
                                      fichiers

  ffmpeg / ffprobe                    Traitement audio et vidéo

  ImageMagick                         Traitement d'images

  mpg123                              Lecture musicale

  yt-dlp                              Recherche et téléchargement YouTube

  Deno ou autre environnement JS      Prise en charge JavaScript pour
  compatible                          yt-dlp

  wget, curl                          Accès Web et mises à jour

  flock                               Empêcher plusieurs instances du
                                      démon

  motion                              Surveillance de caméra, si utilisée

  songrec                             Reconnaissance musicale, si
                                      utilisée

  alsa-utils                          Diagnostic audio et commande du
                                      mélangeur
  -----------------------------------------------------------------------

L'absence d'un programme facultatif peut désactiver la fonction qui en
dépend sans nécessairement interrompre les autres fonctions.

## 3. Installation et premier démarrage

### 3.1 Préparation et démarrage

Rendre le démon exécutable puis le lancer :

``` bash
chmod +x ripfsd.sh
./ripfsd.sh
```

Il est également possible d'appeler la commande installée `ripfsd.sh` si
son répertoire figure dans `PATH`.

### 3.2 Premier démarrage

Au démarrage, ToolIPFS crée les répertoires de travail nécessaires,
vérifie l'environnement IPFS et crée `../music/ripfs.conf` si le fichier
n'existe pas. Une configuration existante n'est pas remplacée par le
fichier par défaut. La version active est inscrite dans
`../music/version.txt`.

Les anciens noms de répertoires sont migrés vers la structure actuelle.
Il est recommandé de sauvegarder les données importantes avant une mise
à niveau majeure.

### 3.3 Démarrage automatique

Une entrée cron peut lancer le démon au démarrage :

``` cron
@reboot /bin/ripfsd.sh
```

Adaptez le chemin de l'exécutable à votre installation. Les journaux
sont enregistrés dans `../music/logs/`. Cron ne garantit pas de
répertoire de travail particulier : n'utilisez donc pas de chemins
relatifs dans les commandes cron.

### 3.4 Protection contre les instances multiples

Le démon utilise `flock` et un fichier de verrouillage pour empêcher
l'exécution simultanée de plusieurs instances.

## 4. Structure des répertoires

  -----------------------------------------------------------------------
  Répertoire                          Fonction
  ----------------------------------- -----------------------------------
  `data/live/`                        Collections de données actives et
                                      visibles

  `data/online/`                      Archive en ligne

  `data/offline/`                     Archive hors ligne

  `friends/`                          Liste Friends et données d'échange

  `friends/archive/`                  Données individuelles des amis

  `friends/global/`                   Données combinées des amis

  `optical/CDs/`                      Espace de travail pour CD audio

  `optical/DVDs/`                     Espace de travail pour DVD

  `tools/10s-slices/`                 Découpage des MP4 en segments de 10
                                      secondes

  `tools/concat-mp4/`                 Assemblage de fichiers MP4

  `tools/convert-2-mp3/`              Extraction audio / conversion MP3

  `tools/convert-2-mp4/`              Conversion MP4

  `tools/convert-2-3d/`               Conversion vidéo 3D

  `tools/convert-2-x265/`             Conversion H.265

  `tools/mp4-to-jpg/`                 Extraction d'images fixes depuis
                                      MP4

  `tools/mp4-to-monochrome/`          Conversion vidéo monochrome

  `tools/files2dir/`                  Classement des fichiers dans des
                                      répertoires individuels

  `export/input/`                     Données entrantes à exporter

  `export/output/`                    Données d'export traitées

  `import/`                           Tâches d'importation

  `import-failed/`                    Importations échouées ou
                                      interrompues

  `mp3-in/`                           Entrée musicale

  `mp3-out/`                          Musique reconnue et classée

  `mp3-unknown/`                      Musique non reconnue

  `CAM/`                              Enregistrements de caméra

  `snapshot/`                         Sauvegardes

  `snapshot-import/`                  Sauvegardes à restaurer

  `randomPlay/`                       Listes de lecture

  `data-backups/`                     Sauvegardes de données

  `logs/`                             Fichiers journaux

  `trash/`                            Fichiers mis de côté
  -----------------------------------------------------------------------

### 4.1 Migration

Au démarrage, les anciens noms de répertoires sont migrés vers la
structure actuelle. Exemples : `data/` vers `data/live/`,
`data-archive-online/` vers `data/online/`, `data-archive-offline/` vers
`data/offline/`, `CDs/` et `DVDs/` vers `optical/`, les anciens
répertoires d'outils vidéo vers `tools/`, `exported/` vers
`export/output/` et les anciens fichiers/répertoires Friends vers
`friends/`.

Si la destination existe déjà, les contenus sont fusionnés sans écraser
intentionnellement les fichiers existants. Une sauvegarde reste
néanmoins recommandée.

## 5. Configuration

### 5.1 Format

Le fichier `../music/ripfs.conf` utilise une entrée par ligne :

``` text
cle:valeur
```

Les lignes commençant par `#` sont des commentaires. Les noms des clés
sont sensibles à la casse et doivent correspondre exactement. Évitez les
entrées en double : le démon lit la première occurrence correspondante.
Faites une copie de sauvegarde avant toute modification.

### 5.2 Fonctionnement et stockage

  -----------------------------------------------------------------------
  Clé                                 Signification
  ----------------------------------- -----------------------------------
  `ipfs_online_at_startup`            Connexion au réseau IPFS mondial

  `start_rips_at_startup`             Activation de l'automatisation au
                                      démarrage

  `restartEngine`                     Redémarrage de l'automatisation si
                                      l'espace disponible est suffisant

  `maxSpace`                          Limite d'utilisation du stockage,
                                      en pourcentage

  `gatewayLAN`                        Liaison de la passerelle en local
                                      ou exposition sur le réseau local

  `worldWritable`                     `1` active des permissions
                                      d'écriture étendues

  `updateInterval`                    Intervalle de vérification des
                                      mises à jour du démon, en heures

  `updateRepo`                        Dépôt GitHub utilisé pour les mises
                                      à jour

  `updateBranch`                      Branche GitHub

  `updateFile`                        Fichier du programme
  -----------------------------------------------------------------------

`maxSpace:95` définit une limite de stockage de 95 %. `maxSpace:0` ou
une valeur vide désactive le nettoyage normal du stockage et suspend
l'automatisation. `gatewayLAN:0` lie la passerelle à localhost ;
`gatewayLAN:1` autorise l'accès par toutes les interfaces IPv4.
N'utilisez `worldWritable:1` que si des permissions d'écriture étendues
sont réellement nécessaires. `updateInterval:0` désactive les
vérifications régulières ; `1` signifie toutes les heures et `24` une
fois par jour.

### 5.3 Paramètres d'importation

  -----------------------------------------------------------------------
  Clé                                 Fonction
  ----------------------------------- -----------------------------------
  `useOptical`                        Activer les lecteurs optiques

  `autoimport_DVD`                    Importation de DVD

  `autoimport_CD`                     Reconnaissance / importation de CD
                                      audio

  `cam_on_at_startup`                 Démarrer la surveillance caméra au
                                      démarrage

  `autoimport_CAM`                    Importer automatiquement les
                                      enregistrements caméra

  `importShazam`                      Importer la musique reconnue

  `moveExported`                      Traiter davantage les données
                                      exportées

  `createMp3Sampler`                  Créer des compilations MP3

  `importRetries`                     Nombre de nouvelles tentatives
                                      d'importation

  `importRetryMinutes`                Délai entre les tentatives

  `unknownKeepDays`                   Durée de conservation de la musique
                                      non reconnue

  `convertMp4ToMp3`                   Créer des fichiers MP3 à partir des
                                      MP4 importés

  `makeOutputShow`                    Associer un diaporama d'images à un
                                      audio MP3
  -----------------------------------------------------------------------

Pour `autoimport_CD`, les valeurs sont `0` (désactivé), `1` (importer le
CD audio) et `2` (reconnaître et importer le CD audio).

### 5.4 YouTube et yt-dlp

  -----------------------------------------------------------------------
  Clé                                 Fonction
  ----------------------------------- -----------------------------------
  `ytHits`                            Nombre maximal de résultats par
                                      terme de recherche

  `ytSleepRequests`                   Délai entre les requêtes de
                                      recherche

  `ytSleepInterval`                   Délai minimal entre les vidéos

  `ytMaxSleepInterval`                Délai maximal entre les vidéos

  `ytPlayerClient`                    Client YouTube facultatif

  `fetchListHiddenDirs`               Inclure les répertoires masqués des
                                      listes de recherche

  `ytdlpUpdateHours`                  Intervalle de vérification des
                                      mises à jour yt-dlp

  `ytdlpDeno`                         Installer Deno si aucun
                                      environnement JS adapté n'est
                                      disponible
  -----------------------------------------------------------------------

Les valeurs par défaut actuelles du code source comprennent `ytHits:10`,
`ytSleepRequests:30`, `ytSleepInterval:90`, `ytMaxSleepInterval:180`,
`ytdlpUpdateHours:24` et `ytdlpDeno:1`. Une valeur vide pour
`ytPlayerClient` laisse yt-dlp choisir. Si un client configuré ne
fournit aucun format, le commentaire du démon indique qu'une nouvelle
tentative est effectuée avec les clients par défaut.

yt-dlp est récupéré depuis son projet GitHub et son empreinte SHA-256
est vérifiée avant installation. Deno peut être installé en activant
`ytdlpDeno:1`.

### 5.5 Friends et échange de données

  -----------------------------------------------------------------------
  Clé                                 Fonction
  ----------------------------------- -----------------------------------
  `randomFriends`                     Rechercher des amis au hasard si la
                                      liste est vide

  `shareFriends`                      Échanger les listes Friends

  `shareData`                         Partager les données d'archive

  `dailySyncFriends`                  Synchronisation quotidienne

  `handleFriendsData`                 Définir le traitement des données
                                      reçues

  `maxFriendBytes`                    Limite de taille par ami

  `cleanFriendsData`                  Marquer les données pour nettoyage
                                      lorsque le stockage est faible
  -----------------------------------------------------------------------

Modes de `handleFriendsData` : `0` aucun traitement, `1` importation,
`2` exportation, `3` lien vers l'archive. Une valeur `group` configurée
est prioritaire sur `key` ; une clé basée sur MD5 est dérivée de `group`
et inscrite dans la configuration.

### 5.6 Audio

  Clé                 Fonction
  ------------------- ---------------------------------------------
  `playRandomMusic`   Activer la lecture aléatoire
  `fillRandomList`    Remplir automatiquement la liste de lecture
  `audioOutput`       Module de sortie mpg123
  `audioDevice`       Périphérique audio spécifique
  `playerSudo`        Lancer le lecteur avec sudo
  `audioVolume`       Volume numérique
  `mixerControl`      Contrôle du mélangeur ALSA
  `mixerVolume`       Volume du mélangeur
  `mixerCard`         Numéro de la carte son

Des valeurs vides pour `audioOutput` et `audioDevice` permettent la
sélection automatique du périphérique.

### 5.7 Site Web, miroir et DNS

  Clé                   Fonction
  --------------------- ---------------------------------------------
  `showArchiveOnline`   Afficher l'archive en ligne sur le site Web
  `autoSnapshot`        Sauvegardes automatiques
  `iconCid`             CID IPFS de l'icône du site
  `jsCid`               CID IPFS des fichiers JavaScript
  `notesCid`            CID IPFS du fichier graphique
  `mirrorURL`           URL pour la mise en miroir automatique
  `mirrorLevel`         Profondeur maximale des liens
  `mirrorMaxGB`         Taille maximale du téléchargement
  `mirrorMaxHours`      Durée maximale d'exécution
  `duckdnsToken`        Jeton d'accès DuckDNS
  `duckdnsDomain`       Noms de domaine sans `.duckdns.org`

**Note de compatibilité avec le code source :** le commentaire actuel du
démon documente `mirrorURL`. Le README existant mentionne `mirrorIPNS`,
mais cette clé ne figure pas dans le bloc de commentaires actuel du
démon. Ne vous fiez pas à `mirrorIPNS` sans confirmation explicite dans
le script installé.

## 6. Démon, automatisation et planification

### 6.1 Fichiers de contrôle de l'automatisation

Le fichier `ipfs-urls.delete-this-file-2-START-AUTOMATION` signifie que
l'automatisation est désactivée tant qu'il existe. Sa suppression
réactive généralement l'automatisation. Le démon utilise également
`ipfs-urls.delete-this-file-2-STOP-AUTOMATION` pour le contrôle
opérationnel. Traitez ces deux fichiers comme des fichiers de commande ;
ne les supprimez et ne les renommez pas par inadvertance.

### 6.2 Planificateur

Le démon vérifie les tâches planifiées à différents intervalles : chaque
minute, toutes les cinq minutes, toutes les quinze minutes, toutes les
heures et chaque jour à minuit. Selon la tâche, ces intervalles couvrent
la préparation des importations, les listes de lecture, les tâches
vidéo, les médias et caméras, la gestion du stockage, le classement des
fichiers, l'assemblage MP4, les restaurations d'instantanés, les
exportations, les miroirs, les nouvelles tentatives, DuckDNS, la
reconnaissance musicale, la synchronisation Friends, les
archives/sauvegardes, les mises à jour et les ressources du site Web.
Une vérification planifiée ne signifie pas que chaque tâche effectue un
travail à chaque passage : des fichiers d'entrée et des paramètres
activés sont généralement nécessaires.

### 6.3 Exécuter une tâche isolée

``` bash
ripfsd.sh job <function_name>
```

Utilisez uniquement des noms de fonctions présents dans le script
installé. Cette commande est utile pour le diagnostic et la maintenance.

## 7. Importation de médias et YouTube

### 7.1 Importation générale

Placez les fichiers dans les répertoires d'entrée prévus. Lorsque
l'automatisation est activée, le démon les prépare et les traite. La
zone de travail temporaire est `../music/.import/` ; les opérations
interrompues ou échouées sont enregistrées ou placées en attente d'une
nouvelle tentative dans `../music/import-failed/`.

### 7.2 Flux de travail MP3

-   `mp3-in/` : fichiers d'entrée
-   `mp3-out/` : pistes reconnues et classées
-   `mp3-unknown/` : pistes non reconnues

Vérifiez les fichiers non reconnus avant de les supprimer.

### 7.3 YouTube

Les termes de recherche sont lus dans les listes prévues à cet effet
dans la zone de données. Les téléchargements sont traités avec des
délais. Le nombre de résultats et les délais sont contrôlés par les
paramètres YouTube de `ripfs.conf`.

Mise à jour manuelle de yt-dlp :

``` bash
ripfsd.sh ytdlp-update
```

En cas d'échec des téléchargements, vérifiez la version installée,
l'environnement JavaScript, l'accès réseau, la liste de recherche et les
journaux. Une valeur vide pour `ytPlayerClient` laisse yt-dlp
sélectionner automatiquement un client.

### 7.4 CD, DVD et caméra

L'importation optique nécessite un lecteur compatible et des paramètres
activés. La surveillance de caméra nécessite `motion`. Les
enregistrements sont collectés dans `CAM/` et peuvent être traités si
l'importation automatique de la caméra est activée.

## 8. Musique et audio

### 8.1 Lecture aléatoire

La lecture utilise `mpg123`. Paramètres typiques :

``` text
playRandomMusic:1
fillRandomList:1
```

Le démon recherche une liste de lecture valide `audio.m3u` dans
`randomPlay/`. Si aucune liste n'est disponible, la boucle de lecture
attend et vérifie à nouveau ultérieurement.

### 8.2 Réglage du volume

``` bash
ripfsd.sh volume
ripfsd.sh volume show
ripfsd.sh volume 60
ripfsd.sh volume +5
ripfsd.sh volume -10
```

Les valeurs sont limitées à 0--100 %. Si `mixerControl` est défini, le
mélangeur ALSA est utilisé et les changements prennent effet
immédiatement. Sans configuration du mélangeur, `audioVolume` est
modifié pour mpg123 ; le volume numérique s'applique à partir de la
piste suivante.

### 8.3 Détection et test audio

``` bash
ripfsd.sh audio-autoconf
ripfsd.sh audio-test
```

`audio-autoconf` recherche une combinaison fonctionnelle de module de
sortie et de périphérique, puis inscrit les valeurs détectées dans
`ripfs.conf`. `audio-test` répertorie les cartes son, les périphériques,
les ressources occupées et les modules du lecteur, puis teste les
périphériques ALSA détectés. `alsa-utils` est nécessaire pour commander
le mélangeur. Vérifiez l'appartenance aux groupes de l'utilisateur si
les permissions audio sont insuffisantes.

## 9. Traitement vidéo

### 9.1 Assembler des fichiers MP4

``` bash
ripfsd.sh mergemp4
ripfsd.sh mergemp4 video1.mp4 video2.mp4
ripfsd.sh mergemp4 video1.mp4 video2.mp4 result.mp4
```

Sans arguments de fichier, les MP4 du répertoire courant sont traités.
Le fichier de sortie par défaut est `output.mp4`. Options disponibles :
`--copy` (copier les flux si possible), `--encode` (réencoder),
`--width N`, `--height N` et `--fps N`.

### 9.2 Conversion monochrome

``` bash
ripfsd.sh monochrome
```

Cette commande traite les fichiers MP4 du répertoire courant. Après un
traitement réussi, les versions originale et monochrome sont distinguées
par les suffixes `-color` et `-monochrome`.

### 9.3 Répertoires d'outils

Le répertoire `tools/` contient des espaces de travail de conversion et
de traitement, notamment pour la 3D, H.265, MP4 vers JPG et les segments
de dix secondes.

Les MP4 placés dans `tools/mp4-to-jpg/` sont convertis en images fixes :
le code actuel crée une image JPG toutes les dix secondes dans un
sous-répertoire portant le nom de la vidéo. Les anciens MP4 placés dans
`tools/10s-slices/` sont découpés en segments de dix secondes avec
ffmpeg. Les fichiers dont le traitement échoue sont conservés.

## 10. Archive IPFS, site Web et restauration

### 10.1 Listes CID

Les listes associent un CID IPFS au chemin local d'origine. Format de
chaque ligne :

``` text
<CID>;<Path>
```

Un CID identifie un contenu dans IPFS. La liste locale sert à restaurer
l'arborescence d'origine.

### 10.2 Ajouter les données d'importation à IPFS

``` bash
ripfsd.sh move
```

Cette commande traite la zone `.import` prévue, ajoute les fichiers à
IPFS et crée des listes ainsi que des données de site Web. Un traitement
réussi peut modifier ou supprimer les données source. Sauvegardez les
données d'entrée au préalable.

### 10.3 Restaurer les données

Depuis le répertoire contenant la liste `ipfs-urls.txt` correspondante :

``` bash
ripfsd.sh rebuild
```

Le démon télécharge les contenus référencés depuis IPFS et restaure
l'arborescence. Les fichiers existants ne devraient pas être écrasés.

### 10.4 Passerelle

Le port de la passerelle locale dans le script actuel est 8080 :

``` text
http://localhost:8080
```

Avec `gatewayLAN:0`, la passerelle est liée à localhost. Avec
`gatewayLAN:1`, elle est liée à toutes les interfaces IPv4. En cas
d'exposition sur un réseau local, limitez l'accès aux réseaux de
confiance.

## 11. Amis et échange de données

La liste Friends est stockée dans `../music/friends/friends.txt`. Les
données individuelles des amis se trouvent sous
`../music/friends/archive/` ; les données combinées se trouvent sous
`../music/friends/global/`.

Le comportement des échanges dépend de `shareFriends`, `shareData`,
`dailySyncFriends`, `handleFriendsData` et `maxFriendBytes`. Vérifiez
les contenus qui seront inclus avant de partager des fichiers
personnels. Une valeur `group` peut générer une clé de sous-répertoire
non évidente ; la clé dérivée est enregistrée dans la configuration sous
`key`.

## 12. Miroir de sites Web et DuckDNS

### 12.1 Mettre un site Web en miroir

``` bash
ripfsd.sh web2ipfs example.com
ripfsd.sh web2ipfs example.com --silent
ripfsd.sh web2ipfs example.com --mirror
```

Si aucun protocole n'est spécifié, le programme essaie HTTPS puis HTTP.
`--silent` réduit les messages wget affichés ; les détails sont inscrits
dans le journal de miroir. `--mirror` publie le CID généré sous le nom
IPNS de ce nœud et met à jour les fichiers d'état locaux prévus.

Les limites sont contrôlées par `mirrorLevel`, `mirrorMaxGB` et
`mirrorMaxHours`. Les valeurs vides utilisent les valeurs par défaut du
code source ; selon le commentaire source, `0` signifie illimité. Une
mise en miroir sans limites peut consommer beaucoup de stockage et de
bande passante.

La mise en miroir automatique avec `mirrorURL` est soumise à des
conditions de fonctionnement : l'automatisation doit être désactivée et
`restartEngine` doit être égal à `0` ou vide. Ne configurez pas de clés
non confirmées.

### 12.2 DuckDNS

DuckDNS est utilisé lorsque `duckdnsToken` et `duckdnsDomain` sont tous
deux configurés. Saisissez les domaines sans `.duckdns.org` ; plusieurs
domaines peuvent être séparés par des virgules selon le commentaire
source. Les mises à jour sont planifiées toutes les quinze minutes.

## 13. Commandes

  -----------------------------------------------------------------------------------------------
  Commande                                                    Fonction
  ----------------------------------------------------------- -----------------------------------
  `ripfsd.sh`                                                 Démarrer le démon

  `ripfsd.sh version`                                         Afficher la version locale

  `ripfsd.sh volume [0-100\|+N\|-N\|show]`                    Afficher ou régler le volume

  `ripfsd.sh audio-autoconf`                                  Détecter les paramètres audio
                                                              fonctionnels

  `ripfsd.sh audio-test`                                      Diagnostiquer les périphériques
                                                              audio

  `ripfsd.sh web2ipfs <URL\|Domain> [--silent] [--mirror]`    Mettre un site Web en miroir

  `ripfsd.sh mergemp4 [files...]`                             Assembler des fichiers MP4

  `ripfsd.sh monochrome`                                      Convertir des MP4 en monochrome

  `ripfsd.sh symbolizer <source> <target> [mode] [timeout]`   Synchroniser ou lier des fichiers

  `ripfsd.sh cid <file>`                                      Calculer un CID sans importation
                                                              normale

  `ripfsd.sh migrate-urls`                                    Normaliser les listes d'URL
                                                              existantes

  `ripfsd.sh rebuild`                                         Restaurer le contenu depuis une
                                                              liste CID

  `ripfsd.sh move`                                            Stocker les données d'importation
                                                              dans IPFS et créer les données du
                                                              site

  `ripfsd.sh update`                                          Lancer une vérification de mise à
                                                              jour

  `ripfsd.sh ytdlp-update`                                    Mettre à jour yt-dlp et, si
                                                              nécessaire, Deno

  `ripfsd.sh job <function_name>`                             Exécuter une tâche pour la tester
  -----------------------------------------------------------------------------------------------

### 13.1 Modes Symbolizer

Syntaxe générale :

``` bash
ripfsd.sh symbolizer <source> <target> [mode] [timeout]
```

  -----------------------------------------------------------------------
  Mode                                Signification
  ----------------------------------- -----------------------------------
  `rsync`                             Transférer les fichiers de la
                                      source vers la cible

  `archive`                           Déplacer les fichiers et lier la
                                      source

  `snap`                              Faire correspondre la cible à la
                                      source

  `rebuild`                           Recréer les liens symboliques

  `safe`                              Sélectionner automatiquement un
                                      mode de travail

  `blackhole`                         Déplacer les fichiers et supprimer
                                      les liens

  `justLink`                          Créer des liens vers les fichiers
                                      déjà présents dans la cible

  `alternate`                         Choisir un mode selon l'utilisation
                                      du stockage
  -----------------------------------------------------------------------

Le délai d'expiration par défaut est de 3600 secondes selon le README.
Les modes `archive`, `snap` et `blackhole` peuvent modifier les données
source. Vérifiez les deux chemins et effectuez une sauvegarde au
préalable.

### 13.2 Calculer un CID

``` bash
ripfsd.sh cid video.mp4
```

La commande utilise `ipfs add --only-hash` ou l'appel équivalent actuel.
Elle calcule un CID sans ajouter normalement le fichier au stockage IPFS
local.

## 14. Journaux et diagnostics

Les journaux sont enregistrés dans `../music/logs/`.

  Fichier journal        Contenu
  ---------------------- ---------------------------------
  `ripfsd-boot.log`      Messages de démarrage
  `music.log`            Lecture musicale
  `import_stage1.log`    Préparation de l'importation
  `import_run.log`       Traitement de l'importation
  `mirror_wget.log`      Récupération du site Web
  `audio_autoconf.log`   Configuration automatique audio
  `duckdns.log`          Mises à jour DuckDNS

Afficher les derniers messages :

``` bash
tail -n 50 ../music/logs/ripfsd-boot.log
```

Suivre un journal en direct :

``` bash
tail -f ../music/logs/music.log
```

Vérifications initiales :

``` bash
ripfsd.sh version
pgrep -af ripfsd.sh
df -h
```

## 15. Dépannage

### 15.1 Le démon ne démarre pas

Causes possibles : fichier non exécutable, mauvais chemin
d'installation, permissions insuffisantes ou instance déjà active.

``` bash
chmod +x ripfsd.sh
ripfsd.sh version
pgrep -af ripfsd.sh
```

### 15.2 La configuration est absente ou ignorée

``` bash
ls -l ../music/ripfs.conf
cat ../music/ripfs.conf
```

Vérifiez l'orthographe, les entrées en double et le fait que vous
modifiez bien le fichier de configuration utilisé par le démon actif.

### 15.3 Une importation est bloquée

``` bash
ls -lah ../music/.import/
ls -l ../music/ipfs-urls-import-searchlist.txt
tail -n 100 ../music/logs/import_run.log
```

Vérifiez `import-failed/`, la connexion IPFS, l'espace libre et les
programmes requis.

### 15.4 Les téléchargements YouTube échouent

``` bash
yt-dlp --version
ripfsd.sh ytdlp-update
```

Vérifiez l'accès réseau, la version de yt-dlp, l'environnement
JavaScript, la liste de recherche et les délais. Essayez de vider
`ytPlayerClient` pour laisser yt-dlp choisir automatiquement.

### 15.5 La musique ne se lit pas

``` bash
mpg123 --version
ripfsd.sh audio-test
ripfsd.sh audio-autoconf
ripfsd.sh volume show
```

Vérifiez la liste de lecture, le périphérique audio et les permissions
de l'utilisateur.

### 15.6 Le traitement vidéo échoue

``` bash
ffmpeg -version
ffprobe -version
```

Testez séparément le fichier d'entrée, vérifiez l'espace libre et
essayez un réencodage si les flux MP4 sont incompatibles.

### 15.7 L'espace de stockage est insuffisant

``` bash
df -h
du -sh ../music/
```

Examinez `maxSpace`, les sauvegardes, les fichiers temporaires et le
stockage IPFS. Ne supprimez pas de fichiers ni d'épingles IPFS sans
connaître leur fonction.

### 15.8 Les données Friends ne sont pas synchronisées

``` bash
cat ../music/friends/friends.txt
```

Vérifiez `shareFriends`, `shareData`, `dailySyncFriends`,
`handleFriendsData` et `maxFriendBytes`.

### 15.9 La mise en miroir échoue

``` bash
tail -n 100 ../music/logs/mirror_wget.log
```

Vérifiez l'URL, le réseau, IPFS, les limites de miroir et la durée
d'exécution. Le code actuel du démon documente `mirrorURL`.

### 15.10 Les mises à jour échouent

``` bash
ripfsd.sh version
ripfsd.sh update
```

Vérifiez `updateInterval`, `updateRepo`, `updateBranch` et `updateFile`.
GitHub doit être accessible et le fichier configuré doit exister.

## 16. Sécurité et bonnes pratiques

1.  Sauvegardez les données avant les mises à jour et les migrations de
    répertoires.
2.  N'utilisez `worldWritable:1` que si des permissions d'écriture
    étendues sont nécessaires.
3.  N'activez `gatewayLAN:1` que sur des réseaux locaux de confiance.
4.  Ne publiez jamais de jetons DuckDNS ni d'identifiants GitHub. Le
    commentaire source précise que le fichier contenant le jeton GitHub
    doit se trouver sous `../music`, séparément de la zone de
    configuration utilisateur, avec des permissions restrictives.
5.  Évitez la mise en miroir illimitée si vous ne maîtrisez pas les
    conséquences sur le stockage et la bande passante.
6.  Vérifiez la source et la cible avant d'utiliser `move`, `rebuild` ou
    les modes Symbolizer qui modifient les fichiers.
7.  Vérifiez précisément les contenus partagés par l'intermédiaire de
    Friends.
8.  Consultez régulièrement les journaux et isolez la fonction concernée
    lors du dépannage.

------------------------------------------------------------------------

## Version et sources

Ce manuel est basé sur le code source du projet ToolIPFS, version
**1.12.28**.

-   Projet : https://github.com/rennschnecke123/toolipfs
-   Démon :
    https://github.com/rennschnecke123/toolipfs/blob/main/ripfsd.sh
-   README :
    https://github.com/rennschnecke123/toolipfs/blob/main/README.md

Lorsque le README existant et le bloc de commentaires du démon actuel
diffèrent, ce manuel suit le bloc de commentaires du démon. Un exemple
connu est `mirrorURL` (documenté par le démon) par rapport à
`mirrorIPNS` (mentionné dans le README).
