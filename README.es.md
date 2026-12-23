# ToolIPFS – Manual y referencia técnica (español)

**Versión:** 1.12.28  
**Base de documentación:** 21 de diciembre de 2026  
**Proyecto:** https://github.com/rennschnecke123/toolipfs

> Este manual describe las funciones y la configuración de ToolIPFS. Si existe alguna diferencia, prevalece la versión de `ripfsd.sh` instalada localmente.

## Índice
- [1. Descripción general](#1-descripcin-general)
- [2. Requisitos del sistema](#2-requisitos-del-sistema)
- [3. Instalación y primer inicio](#3-instalacin-y-primer-inicio)
- [4. Estructura de directorios](#4-estructura-de-directorios)
- [5. Configuración](#5-configuracin)
- [6. Daemon, automatización y planificación](#6-daemon-automatizacin-y-planificacin)
- [7. Importación multimedia y YouTube](#7-importacin-multimedia-y-youtube)
- [8. Música y audio](#8-msica-y-audio)
- [9. Procesamiento de vídeo](#9-procesamiento-de-vdeo)
- [10. Archivo IPFS, sitios web y recuperación](#10-archivo-ipfs-sitios-web-y-recuperacin)
- [11. Amigos e intercambio de datos](#11-amigos-e-intercambio-de-datos)
- [12. Réplica web y DuckDNS](#12-rplica-web-y-duckdns)
- [13. Referencia de comandos](#13-referencia-de-comandos)
- [14. Registros y diagnóstico](#14-registros-y-diagnstico)
- [15. Solución de problemas](#15-solucin-de-problemas)
- [16. Seguridad y buenas prácticas](#16-seguridad-y-buenas-prcticas)

## 1. Descripción general

### ToolIPFS en pocas palabras

ToolIPFS es un entorno basado en Bash para organizar, procesar, archivar e intercambiar archivos multimedia mediante IPFS/Kubo. El programa central es ripfsd.sh. El script combina el procesamiento local de archivos con almacenamiento IPFS, planificación de tareas, herramientas de audio y vídeo, intercambio con amigos y publicación o réplica de sitios web.

### Funciones principales

El entorno puede importar y ordenar archivos multimedia, crear listas de CID de IPFS, reconstruir datos a partir de esas listas, transferir sitios web a IPFS, ejecutar tareas periódicas y realizar operaciones de audio y vídeo. Según la configuración, también puede utilizar medios ópticos, importar desde cámaras, reconocer música con Shazam, descargar contenido de YouTube, gestionar carpetas de amigos y actualizar DuckDNS.

### Flujo de trabajo y datos

Los archivos llegan mediante carpetas de importación o fuentes configuradas. El daemon procesa las tareas según los ajustes y los intervalos programados. Los identificadores IPFS (CID) apuntan al contenido; la estructura local de carpetas y las listas asociadas ayudan a localizarlo o recuperarlo. Comprueba siempre qué operaciones pueden mover o modificar los archivos originales.

## 2. Requisitos del sistema

### Entorno básico

Se necesita un sistema Linux con Bash y espacio libre suficiente. El espacio requerido depende de la colección multimedia, el repositorio IPFS, los archivos temporales de conversión, las copias de seguridad y las réplicas de sitios web. Reserva espacio adicional para vídeos grandes y operaciones de recuperación.

### Dependencias

Las herramientas utilizadas incluyen IPFS/Kubo, rsync, ffmpeg y ffprobe, ImageMagick, mpg123, yt-dlp, Deno u otro entorno JavaScript compatible, wget o curl, flock, motion, songrec y alsa-utils. No todas las funciones necesitan todos los paquetes. Por ello, una dependencia ausente puede detectarse únicamente al ejecutar la función correspondiente.

### Permisos y red

El usuario que ejecuta ripfsd.sh debe tener permisos de lectura y escritura en las carpetas de ToolIPFS y acceso a los dispositivos necesarios. Las funciones de audio, cámara, medios ópticos y red pueden requerir permisos de grupo o ajustes adicionales del sistema. La funcionalidad IPFS requiere una instalación operativa de Kubo y una configuración correcta del daemon.

## 3. Instalación y primer inicio

### Preparación

Coloca ripfsd.sh en el entorno previsto y verifica el origen del archivo. Si ya existen datos o configuración, crea primero una copia de seguridad. No ejecutes el script como root salvo que la configuración específica de tu sistema lo exija.

### Dar permisos y ejecutar

Haz que el script sea ejecutable e inícialo desde el directorio de trabajo elegido:

```bash
chmod +x ripfsd.sh
./ripfsd.sh
```

### Inicialización

En el primer inicio, el daemon crea las carpetas y el archivo de configuración que falten. La configuración existente se conserva; revisa los valores predeterminados antes de activar funciones. La información de versión se guarda en ../music/version.txt. Durante una migración pueden trasladarse carpetas antiguas a la nueva estructura. Comprueba al terminar la estructura de directorios y los registros.

### Inicio automático

Se puede utilizar una entrada de cron para iniciar el daemon al arrancar el sistema. Usa la ruta absoluta al script ejecutable y adapta este ejemplo a tu instalación:

```bash
@reboot /bin/ripfsd.sh
```

## 4. Estructura de directorios

### Directorios principales

ToolIPFS separa los datos activos, en línea y fuera de línea; el intercambio con amigos; los medios ópticos; las herramientas; la importación y exportación; el audio; las cámaras; las instantáneas; las copias de seguridad; los registros y los archivos temporales eliminados. La estructura permite identificar qué archivos esperan procesamiento y cuáles ya se han publicado o archivado.

### Árbol de carpetas

data/live/     datos locales activos
data/online/   datos disponibles en línea
data/offline/  datos fuera de línea
friends/       intercambio con amigos
friends/archive/  archivo de archivos de amigos
friends/global/   datos globales compartidos
optical/CDs/   CD de audio
optical/DVDs/  fuentes DVD
tools/10s-slices/       segmentos de vídeo de 10 segundos
tools/concat-mp4/       unión de archivos MP4
tools/convert-2-mp3/    extracción de audio
tools/convert-2-mp4/    conversión de vídeo
tools/convert-2-3d/     conversión 3D
tools/convert-2-x265/   conversión HEVC
 tools/mp4-to-jpg/      fotogramas de vídeo en JPG
tools/mp4-to-monochrome/ vídeo monocromo
tools/files2dir/        distribución de archivos en carpetas
export/input/    origen de exportación
export/output/   resultado de exportación
import/          archivos entrantes
import-failed/   importaciones fallidas
mp3-in/          MP3 entrantes
mp3-out/         MP3 procesados
mp3-unknown/     audio no reconocido
CAM/             archivos de cámara
snapshot/        instantáneas
snapshot-import/ instantáneas importadas
randomPlay/      listas de reproducción aleatoria
data-backups/    copias de seguridad
logs/            registros
trash/           papelera temporal

### Migración segura

Al trasladar directorios antiguos, ToolIPFS intenta conservar los datos existentes. No confíes ciegamente en una migración automática: compara origen y destino, comprueba el espacio disponible y crea antes una copia de seguridad independiente. Los archivos existentes no deben sobrescribirse deliberadamente.

## 5. Configuración

### Formato del archivo

El archivo de configuración se encuentra normalmente en ../music/ripfs.conf. Cada ajuste utiliza el formato clave:valor. Las líneas que empiezan por # son comentarios. Las claves distinguen mayúsculas y minúsculas. Utiliza una sola definición por clave: si aparece repetida, el daemon puede leer la primera coincidencia. Haz una copia del archivo antes de modificarlo.

### Ajustes generales

ipfs_online_at_startup — conecta IPFS al iniciar.
start_rips_at_startup — ejecuta tareas de inicio relacionadas con ripfs.
restartEngine — controla el reinicio del motor o daemon.
maxSpace — espacio máximo reservado o utilizado.
gatewayLAN — configuración de la puerta de enlace LAN.
worldWritable — permisos amplios de escritura; actívalos solo conscientemente.
updateInterval — intervalo de comprobación de actualizaciones.
updateRepo — repositorio de actualizaciones.
updateBranch — rama que se seguirá.
updateFile — archivo o script de actualización.

### Ajustes multimedia

useOptical, autoimport_DVD y autoimport_CD controlan los medios ópticos. cam_on_at_startup y autoimport_CAM regulan el inicio de cámara y la importación. importShazam activa el reconocimiento. moveExported determina si se mueven los archivos exportados. createMp3Sampler crea una selección MP3. importRetries e importRetryMinutes definen los reintentos. unknownKeepDays establece cuánto tiempo se conservan los archivos desconocidos. convertMp4ToMp3 y makeOutputShow controlan la conversión y la salida.

### Modo de CD de audio

autoimport_CD admite tres valores: 0 desactiva la importación automática; 1 importa un CD de audio; 2 intenta reconocer el CD y después lo importa. Comprueba el nombre del dispositivo y los permisos antes de activar la importación automática.

### Ajustes de YouTube

Las claves relevantes son ytHits:10, ytSleepRequests:30, ytSleepInterval:90, ytMaxSleepInterval:180, ytPlayerClient, fetchListHiddenDirs, ytdlpUpdateHours:24 y ytdlpDeno:1. El comportamiento exacto de ytPlayerClient y fetchListHiddenDirs depende de la versión del script. yt-dlp se actualiza desde GitHub con verificación SHA-256. Con ytdlpDeno:1 se puede utilizar Deno como entorno JavaScript.

### Ajustes de amigos

randomFriends, shareFriends, shareData y dailySyncFriends controlan la selección, el uso compartido y la sincronización. handleFriendsData determina el tratamiento: 0 = no procesar, 1 = importar, 2 = exportar, 3 = enlazar con el archivo. maxFriendBytes limita el volumen de datos; cleanFriendsData controla las tareas de limpieza.

### Salida de audio

playRandomMusic y fillRandomList controlan la reproducción aleatoria y el llenado de listas. audioOutput y audioDevice seleccionan la salida. playerSudo determina si el reproductor se inicia con sudo. audioVolume establece el volumen por software. mixerControl, mixerVolume y mixerCard controlan el mezclador ALSA.

### Web y DNS

showArchiveOnline, autoSnapshot, iconCid, jsCid y notesCid controlan elementos de la presentación en línea. mirrorURL, mirrorLevel, mirrorMaxGB y mirrorMaxHours limitan la función de réplica. duckdnsToken y duckdnsDomain se utilizan para DuckDNS. Atención: algunas versiones de la documentación también mencionan mirrorIPNS, mientras que los comentarios del daemon indican mirrorURL. Comprueba el ripfsd.sh instalado antes de cambiar este ajuste.

## 6. Daemon, automatización y planificación

### Daemon e instancias duplicadas

ripfsd.sh es el daemon central y la interfaz de línea de comandos. Ejecuta tareas periódicas y supervisa los procesos configurados. Se utiliza flock para evitar que varias instancias ejecuten simultáneamente el mismo daemon o tarea. Si una tarea se bloquea, examina primero los registros antes de finalizar procesos a la fuerza.

### Activar y detener la automatización

El archivo marcador ipfs-urls.delete-this-file-2-START-AUTOMATION desactiva la automatización mientras exista. Al eliminarlo, la automatización puede continuar. El marcador ipfs-urls.delete-this-file-2-STOP-AUTOMATION constituye una señal adicional de parada. Comprueba ambos archivos cuando las tareas programadas no se ejecuten.

### Intervalos de tareas

El planificador contempla tareas cada minuto, cada cinco minutos, cada quince minutos, cada hora y diariamente. Las tareas concretas dependen de la versión del script y de la configuración. Utiliza los registros para confirmar qué tarea se ha ejecutado realmente.

### Cron y rutas absolutas

Cron se ejecuta con un entorno limitado. Por eso, utiliza rutas absolutas a los scripts y programas cuando sea necesario. El ejemplo @reboot /bin/ripfsd.sh solo es válido si el script está realmente en esa ubicación. Comprueba también PATH, permisos del usuario y disponibilidad de IPFS durante el arranque.

## 7. Importación multimedia y YouTube

### Proceso de importación

Los archivos pueden llegar mediante carpetas de importación y fuentes configuradas. El daemon procesa los archivos, puede reconocerlos o consultar metadatos y mueve o exporta los resultados según la configuración. Los elementos fallidos pueden quedar en import-failed/. Revisa esta carpeta con regularidad y no elimines archivos fallidos antes de conocer la causa.

### Shazam y archivos desconocidos

Cuando importShazam está activado y las herramientas necesarias están disponibles, se puede utilizar el reconocimiento para identificar audio desconocido. Los archivos no reconocidos pueden conservarse temporalmente en mp3-unknown/. unknownKeepDays determina el periodo de conservación. Conviene comprobar por muestreo los resultados del reconocimiento automático.

### YouTube y yt-dlp

La función de YouTube utiliza yt-dlp. El script puede actualizar la herramienta desde GitHub y verificar su suma SHA-256. Utiliza los tiempos de espera configurados para espaciar las solicitudes. Deno puede actuar como entorno de ejecución si ytdlpDeno está activado. Los cambios de la plataforma pueden provocar fallos temporales; comprueba primero la versión de yt-dlp, el entorno de ejecución y los registros.

### Importación segura

Prueba los nuevos ajustes de importación con una pequeña selección de archivos. Conserva los originales hasta comprobar el resultado. Presta atención a nombres con caracteres especiales, archivos multimedia dañados, duplicados y falta de espacio libre.

## 8. Música y audio

### Reproducción

ToolIPFS puede utilizar mpg123 para reproducir audio y crear listas aleatorias. playRandomMusic activa la reproducción aleatoria; fillRandomList rellena la lista correspondiente. audioOutput y audioDevice determinan la ruta de salida. Comprueba el nombre del dispositivo ALSA u otro dispositivo de audio del sistema.

### Volumen y mezclador

El comando volume acepta valores de 0 a 100, cambios relativos mediante +N o -N y show para mostrar el ajuste actual. Si mixerControl está activo, el volumen del mezclador ALSA puede cambiarse inmediatamente. Sin mixerControl, se establece el volumen por software de mpg123 para la siguiente pista. mixerVolume y mixerCard determinan los ajustes del mezclador.

### Configuración automática de audio

audio-autoconf realiza un diagnóstico o una configuración automática de la salida de audio. audio-test comprueba la ruta de reproducción. Si no hay sonido, revisa primero el dispositivo seleccionado, los grupos de usuario, el estado del mezclador, los ajustes sudo y la disponibilidad de mpg123 y alsa-utils.

### Medios ópticos

Para los CD de audio, autoimport_CD determina si la función está desactivada, importa directamente o intenta reconocer el disco primero. Para DVD, el daemon utiliza los ajustes de medios ópticos y la carpeta optical/DVDs/. Comprueba que el dispositivo correcto esté disponible y que el usuario tenga acceso.

## 9. Procesamiento de vídeo

### Unir archivos MP4

El comando mergemp4 puede unir varios archivos MP4. El nombre de salida predeterminado es output.mp4. Según los archivos de origen, puede copiarse sin recodificar o volver a codificarse. Siempre que sea posible, utiliza códecs, resoluciones y bases de tiempo compatibles para evitar problemas.

```bash
ripfsd.sh mergemp4 [archivos...]
ripfsd.sh mergemp4 --copy clip1.mp4 clip2.mp4
ripfsd.sh mergemp4 --encode --width 1920 --height 1080 --fps 25 clip1.mp4 clip2.mp4
```

### Opciones disponibles

--copy intenta unir los flujos sin recodificación. --encode activa la recodificación. --width N y --height N establecen las dimensiones de salida; --fps N fija la frecuencia de imagen. Comprueba el resultado con ffprobe y reproduce el vídeo completo antes de borrar el original.

### Segmentos y fotogramas

La carpeta tools/10s-slices/ está destinada a dividir vídeos MP4 antiguos en segmentos de diez segundos mediante ffmpeg. Los archivos de entrada que fallen permanecen disponibles para su análisis. tools/mp4-to-jpg/ genera una imagen JPG cada diez segundos en una subcarpeta con el nombre del vídeo.

### Otras conversiones

Las carpetas de herramientas también permiten MP4 a MP3, conversión 3D, HEVC/x265, vídeo monocromo y distribución de archivos en directorios. Comprueba la compatibilidad de códecs, el espacio disponible y la calidad de salida. La recompresión puede reducir la calidad y consumir mucho tiempo de procesador.

## 10. Archivo IPFS, sitios web y recuperación

### CID e IPFS

Un CID identifica contenido en IPFS. El comando cid <archivo> calcula un CID mediante un método only-hash o equivalente. Calcula el identificador sin añadir el archivo al almacenamiento IPFS local. Un CID por sí solo no garantiza que el contenido siga disponible: algún nodo debe conservarlo y ofrecerlo.

### Listas de URL

Las listas IPFS utilizan el formato <CID>;<Ruta>. Conserva estas listas con cuidado: pueden ser necesarias para localizar archivos o reconstruir la estructura de directorios. No cambies los separadores ni el orden salvo que la versión del script lo admita expresamente.

### Move y rebuild

move procesa entradas .import, añade contenido a IPFS y genera listas o datos del sitio web. Según la tarea, los archivos de origen pueden moverse o modificarse; por eso, crea primero una copia de seguridad. rebuild descarga el contenido referenciado y restaura la estructura de directorios. Los archivos existentes no se sobrescriben.

### Symbolizer

symbolizer vincula un origen con un destino y admite los modos rsync, archive, snap, rebuild, safe, blackhole, justLink y alternate. El tiempo de espera predeterminado es de 3600 segundos. Algunos modos, incluidos archive, snap y blackhole, pueden modificar datos de origen. Comprende el modo elegido y pruébalo con copias antes de procesar archivos reales.

## 11. Amigos e intercambio de datos

### Compartir y sincronizar

Las carpetas friends/ contienen datos para intercambiar con otros usuarios. shareFriends, shareData, randomFriends y dailySyncFriends determinan qué datos se comparten o sincronizan. maxFriendBytes limita el volumen. Ten en cuenta el ancho de banda, el almacenamiento y la privacidad de los archivos compartidos.

### Procesamiento de archivos de amigos

handleFriendsData utiliza valores de 0 a 3: no procesar, importar, exportar o enlazar con el archivo. friends/archive/ conserva los datos archivados y friends/global/ contiene datos globales compartidos. Comprueba el origen y el contenido antes de incorporarlos a tu propia biblioteca.

### Limpieza

cleanFriendsData puede ejecutar tareas de limpieza. Revisa la configuración y crea una copia de seguridad antes de activar la limpieza. No elimines archivos cuya única copia disponible esté en manos de un amigo o en un nodo IPFS externo.

## 12. Réplica web y DuckDNS

### Transferir un sitio web a IPFS

web2ipfs intenta primero HTTPS y después HTTP. El comando puede descargar un sitio web y transferir su contenido a IPFS. La opción --silent reduce la salida de wget. La opción --mirror publica el CID generado bajo el nombre IPNS del nodo y actualiza los archivos de estado locales.

```bash
ripfsd.sh web2ipfs <dominio> [--silent] [--mirror]
```

### Límites de la réplica

mirrorURL, mirrorLevel, mirrorMaxGB y mirrorMaxHours determinan la fuente, el nivel y los límites de almacenamiento y duración. Mantén límites prudentes para evitar que un sitio web grande consuma inesperadamente espacio o tráfico de red. Después de publicar, comprueba el CID y la presentación a través de la puerta de enlace.

### DuckDNS

duckdnsToken y duckdnsDomain se utilizan para actualizar un nombre DNS dinámico. Trata el token como una contraseña: no lo incluyas en repositorios públicos, capturas de pantalla ni registros compartidos. Si el nombre no apunta a la dirección IP correcta, comprueba la resolución DNS y el archivo duckdns.log.

### Comprobación de la réplica

Los registros mirror_wget.log y duckdns.log ayudan a localizar problemas de descarga y DNS. Una descarga correcta no significa automáticamente que la publicación mediante IPFS o IPNS también funcione. Comprueba el CID resultante, el estado del nodo y el acceso a través de una puerta de enlace.

## 13. Referencia de comandos

### Lista de comandos

Los siguientes comandos están disponibles mediante ripfsd.sh. Las opciones exactas pueden variar entre versiones; la versión instalada localmente es la referencia definitiva.

```bash
ripfsd.sh move
ripfsd.sh rebuild
ripfsd.sh web2ipfs <dominio> [--silent] [--mirror]
ripfsd.sh symbolizer <origen> <destino> [modo] [timeout]
ripfsd.sh cid <archivo>
ripfsd.sh migrate-urls
ripfsd.sh update
ripfsd.sh ytdlp-update
ripfsd.sh job <función>
ripfsd.sh volume [0-100|+N|-N|show]
ripfsd.sh audio-autoconf
ripfsd.sh audio-test
ripfsd.sh mergemp4 [archivos...]
ripfsd.sh monochrome
```

### Descripción de comandos

move procesa los datos de importación y construye listas IPFS. rebuild restaura archivos y directorios a partir de referencias. web2ipfs descarga un sitio web y lo publica en IPFS. symbolizer ejecuta un modo de sincronización o archivado. cid calcula un CID sin añadir el contenido al almacén local. migrate-urls migra listas de URL. update actualiza ToolIPFS; ytdlp-update actualiza yt-dlp. job ejecuta una tarea con nombre. volume administra el volumen. audio-autoconf y audio-test diagnostican el audio. mergemp4 une archivos MP4. monochrome inicia la conversión a vídeo monocromo.

### Ejecución prudente

Prueba primero los comandos desconocidos con archivos de ensayo. Comprueba el orden de los argumentos y el efecto sobre los archivos de origen. No utilices modos destructivos o de archivado sobre tu única copia.

## 14. Registros y diagnóstico

### Archivos de registro importantes

ripfsd-boot.log registra el inicio. music.log contiene mensajes generales de música y del daemon. import_stage1.log e import_run.log ayudan a investigar problemas de importación. mirror_wget.log registra las descargas web. audio_autoconf.log contiene mensajes de configuración automática de audio. duckdns.log contiene información de actualización DNS.

### Orden de diagnóstico

Comprueba primero si el daemon está activo y si existe algún marcador de parada. Después, lee el registro pertinente, verifica la clave de configuración y comprueba las dependencias. Por último, revisa permisos, espacio libre, conexión de red y nombres de dispositivos. Cambia un solo ajuste cada vez para poder identificar el efecto.

### Pruebas reproducibles

Utiliza archivos de prueba pequeños y anota el comando, la configuración y el mensaje de error. Repite la prueba después de un único cambio específico. Conserva los registros al comunicar un error, pero elimina tokens, URL privadas y otros datos sensibles antes de compartirlos.

## 15. Solución de problemas

### El daemon no se inicia

Comprueba que ripfsd.sh sea ejecutable, que la ruta de cron sea correcta y que el usuario tenga acceso a las carpetas del proyecto. Consulta ripfsd-boot.log. Comprueba si un archivo de bloqueo o un proceso activo impide el inicio. Verifica también que el intérprete de comandos y los programas necesarios estén disponibles.

### La automatización no ejecuta tareas

Comprueba los dos archivos marcadores de automatización. Revisa el entorno de cron o del planificador, las rutas absolutas, los permisos del usuario y las marcas de tiempo de los registros. Si existe el marcador START-AUTOMATION, la automatización está desactivada.

### Falta contenido IPFS

Comprueba que Kubo esté activo, que el CID sea correcto y que al menos un nodo conserve el contenido. Un CID calculado con only-hash no significa que el contenido esté guardado localmente. Comprueba el acceso a la puerta de enlace y a la red.

### La importación falla

Revisa import_run.log e import_stage1.log, el espacio disponible, el tipo de archivo, los permisos y la disponibilidad de ffmpeg o de las herramientas de reconocimiento. No muevas los archivos fallidos hasta haber creado una copia y determinado la causa.

### El audio no funciona

Comprueba audioDevice, audioOutput, mixerCard y mixerControl. Prueba los dispositivos ALSA fuera de ToolIPFS y verifica que mpg123 y alsa-utils estén instalados. Revisa los grupos de usuario y los ajustes sudo.

### Falla la conversión de vídeo

Comprueba ffmpeg/ffprobe, la compatibilidad de códecs, el archivo de entrada y el espacio en disco. Prueba primero --copy cuando los flujos sean compatibles; en caso contrario, utiliza --encode con dimensiones y frecuencia de imagen explícitas. Examina el mensaje de error completo y valida la salida con ffprobe.

### Falla la descarga de YouTube

Actualiza yt-dlp, comprueba la verificación SHA-256, el entorno de ejecución y el ajuste de Deno. No aumentes inmediatamente la frecuencia de solicitudes; ten en cuenta las limitaciones temporales de la plataforma. Revisa la salida de yt-dlp y los registros del daemon.

### Falla la réplica o DuckDNS

Comprueba la URL de origen, la disponibilidad HTTPS/HTTP, los límites de réplica y el token DNS. Verifica que el token no haya caducado y que el dominio esté escrito correctamente. Consulta mirror_wget.log y duckdns.log.

### La migración o reconstrucción presenta diferencias

Detén los cambios adicionales, copia el estado actual y compara la lista de CID, los archivos de origen y las carpetas de destino. rebuild no debería sobrescribir archivos existentes. Comprueba el contenido ausente y la disponibilidad de los nodos IPFS correspondientes.

## 16. Seguridad y buenas prácticas

### Copias de seguridad y recuperación

Conserva al menos una copia de seguridad independiente de la configuración, las listas de CID y los archivos multimedia irremplazables. Prueba los procedimientos de recuperación con un conjunto pequeño de datos. Un CID IPFS no es una copia de seguridad por sí solo: algún nodo debe conservar realmente el contenido.

### Permisos de acceso

Utiliza worldWritable solo si comprendes sus consecuencias. Limita los permisos de escritura en la configuración, los scripts y las carpetas compartidas. Siempre que sea posible, ejecuta el daemon con un usuario normal. Utiliza sudo únicamente para las funciones que realmente lo necesiten.

### Secretos y privacidad

Protege los tokens de DuckDNS y cualquier dato de acceso. No publiques archivos multimedia personales ni datos privados sin permiso. Comprueba el contenido de friends/ y la fuente de réplica antes de compartirlos o hacerlos públicos.

### Actualizaciones y verificación

Actualiza ToolIPFS y sus dependencias de forma consciente. Comprueba el origen de los scripts y las sumas de verificación. Conserva la versión anterior y la configuración funcional hasta probar la nueva versión. Anota la versión, la fecha y los cambios realizados.

### Rutina diaria segura

Revisa periódicamente los registros, el espacio disponible, las copias de seguridad, las importaciones fallidas y la disponibilidad del contenido IPFS. Prueba los comandos destructivos únicamente con copias. En caso de duda, detén la automatización, crea una copia de seguridad e investiga primero el efecto del comando previsto.

## Nota adicional sobre las rutas

Las referencias a las carpetas del proyecto comienzan en `../music/` o son relativas a la estructura del proyecto. Esto permite trasladar la documentación a otra ubicación dentro del directorio personal. Los ejemplos de cron utilizan una ruta absoluta, ya que cron no conoce las rutas relativas al proyecto.

## Licencia y contribuciones

Consulta el repositorio del proyecto para conocer la licencia vigente, el código fuente, los cambios y las contribuciones.