

#!/bin/bash
# ToolIPFS Alexa - finale Integration
# Linux Mint / Ubuntu
# Installation als normaler Benutzer

set -euo pipefail

BASE="$HOME/.local/share/toolipfs-alexa"
SYSTEMD="$HOME/.config/systemd/user"
VENV="$BASE/venv"
MUSIC="$HOME/.ipfs/music"

echo "=== ToolIPFS Alexa Integration ==="

if [ ! -x /bin/ripfsd.sh ]; then
    echo "FEHLER: /bin/ripfsd.sh fehlt!"
    exit 1
fi

sudo apt-get update
sudo apt-get install -y python3 python3-venv mpg123 rsync motion

mkdir -p "$BASE" "$SYSTEMD" "$MUSIC"

python3 -m venv "$VENV"
"$VENV/bin/pip" install --upgrade pip fauxmo

# ------------------------------------------------
# ToolIPFS Daemon
# ------------------------------------------------

cat > "$SYSTEMD/toolipfs.service" <<'EOF'
[Unit]
Description=ToolIPFS Daemon
After=network.target

[Service]
Type=simple
ExecStart=/bin/ripfsd.sh daemon
KillSignal=SIGTERM
TimeoutStopSec=45
Restart=on-failure

[Install]
WantedBy=default.target
EOF

# ------------------------------------------------
# Kamera
# ------------------------------------------------

cat > "$SYSTEMD/toolipfs-camera.service" <<'EOF'
[Unit]
Description=ToolIPFS Kamera

[Service]
Type=simple
ExecStart=/usr/bin/motion -n
Restart=on-failure

[Install]
WantedBy=default.target
EOF

# ------------------------------------------------
# Zentrale Steuerung
# ------------------------------------------------

cat > "$BASE/control.py" <<'PYTHON'
#!/usr/bin/env python3

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import subprocess
import datetime
import json
import os
import fcntl

HOME = Path.home()
MUSIC = HOME / ".ipfs/music"
CONF = MUSIC / "ripfs.conf"
REPORT = HOME / "toolipfs-status.txt"
BACKUP_LOG = HOME / "toolipfs-backup.log"
LOCK = HOME / ".toolipfs-backup.lock"

def systemctl(action, service):
    return subprocess.run(
        ["systemctl", "--user", action, service],
        capture_output=True, text=True, timeout=60
    )

def config_value(key):
    if not CONF.exists():
        return ""
    for line in CONF.read_text(errors="replace").splitlines():
        if line.strip().startswith(key + ":"):
            return line.split(":", 1)[1].strip()
    return ""

def set_config(key, value):
    MUSIC.mkdir(parents=True, exist_ok=True)
    lines = CONF.read_text().splitlines() if CONF.exists() else []
    result = []
    found = False

    for line in lines:
        if line.strip().startswith(key + ":"):
            result.append(f"{key}:{value}")
            found = True
        else:
            result.append(line)

    if not found:
        result.append(f"{key}:{value}")

    tmp = CONF.with_suffix(".tmp")
    tmp.write_text("\n".join(result) + "\n")
    os.replace(tmp, CONF)

def music_on():
    # ToolIPFS starten, falls der Daemon noch nicht läuft
    result = systemctl("start", "toolipfs.service")
    if result.returncode:
        raise RuntimeError(result.stderr or "ToolIPFS konnte nicht starten")

    # Auf die vom Daemon angelegte Konfiguration warten
    import time
    for _ in range(30):
        if CONF.exists():
            break
        time.sleep(1)

    if not CONF.exists():
        raise RuntimeError("ToolIPFS-Konfiguration fehlt")

    if config_value("fillRandomList") == "0":
        raise RuntimeError(
            "fillRandomList ist deaktiviert. "
            "Bitte in ripfs.conf auf 1 setzen."
        )

    set_config("playRandomMusic", "1")
    return "ToolIPFS Musik eingeschaltet"

def music_off():
    if CONF.exists():
        set_config("playRandomMusic", "0")

    if config_value("playerSudo") == "1":
        result = subprocess.run(
            ["sudo", "-n", "pkill", "-x", "mpg123"],
            capture_output=True, text=True
        )
    else:
        result = subprocess.run(
            ["pkill", "-x", "mpg123"],
            capture_output=True, text=True
        )

    if result.returncode not in (0, 1):
        raise RuntimeError(
            result.stderr or "mpg123 konnte nicht gestoppt werden"
        )

    return "ToolIPFS Musik ausgeschaltet"

def find_usb():
    result = subprocess.run(
        ["lsblk", "-J", "-o",
         "PATH,RM,TRAN,MOUNTPOINTS,TYPE"],
        capture_output=True, text=True, check=True
    )

    data = json.loads(result.stdout)
    candidates = []

    def walk(devices, parent_usb=False):
        for device in devices:
            usb = (
                parent_usb
                or str(device.get("RM")) == "1"
                or device.get("TRAN") == "usb"
            )

            if usb and device.get("TYPE") == "part":
                mounts = device.get("mountpoints") or []
                if isinstance(mounts, str):
                    mounts = [mounts]

                for mount in mounts:
                    if mount and os.path.ismount(mount):
                        candidates.append(
                            (device.get("path"), mount)
                        )

            walk(device.get("children") or [], usb)

    walk(data.get("blockdevices") or [])

    # Mehrdeutige Ziele nicht automatisch auswählen
    unique = list(dict.fromkeys(candidates))

    if len(unique) == 0:
        raise RuntimeError("Kein eingehängter USB-Stick gefunden")

    if len(unique) > 1:
        raise RuntimeError(
            "Mehrere USB-Partitionen eingehängt. "
            "Bitte nur den gewünschten Backup-Stick angeschlossen lassen."
        )

    return unique[0]

def backup():
    source = MUSIC / "data-archive-online"

    if not source.is_dir():
        raise RuntimeError(
            f"Backup-Quelle fehlt: {source}"
        )

    device, mount = find_usb()

    if not os.access(mount, os.W_OK):
        raise RuntimeError("USB-Stick ist nicht beschreibbar")

    destination = Path(mount) / "data-archive-online"
    destination.mkdir(parents=True, exist_ok=True)

    # Backup-Lock gegen parallele Aufrufe
    with open(LOCK, "w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise RuntimeError("Backup läuft bereits")

        with open(BACKUP_LOG, "a") as log:
            log.write(
                f"\n--- Backup {datetime.datetime.now()} ---\n"
            )
            log.write(f"USB: {device}\n")
            log.write(f"Ziel: {destination}\n")

            result = subprocess.run(
                [
                    "rsync", "-a",
                    "--human-readable",
                    "--stats",
                    "--",
                    str(source) + "/",
                    str(destination) + "/"
                ],
                stdout=log,
                stderr=subprocess.STDOUT,
                text=True
            )

            if result.returncode:
                raise RuntimeError(
                    f"rsync fehlgeschlagen: {result.returncode}. "
                    f"Siehe {BACKUP_LOG}"
                )

    return f"Backup erfolgreich auf {device}"

def status_report():
    services = [
        "toolipfs.service",
        "toolipfs-control.service",
        "toolipfs-alexa.service",
        "toolipfs-camera.service"
    ]

    lines = [
        "TOOLIPFS STATUSBERICHT",
        str(datetime.datetime.now()),
        "",
        f"Musik: playRandomMusic={config_value('playRandomMusic')}",
        f"mpg123: {subprocess.run(['pgrep','-x','mpg123'],capture_output=True).returncode == 0}",
        ""
    ]

    for service in services:
        result = systemctl("is-active", service)
        lines.append(
            f"{service}: {result.stdout.strip() or 'inactive'}"
        )

    try:
        device, mount = find_usb()
        lines.append(f"USB: {device} -> {mount}")
    except Exception as error:
        lines.append(f"USB: {error}")

    REPORT.write_text("\n".join(lines) + "\n")
    return f"Statusbericht erstellt: {REPORT}"

def camera(action):
    result = systemctl(action, "toolipfs-camera.service")
    if result.returncode:
        raise RuntimeError(result.stderr or "Kamera-Fehler")
    return f"Kamera: {action}"

def toolipfs(action):
    result = systemctl(action, "toolipfs.service")
    if result.returncode:
        raise RuntimeError(result.stderr or "ToolIPFS-Fehler")
    return f"ToolIPFS: {action}"

class Handler(BaseHTTPRequestHandler):

    def do_GET(self):
        actions = {
            "/ipfs/on": lambda: toolipfs("start"),
            "/ipfs/off": lambda: toolipfs("stop"),

            "/music/on": music_on,
            "/music/off": music_off,

            "/camera/on": lambda: camera("start"),
            "/camera/off": lambda: camera("stop"),

            "/backup/on": backup,
            "/backup/off": lambda: "Backup-Schalter zurückgesetzt",

            "/status/on": status_report,
            "/status/off": lambda: "Status-Schalter zurückgesetzt"
        }

        try:
            if self.path not in actions:
                raise ValueError("Unbekannter Befehl")

            message = actions[self.path]()
            self.reply(200, str(message))

        except Exception as error:
            self.reply(500, "FEHLER: " + str(error))

    def reply(self, code, message):
        data = message.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass

ThreadingHTTPServer(
    ("127.0.0.1", 8765), Handler
).serve_forever()
PYTHON

# ------------------------------------------------
# Fauxmo / Alexa
# ------------------------------------------------

python3 - "$BASE/config.json" <<'PYTHON'
import json
import sys

names = [
    ("ToolIPFS", 12340, "ipfs"),
    ("ToolIPFS Musik", 12341, "music"),
    ("ToolIPFS Kamera", 12342, "camera"),
    ("ToolIPFS Backup", 12343, "backup"),
    ("ToolIPFS Status", 12344, "status")
]

devices = []

for name, port, endpoint in names:
    devices.append({
        "name": name,
        "port": port,
        "on_cmd": f"http://127.0.0.1:8765/{endpoint}/on",
        "off_cmd": f"http://127.0.0.1:8765/{endpoint}/off",
        "method": "GET",
        "use_fake_state": True
    })

config = {
    "FAUXMO": {"ip_address": "auto"},
    "PLUGINS": {
        "SimpleHTTPPlugin": {"DEVICES": devices}
    }
}

with open(sys.argv[1], "w") as f:
    json.dump(config, f, indent=2)
PYTHON

chmod 600 "$BASE/config.json"

# ------------------------------------------------
# Steuerdienste
# ------------------------------------------------

cat > "$SYSTEMD/toolipfs-control.service" <<EOF
[Unit]
Description=ToolIPFS Control Center

[Service]
Type=simple
ExecStart=$VENV/bin/python $BASE/control.py
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
EOF

cat > "$SYSTEMD/toolipfs-alexa.service" <<EOF
[Unit]
Description=ToolIPFS Alexa Interface
After=toolipfs-control.service

[Service]
Type=simple
WorkingDirectory=$BASE
ExecStart=$VENV/bin/fauxmo -c $BASE/config.json -vv
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
EOF

sudo loginctl enable-linger "$USER"

systemctl --user daemon-reload
systemctl --user enable toolipfs.service
systemctl --user enable toolipfs-camera.service
systemctl --user enable --now toolipfs-control.service
systemctl --user enable --now toolipfs-alexa.service

echo
echo "=================================="
echo " ToolIPFS Alexa fertig eingerichtet"
echo "=================================="
echo
echo "5 Alexa Geräte vorbereitet."
echo "ToolIPFS wird erst auf Sprachbefehl gestartet."
echo
echo "Alexa nach neuen Geräten suchen lassen."
