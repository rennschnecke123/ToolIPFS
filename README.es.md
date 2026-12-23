# ToolIPFS 1.12.28 — Manual (español)

**Proyecto:** https://github.com/rennschnecke123/toolipfs  
**Daemon y herramienta de línea de comandos:** `ripfsd.sh`  
**Versión de la documentación:** 1.12.28 — 21 de diciembre de 2026

> Las rutas se muestran de forma relativa a partir de `../music/` para permitir trasladar posteriormente el directorio del proyecto. Para cron debe utilizarse una ruta absoluta.

## Introducción

ToolIPFS combina la gestión local de medios con IPFS. Según la configuración, puede importar música y vídeo, convertir archivos, crear CID y listas de URL, intercambiar datos, replicar sitios web y recuperar archivos. El daemon puede iniciarse automáticamente y ejecutar tareas periódicas.

## 1. Descripción general y funciones

ToolIPFS es un entorno basado en Bash para gestionar, importar, procesar, archivar e intercambiar archivos multimedia mediante IPFS. El programa central es ripfsd.sh. Se encarga de las funciones del daemon, las tareas programadas, la importación de medios, las conversiones, la publicación en IPFS y la recuperación de datos. No todas las funciones están activadas de forma predeterminada.

## 2. Requisitos del sistema

Se necesitan Bash, IPFS/Kubo, rsync, ffmpeg y ffprobe, ImageMagick, mpg123, yt-dlp, Deno o un entorno JavaScript compatible, wget o curl, flock, motion, songrec y alsa-utils. Algunos componentes solo son necesarios para funciones opcionales. Asegúrese de disponer de espacio suficiente y realice copias de seguridad periódicas.

## 3. Instalación y primer inicio

Coloque ripfsd.sh en la ubicación ejecutable deseada e inícielo:

    chmod +x ripfsd.sh
    ./ripfsd.sh

En el primer inicio, el daemon crea los directorios y archivos de configuración que falten. La configuración existente se conserva. La versión se guarda en ../music/version.txt. También se pueden migrar estructuras de directorios antiguas. Para el inicio automático, cron puede utilizar, por ejemplo, @reboot /bin/ripfsd.sh; adapte la ruta absoluta a su instalación. flock evita que se ejecuten varias instancias del daemon al mismo tiempo.

## 4. Estructura de directorios

El directorio de trabajo es ../music/ y el archivo de configuración es ../music/ripfs.conf. Directorios importantes: data/live/, data/online/, data/offline/, friends/, friends/archive/, friends/global/, optical/CDs/, optical/DVDs/, tools/10s-slices/, tools/concat-mp4/, tools/convert-2-mp3/, tools/convert-2-mp4/, tools/convert-2-3d/, tools/convert-2-x265/, tools/mp4-to-jpg/, tools/mp4-to-monochrome/, tools/files2dir/, export/input/, export/output/, import/, import-failed/, mp3-in/, mp3-out/, mp3-unknown/, CAM/, snapshot/, snapshot-import/, randomPlay/, data-backups/, logs/ y trash/. Durante la migración no se sobrescriben deliberadamente los archivos existentes.

## 5. Configuración

Los ajustes se encuentran en ../music/ripfs.conf. Sintaxis: key:value. Los comentarios comienzan con #. Las claves distinguen entre mayúsculas y minúsculas. Evite las claves duplicadas: el daemon lee la primera coincidencia.

Opciones generales: ipfs_online_at_startup, start_rips_at_startup, restartEngine, maxSpace, gatewayLAN, worldWritable, updateInterval, updateRepo, updateBranch y updateFile.

Medios: useOptical, autoimport_DVD, autoimport_CD, cam_on_at_startup, autoimport_CAM, importShazam, moveExported, createMp3Sampler, importRetries, importRetryMinutes, unknownKeepDays, convertMp4ToMp3 y makeOutputShow. autoimport_CD: 0 = desactivado, 1 = importar CD de audio, 2 = reconocer e importar CD de audio.

YouTube: ytHits:10, ytSleepRequests:30, ytSleepInterval:90, ytMaxSleepInterval:180, ytPlayerClient, fetchListHiddenDirs, ytdlpUpdateHours:24 y ytdlpDeno:1. yt-dlp se descarga desde GitHub y se verifica mediante SHA-256. ytdlpDeno:1 permite utilizar Deno.

Amigos: randomFriends, shareFriends, shareData, dailySyncFriends, handleFriendsData, maxFriendBytes y cleanFriendsData. handleFriendsData: 0 = no procesar, 1 = importar, 2 = exportar, 3 = enlazar con el archivo.

Audio: playRandomMusic, fillRandomList, audioOutput, audioDevice, playerSudo, audioVolume, mixerControl, mixerVolume y mixerCard.

Sitio web y DNS: showArchiveOnline, autoSnapshot, iconCid, jsCid, notesCid, mirrorURL, mirrorLevel, mirrorMaxGB, mirrorMaxHours, duckdnsToken y duckdnsDomain. Algunas referencias del README mencionan mirrorIPNS, mientras que los comentarios del daemon indican mirrorURL. Compruebe la versión del daemon instalada.

## 6. Daemon, automatización y planificación

El daemon ejecuta tareas a intervalos de un minuto, cinco minutos, quince minutos, una hora y un día. El archivo ipfs-urls.delete-this-file-2-START-AUTOMATION desactiva la automatización mientras exista. Elimínelo para reanudarla. ipfs-urls.delete-this-file-2-STOP-AUTOMATION es una marca adicional para detener tareas. Compruebe estos archivos si las tareas dejan de ejecutarse inesperadamente.

## 7. Importación de medios y YouTube

Los archivos se procesan desde los directorios de importación o mediante los medios ópticos y las cámaras configuradas. Las importaciones fallidas permanecen en import-failed/. Las descargas de YouTube utilizan yt-dlp. Los límites de solicitudes y los tiempos de espera ayudan a reducir la carga. Mantenga yt-dlp actualizado y consulte los registros si fallan las descargas.

## 8. Música y audio

Las funciones de audio utilizan, entre otros, mpg123 y ALSA. ToolIPFS puede reproducir música aleatoria, completar listas de reproducción y configurar el dispositivo de salida. El comando volume permite consultar o cambiar el volumen. Si mixerControl está activo, se modifica inmediatamente el mezclador ALSA. Sin esa opción, se establece el volumen de software de mpg123 para la siguiente pista.

## 9. Procesamiento de vídeo

El procesamiento de vídeo utiliza ffmpeg y ffprobe. tools/mp4-to-jpg/ genera imágenes JPG cada diez segundos en una subcarpeta con el nombre del vídeo. tools/10s-slices/ divide archivos MP4 antiguos en segmentos de diez segundos. Los archivos que no se puedan procesar permanecen disponibles para su revisión. Los directorios de conversión permiten trabajar, entre otros formatos, con MP3, MP4, 3D y x265.

## 10. Archivo IPFS, sitio web y recuperación

Las listas IPFS utilizan el formato <CID>;<Path>. move procesa los archivos importados, añade contenido a IPFS y genera listas y datos para el sitio web. Los archivos de origen pueden moverse, modificarse o eliminarse: haga una copia de seguridad antes. rebuild descarga el contenido referenciado y restaura la estructura de directorios; no sobrescribe los archivos existentes. cid <file> calcula un CID mediante ipfs add --only-hash o un método equivalente, sin añadir el archivo al almacenamiento IPFS local.

## 11. Amigos e intercambio de datos

Los ajustes de amigos determinan si los datos se comparten, sincronizan diariamente, importan, exportan o vinculan a un archivo. Configure cuidadosamente los límites de tamaño y las opciones de limpieza. Antes de activar el intercambio automático, compruebe qué datos estarán accesibles para otras personas.

## 12. Réplica de sitios web y DuckDNS

web2ipfs intenta primero HTTPS y después HTTP. --silent reduce la salida de wget. --mirror publica el CID generado bajo el nombre IPNS del nodo y actualiza los archivos de estado locales. Los ajustes de réplica incluyen mirrorURL, mirrorLevel, mirrorMaxGB y mirrorMaxHours. DuckDNS utiliza duckdnsToken y duckdnsDomain. Proteja el token como si fuera una contraseña.

## 13. Comandos

Comandos importantes:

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

mergemp4 admite --copy, --encode, --width N, --height N y --fps N. El archivo de salida predeterminado es output.mp4. Los modos de symbolizer son rsync, archive, snap, rebuild, safe, blackhole, justLink y alternate. El tiempo de espera predeterminado es de 3600 segundos. Los modos archive, snap y blackhole pueden modificar los datos de origen.

## 14. Registros y diagnóstico

Registros importantes: ripfsd-boot.log, music.log, import_stage1.log, import_run.log, mirror_wget.log, audio_autoconf.log y duckdns.log. Ante un error, empiece por el registro correspondiente. Después compruebe el espacio disponible, los permisos, la conexión de red, el estado de IPFS y las dependencias.

## 15. Solución de problemas

El daemon no funciona: compruebe los permisos de ejecución, la ruta absoluta de cron y las marcas de parada. Falla la importación: revise los archivos de origen, los permisos de escritura, el espacio libre y import_stage1.log o import_run.log. Falla una descarga de YouTube: compruebe yt-dlp, Deno, la red y los tiempos de espera. No hay audio: ejecute audio-autoconf y audio-test y compruebe los dispositivos ALSA. Falla la réplica: revise DNS, token, URL, pasarela IPFS y mirror_wget.log. La recuperación no sobrescribe archivos existentes; examine los conflictos manualmente.

## 16. Seguridad y buenas prácticas

Conserve copias de seguridad de la configuración y haga una copia antes de ejecutar move o un modo de symbolizer que modifique datos. Limite los permisos de escritura; active worldWritable solo si es imprescindible. No comparta el token de DuckDNS ni otros secretos. Compruebe qué datos se publican mediante IPFS o las funciones de amigos. Mantenga Kubo, yt-dlp y las demás dependencias actualizadas. Pruebe periódicamente los procedimientos de recuperación y revise los registros después de importaciones o actualizaciones importantes.

## Proyecto y actualizaciones

Código fuente y actualizaciones: https://github.com/rennschnecke123/toolipfs. Antes de instalar o actualizar, compruebe siempre el contenido y el origen de los scripts.
