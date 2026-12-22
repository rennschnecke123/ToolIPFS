# ToolIPFS -- User Manual

**Version:** 1.12.28\
**Date:** 19 December 2026\
**Operating system:** Linux\
**Working directory:** `../music/`\
**Configuration:** `../music/ripfs.conf`

ToolIPFS combines local media management with the decentralized IPFS
network. `ripfsd.sh` is the central background daemon and command-line
interface. This manual describes the project structure, configuration,
automation, media workflows, IPFS archiving, website mirroring,
diagnostics and safe operation.

> **Path convention:** Paths in this manual are written from
> `../music/...` onward. This is a documentation convention so the
> project can be relocated within a user's home directory. Internally,
> the daemon uses the user's `.ipfs/music/` directory. Cron entries
> should use absolute executable paths and must not rely on a particular
> current directory.

## Contents

1.  Overview and features
2.  Requirements
3.  Installation and first start
4.  Directory structure
5.  Configuration
6.  Daemon, automation and scheduling
7.  Media import and YouTube
8.  Music and audio
9.  Video processing
10. IPFS archive, website and recovery
11. Friends and data exchange
12. Website mirroring and DuckDNS
13. Commands
14. Logs and diagnostics
15. Troubleshooting
16. Security and best practices

------------------------------------------------------------------------

## 1. Overview and features

ToolIPFS combines local media management with IPFS. The `ripfsd.sh`
daemon monitors working directories, starts scheduled jobs and manages
importing, archiving, playback, backups and publishing.

Features include IPFS initialization and gateway management; MP3 and MP4
importing and conversion; YouTube search and downloads through yt-dlp;
CD, DVD and camera importing where hardware and software are available;
random playback with mpg123; video concatenation, monochrome conversion
and 10-second slices; IPFS lists and website data; snapshots, backups
and recovery; Friends lists and data exchange; website mirroring;
DuckDNS updates; and version checks and updates.

Features depend on configuration, available software and input data. Not
every function is enabled by default.

## 2. Requirements

  Program                                Purpose
  -------------------------------------- --------------------------------------------
  Bash                                   Run the daemon
  IPFS/Kubo                              Decentralized storage, gateway and network
  rsync                                  File transfer and synchronization
  ffmpeg / ffprobe                       Audio and video processing
  ImageMagick                            Image processing
  mpg123                                 Music playback
  yt-dlp                                 YouTube search and downloads
  Deno or another supported JS runtime   JavaScript support for yt-dlp
  wget, curl                             Web access and updates
  flock                                  Prevent multiple daemon instances
  motion                                 Camera monitoring, if used
  songrec                                Music recognition, if used
  alsa-utils                             Audio diagnostics and mixer control

A missing optional program may disable the feature that depends on it
without necessarily stopping the other functions.

## 3. Installation and first start

### 3.1 Prepare and start

Make the daemon executable and start it:

``` bash
chmod +x ripfsd.sh
./ripfsd.sh
```

You can also call the installed `ripfsd.sh` command if its installation
directory is in `PATH`.

### 3.2 First start

At startup, ToolIPFS creates required working directories, checks the
IPFS environment and creates `../music/ripfs.conf` if it does not exist.
An existing configuration is not replaced by the default file. The
running version is written to `../music/version.txt`.

Older directory names are migrated to the current structure. Back up
important data before a major version change.

### 3.3 Autostart

A cron entry can start the daemon at boot:

``` cron
@reboot /bin/ripfsd.sh
```

Adapt the executable path to your installation. Logs are stored under
`../music/logs/`. Cron does not guarantee a particular working
directory, so do not use relative paths in cron commands.

### 3.4 Single-instance protection

The daemon uses `flock` and a lock file to prevent multiple daemon
instances from running simultaneously.

## 4. Directory structure

  Directory                    Purpose
  ---------------------------- -----------------------------------------
  `data/live/`                 Active and visible data collections
  `data/online/`               Online archive
  `data/offline/`              Offline archive
  `friends/`                   Friends list and exchange data
  `friends/archive/`           Individual friends' data
  `friends/global/`            Combined friends' data
  `optical/CDs/`               Audio CD workspace
  `optical/DVDs/`              DVD workspace
  `tools/10s-slices/`          Split MP4 files into 10-second segments
  `tools/concat-mp4/`          Concatenate MP4 files
  `tools/convert-2-mp3/`       Extract audio / convert to MP3
  `tools/convert-2-mp4/`       MP4 conversion
  `tools/convert-2-3d/`        3D video conversion
  `tools/convert-2-x265/`      H.265 conversion
  `tools/mp4-to-jpg/`          Extract still images from MP4
  `tools/mp4-to-monochrome/`   Monochrome video conversion
  `tools/files2dir/`           Sort files into individual directories
  `export/input/`              Incoming export data
  `export/output/`             Processed export data
  `import/`                    Import jobs
  `import-failed/`             Failed or interrupted imports
  `mp3-in/`                    Music input
  `mp3-out/`                   Recognized and sorted music
  `mp3-unknown/`               Unrecognized music
  `CAM/`                       Camera recordings
  `snapshot/`                  Backups
  `snapshot-import/`           Backups to be restored
  `randomPlay/`                Playlists
  `data-backups/`              Data backups
  `logs/`                      Log files
  `trash/`                     Deferred files

### 4.1 Migration

At startup, older directory names are migrated to the current structure.
Examples include `data/` to `data/live/`, `data-archive-online/` to
`data/online/`, `data-archive-offline/` to `data/offline/`, `CDs/` and
`DVDs/` to `optical/`, older video tool directories to `tools/`,
`exported/` to `export/output/`, and old Friends files/directories to
`friends/`.

If a destination already exists, contents are merged without
intentionally overwriting existing files. A backup is nevertheless
recommended.

## 5. Configuration

### 5.1 Format

The file `../music/ripfs.conf` uses one setting per line:

``` text
key:value
```

Lines beginning with `#` are comments. Key names are case-sensitive and
must match exactly. Avoid duplicate entries: the daemon reads the first
matching entry. Make a backup before editing.

### 5.2 Operation and storage

  -----------------------------------------------------------------------
  Key                                 Meaning
  ----------------------------------- -----------------------------------
  `ipfs_online_at_startup`            Connect to the global IPFS network

  `start_rips_at_startup`             Enable automation at startup

  `restartEngine`                     Restart automation when sufficient
                                      storage is available

  `maxSpace`                          Storage usage limit, in percent

  `gatewayLAN`                        Bind the gateway locally or expose
                                      it on the LAN

  `worldWritable`                     `1` enables broad write permissions

  `updateInterval`                    Daemon update check interval, in
                                      hours

  `updateRepo`                        GitHub repository used for updates

  `updateBranch`                      GitHub branch

  `updateFile`                        Program file
  -----------------------------------------------------------------------

`maxSpace:95` sets a 95-percent storage limit. `maxSpace:0` or an empty
value disables normal storage cleanup and holds automation.
`gatewayLAN:0` binds the gateway to localhost; `gatewayLAN:1` allows
access through all IPv4 interfaces. Use `worldWritable:1` only when
broad write permissions are genuinely required. `updateInterval:0`
disables regular version checks; `1` means hourly and `24` daily.

### 5.3 Import settings

  Key                    Purpose
  ---------------------- ------------------------------------------
  `useOptical`           Enable optical drives
  `autoimport_DVD`       DVD importing
  `autoimport_CD`        Audio CD recognition / importing
  `cam_on_at_startup`    Start camera monitoring at boot
  `autoimport_CAM`       Automatically import camera recordings
  `importShazam`         Import recognized music
  `moveExported`         Further process exported data
  `createMp3Sampler`     Create MP3 samplers
  `importRetries`        Retry failed imports
  `importRetryMinutes`   Wait time between retries
  `unknownKeepDays`      Retention period for unrecognized music
  `convertMp4ToMp3`      Create MP3 files from imported MP4 files
  `makeOutputShow`       Combine an image show with MP3 audio

For `autoimport_CD`, values are `0` (off), `1` (import audio CD) and `2`
(recognize and import audio CD).

### 5.4 YouTube and yt-dlp

  Key                     Purpose
  ----------------------- --------------------------------------------------
  `ytHits`                Maximum results per search term
  `ytSleepRequests`       Delay between search requests
  `ytSleepInterval`       Minimum delay between videos
  `ytMaxSleepInterval`    Maximum delay between videos
  `ytPlayerClient`        Optional YouTube player client
  `fetchListHiddenDirs`   Include hidden search-list directories
  `ytdlpUpdateHours`      yt-dlp update check interval
  `ytdlpDeno`             Install Deno if a suitable JS runtime is missing

The current source defaults include `ytHits:10`, `ytSleepRequests:30`,
`ytSleepInterval:90`, `ytMaxSleepInterval:180`, `ytdlpUpdateHours:24`
and `ytdlpDeno:1`. An empty `ytPlayerClient` lets yt-dlp choose. If a
configured client provides no formats, the daemon comment says it
retries with default clients.

yt-dlp is obtained from its GitHub project and its SHA-256 checksum is
checked before installation. Deno can be installed by enabling
`ytdlpDeno:1`.

### 5.5 Friends and data exchange

  Key                   Purpose
  --------------------- ------------------------------------------------
  `randomFriends`       Search for random friends if the list is empty
  `shareFriends`        Exchange Friends lists
  `shareData`           Share archive data
  `dailySyncFriends`    Daily synchronization
  `handleFriendsData`   Define how received data is handled
  `maxFriendBytes`      Size limit per friend
  `cleanFriendsData`    Mark data for cleanup when storage is low

`handleFriendsData` modes: `0` no processing, `1` import, `2` export,
`3` link to the archive. A configured `group` takes precedence over
`key`; an MD5-based key is derived from `group` and written to the
configuration.

### 5.6 Audio

  Key                 Purpose
  ------------------- ---------------------------------
  `playRandomMusic`   Enable random playback
  `fillRandomList`    Automatically fill the playlist
  `audioOutput`       mpg123 output module
  `audioDevice`       Specific audio device
  `playerSudo`        Start the player with sudo
  `audioVolume`       Digital volume
  `mixerControl`      ALSA mixer control
  `mixerVolume`       Mixer volume
  `mixerCard`         Sound card number

Empty `audioOutput` and `audioDevice` values allow automatic device
selection.

### 5.7 Website, mirroring and DNS

  Key                   Purpose
  --------------------- ----------------------------------------
  `showArchiveOnline`   Show the online archive on the website
  `autoSnapshot`        Automatic backups
  `iconCid`             IPFS CID of the website icon
  `jsCid`               IPFS CID of JavaScript files
  `notesCid`            IPFS CID of the graphics file
  `mirrorURL`           URL for automatic mirroring
  `mirrorLevel`         Maximum link depth
  `mirrorMaxGB`         Maximum download size
  `mirrorMaxHours`      Maximum runtime
  `duckdnsToken`        DuckDNS access token
  `duckdnsDomain`       Domain names without `.duckdns.org`

**Source compatibility note:** The current daemon comment documents
`mirrorURL`. The existing README mentions `mirrorIPNS`, but that key is
not listed in the daemon's current comment block. Do not rely on
`mirrorIPNS` unless the current script explicitly confirms it.

## 6. Daemon, automation and scheduling

### 6.1 Automation control files

The file `ipfs-urls.delete-this-file-2-START-AUTOMATION` means
automation is OFF while it exists. Removing it generally enables
automation again. The daemon also uses
`ipfs-urls.delete-this-file-2-STOP-AUTOMATION` for operational control.
Treat both as control files; do not delete or rename them accidentally.

### 6.2 Scheduler

The daemon checks scheduled tasks at intervals including every minute,
every five minutes, every fifteen minutes, hourly and daily at midnight.
Depending on the job, these intervals cover import preparation,
playlists, video jobs, camera/media jobs, storage management, file
sorting, MP4 concatenation, snapshot imports, exports, mirroring,
retries, DuckDNS, music recognition, Friends synchronization,
archive/backup jobs, updates and website resources. A scheduled check
does not mean that every job performs work each time; input files and
enabled settings are usually required.

### 6.3 Run a single job

``` bash
ripfsd.sh job <function_name>
```

Use only function names that exist in the installed script. This is
useful for diagnostics and maintenance.

## 7. Media import and YouTube

### 7.1 General importing

Place files in the designated input directories. When automation is
enabled, the daemon prepares and processes them. The temporary working
area is `../music/.import/`; interrupted or failed operations are saved
or queued for retry in `../music/import-failed/`.

### 7.2 MP3 workflow

-   `mp3-in/`: input files
-   `mp3-out/`: recognized and sorted tracks
-   `mp3-unknown/`: unrecognized tracks

Review unrecognized files before deleting them.

### 7.3 YouTube

Search terms are read from the designated search lists in the data area.
Downloads are processed with delays. Result counts and delays are
controlled by the YouTube settings in `ripfs.conf`.

Update yt-dlp manually:

``` bash
ripfsd.sh ytdlp-update
```

If downloads fail, check the installed version, JavaScript runtime,
network access, search list and logs. An empty `ytPlayerClient` lets
yt-dlp select a client automatically.

### 7.4 CD, DVD and camera

Optical importing requires a compatible drive and enabled settings.
Camera monitoring requires `motion`. Camera recordings are collected in
`CAM/` and can be processed when automatic camera importing is enabled.

## 8. Music and audio

### 8.1 Random playback

Playback uses `mpg123`. Typical settings are:

``` text
playRandomMusic:1
fillRandomList:1
```

The daemon looks for a valid `audio.m3u` playlist in `randomPlay/`. If
no playlist is available, the playback loop waits and checks again
later.

### 8.2 Volume control

``` bash
ripfsd.sh volume
ripfsd.sh volume show
ripfsd.sh volume 60
ripfsd.sh volume +5
ripfsd.sh volume -10
```

Values are limited to 0--100 percent. If `mixerControl` is set, the ALSA
mixer is used and changes take effect immediately. Without mixer
configuration, `audioVolume` is changed for mpg123; digital volume takes
effect from the next track.

### 8.3 Audio detection and testing

``` bash
ripfsd.sh audio-autoconf
ripfsd.sh audio-test
```

`audio-autoconf` searches for a working output-module/device combination
and writes detected values to `ripfs.conf`. `audio-test` lists sound
cards, devices, occupied resources and player modules, and tests
detected ALSA devices. `alsa-utils` is required for mixer control. Check
user group membership if audio permissions are missing.

## 9. Video processing

### 9.1 Concatenate MP4 files

``` bash
ripfsd.sh mergemp4
ripfsd.sh mergemp4 video1.mp4 video2.mp4
ripfsd.sh mergemp4 video1.mp4 video2.mp4 result.mp4
```

Without file arguments, MP4 files in the current directory are
processed. The default output is `output.mp4`. Supported options include
`--copy` (copy streams where possible), `--encode` (re-encode),
`--width N`, `--height N` and `--fps N`.

### 9.2 Monochrome conversion

``` bash
ripfsd.sh monochrome
```

This processes MP4 files in the current directory. After successful
processing, the original and monochrome versions are distinguished by
`-color` and `-monochrome` suffixes.

### 9.3 Tool directories

The `tools/` directory contains conversion and processing workspaces,
including 3D, H.265, MP4-to-JPG and 10-second slices.

MP4 files placed in `tools/mp4-to-jpg/` are converted into still images:
the current code creates one JPG every ten seconds in a subdirectory
named after the video. Older MP4 inputs placed in `tools/10s-slices/`
are split into 10-second segments with ffmpeg. Failed inputs are
retained.

## 10. IPFS archive, website and recovery

### 10.1 CID lists

The lists associate an IPFS CID with the original local path. Their line
format is:

``` text
<CID>;<Path>
```

A CID identifies content in IPFS. The local list is used to restore the
original directory structure.

### 10.2 Add import data to IPFS

``` bash
ripfsd.sh move
```

This processes the designated `.import` area, adds files to IPFS and
creates lists and website data. Successful processing may modify or
remove source data. Back up input data first.

### 10.3 Restore data

From the directory containing the relevant `ipfs-urls.txt` list:

``` bash
ripfsd.sh rebuild
```

The daemon downloads referenced content from IPFS and restores the
directory structure. Existing files should not be overwritten.

### 10.4 Gateway

The local gateway port in the current script is 8080:

``` text
http://localhost:8080
```

With `gatewayLAN:0`, the gateway binds to localhost. With
`gatewayLAN:1`, it binds to all IPv4 interfaces. If exposed on a LAN,
restrict access to trusted networks.

## 11. Friends and data exchange

The Friends list is stored at `../music/friends/friends.txt`. Individual
Friends data is stored under `../music/friends/archive/`; combined data
is under `../music/friends/global/`.

Exchange behavior depends on `shareFriends`, `shareData`,
`dailySyncFriends`, `handleFriendsData` and `maxFriendBytes`. Check
which content will be included before sharing personal files. A `group`
value can derive a non-obvious subdirectory key; the derived key is
stored in the configuration as `key`.

## 12. Website mirroring and DuckDNS

### 12.1 Mirror a website

``` bash
ripfsd.sh web2ipfs example.com
ripfsd.sh web2ipfs example.com --silent
ripfsd.sh web2ipfs example.com --mirror
```

If no protocol is specified, the program tries HTTPS and then HTTP.
`--silent` reduces visible wget output; details are written to the
mirroring log. `--mirror` publishes the generated CID under this node's
IPNS name and updates designated local status files.

Limits are controlled by `mirrorLevel`, `mirrorMaxGB` and
`mirrorMaxHours`. Empty values use source defaults; `0` means unlimited
according to the source comment. Unlimited mirroring can consume
substantial storage and bandwidth.

Automatic mirroring through `mirrorURL` has operating conditions:
automation must be off and `restartEngine` must be `0` or empty. Do not
configure unconfirmed keys.

### 12.2 DuckDNS

DuckDNS is used when both `duckdnsToken` and `duckdnsDomain` are
configured. Enter domains without `.duckdns.org`; multiple domains can
be comma-separated according to the source comment. Updates are
scheduled every fifteen minutes.

## 13. Commands

  -----------------------------------------------------------------------------------------------
  Command                                                     Function
  ----------------------------------------------------------- -----------------------------------
  `ripfsd.sh`                                                 Start the daemon

  `ripfsd.sh version`                                         Show local version

  `ripfsd.sh volume [0-100\|+N\|-N\|show]`                    Show or change volume

  `ripfsd.sh audio-autoconf`                                  Detect working audio settings

  `ripfsd.sh audio-test`                                      Diagnose audio devices

  `ripfsd.sh web2ipfs <URL\|Domain> [--silent] [--mirror]`    Mirror a website

  `ripfsd.sh mergemp4 [files...]`                             Concatenate MP4 files

  `ripfsd.sh monochrome`                                      Convert MP4 files to monochrome

  `ripfsd.sh symbolizer <source> <target> [mode] [timeout]`   Synchronize or link files

  `ripfsd.sh cid <file>`                                      Calculate a CID without regular
                                                              importing

  `ripfsd.sh migrate-urls`                                    Normalize existing URL lists

  `ripfsd.sh rebuild`                                         Restore content from a CID list

  `ripfsd.sh move`                                            Store import data in IPFS and
                                                              create website data

  `ripfsd.sh update`                                          Run an update check

  `ripfsd.sh ytdlp-update`                                    Update yt-dlp and, if needed, Deno

  `ripfsd.sh job <function_name>`                             Run one job for testing
  -----------------------------------------------------------------------------------------------

### 13.1 Symbolizer modes

General syntax:

``` bash
ripfsd.sh symbolizer <source> <target> [mode] [timeout]
```

  Mode          Meaning
  ------------- ------------------------------------------
  `rsync`       Transfer files from source to target
  `archive`     Move files and link the source
  `snap`        Make target match source
  `rebuild`     Recreate symbolic links
  `safe`        Select a working mode automatically
  `blackhole`   Move files and remove links
  `justLink`    Link to existing target files
  `alternate`   Choose a mode depending on storage usage

The default timeout is 3600 seconds according to the README. Modes such
as `archive`, `snap` and `blackhole` can modify source data. Verify both
paths and make a backup first.

### 13.2 Calculate a CID

``` bash
ripfsd.sh cid video.mp4
```

The command uses `ipfs add --only-hash` or the corresponding current
invocation. It calculates a CID without adding the file to the local
IPFS store in the usual way.

## 14. Logs and diagnostics

Logs are stored under `../music/logs/`.

  Log file               Contents
  ---------------------- --------------------------
  `ripfsd-boot.log`      Startup messages
  `music.log`            Music playback
  `import_stage1.log`    Import preparation
  `import_run.log`       Import processing
  `mirror_wget.log`      Website retrieval
  `audio_autoconf.log`   Audio auto-configuration
  `duckdns.log`          DuckDNS updates

Show recent messages:

``` bash
tail -n 50 ../music/logs/ripfsd-boot.log
```

Follow a log:

``` bash
tail -f ../music/logs/music.log
```

Initial checks:

``` bash
ripfsd.sh version
pgrep -af ripfsd.sh
df -h
```

## 15. Troubleshooting

### 15.1 Daemon will not start

Possible causes include a non-executable file, wrong installation path,
insufficient permissions or an already-running instance.

``` bash
chmod +x ripfsd.sh
ripfsd.sh version
pgrep -af ripfsd.sh
```

### 15.2 Configuration is missing or ignored

``` bash
ls -l ../music/ripfs.conf
cat ../music/ripfs.conf
```

Check spelling, duplicate entries and whether you edited the
configuration used by the running daemon.

### 15.3 Import is stuck

``` bash
ls -lah ../music/.import/
ls -l ../music/ipfs-urls-import-searchlist.txt
tail -n 100 ../music/logs/import_run.log
```

Check `import-failed/`, IPFS connectivity, free storage and required
programs.

### 15.4 YouTube downloads fail

``` bash
yt-dlp --version
ripfsd.sh ytdlp-update
```

Check network access, yt-dlp version, JavaScript runtime, search list
and delays. Try clearing `ytPlayerClient` to let yt-dlp choose
automatically.

### 15.5 Music does not play

``` bash
mpg123 --version
ripfsd.sh audio-test
ripfsd.sh audio-autoconf
ripfsd.sh volume show
```

Check the playlist, audio device and user permissions.

### 15.6 Video processing fails

``` bash
ffmpeg -version
ffprobe -version
```

Test the input separately, check free storage and try re-encoding if the
MP4 streams are incompatible.

### 15.7 Storage is running low

``` bash
df -h
du -sh ../music/
```

Review `maxSpace`, backups, temporary files and IPFS storage. Do not
remove files or pins until you know their purpose.

### 15.8 Friends data is not synchronized

``` bash
cat ../music/friends/friends.txt
```

Check `shareFriends`, `shareData`, `dailySyncFriends`,
`handleFriendsData` and `maxFriendBytes`.

### 15.9 Mirroring fails

``` bash
tail -n 100 ../music/logs/mirror_wget.log
```

Check the URL, network, IPFS, mirroring limits and runtime. The current
daemon source documents `mirrorURL`.

### 15.10 Updates fail

``` bash
ripfsd.sh version
ripfsd.sh update
```

Check `updateInterval`, `updateRepo`, `updateBranch` and `updateFile`.
GitHub must be reachable and the configured file must exist.

## 16. Security and best practices

1.  Back up data before updates and directory migrations.
2.  Use `worldWritable:1` only when broad write permissions are
    necessary.
3.  Enable `gatewayLAN:1` only on trusted local networks.
4.  Never publish DuckDNS tokens or GitHub credentials. The source
    comment specifies that the GitHub token file belongs under
    `../music`, separately from the user configuration area, with
    restrictive permissions.
5.  Avoid unlimited mirroring unless you understand the storage and
    bandwidth impact.
6.  Verify source and target before using `move`, `rebuild` or
    Symbolizer modes that modify files.
7.  Check exactly which content will be shared through Friends.
8.  Review logs regularly and isolate the affected function when
    troubleshooting.

------------------------------------------------------------------------

## Version and source note

This manual is based on the ToolIPFS project source for version
**1.12.28**.

-   Project: https://github.com/rennschnecke123/toolipfs
-   Daemon:
    https://github.com/rennschnecke123/toolipfs/blob/main/ripfsd.sh
-   README:
    https://github.com/rennschnecke123/toolipfs/blob/main/README.md

Where the existing README and the current daemon comment block differ,
this manual follows the daemon comment block. One known example is
`mirrorURL` (documented by the daemon) versus `mirrorIPNS` (mentioned in
the README).
