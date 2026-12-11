
#!/bin/bash
# ToolIPFS Alexa Installation
# Linux Mint / Ubuntu
# Ausführung als normaler Benutzer, nicht als root

set -e

RIPFS="/bin/ripfsd.sh"
BASE="$HOME/.local/share/toolipfs-alexa"
BIN="$HOME/.local/bin"
VENV="$BASE/venv"
SYSTEMD="$HOME/.config/systemd/user"

echo "=================================="
echo " ToolIPFS Alexa Installation"
echo "=================================="

if [ ! -x "$RIPFS" ]; then
    echo "FEHLER: $RIPFS fehlt oder ist nicht ausführbar."
    exit 1
fi

mkdir -p "$BASE" "$BIN" "$SYSTEMD"

# Python Umgebung
sudo apt-get update
sudo apt-get install -y python3 python3-venv

python3 -m venv "$VENV"
"$VENV/bin/pip" install --upgrade pip
"$VENV/bin/pip" install fauxmo

# HTTP Steuerdienst
cat > "$BASE/control.py" <<'PYTHON'
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import subprocess

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        actions = {
            "/on": ["start", "ToolIPFS gestartet"],
            "/off": ["stop", "ToolIPFS gestoppt"]
        }

        if self.path == "/state":
            result = subprocess.run(
                ["systemctl", "--user", "is-active",
                 "toolipfs.service"],
                capture_output=True, text=True
            )
            state = "active" if result.returncode == 0 else "inactive"
            self.reply(200, state)
            return

        if self.path not in actions:
            self.reply(404, "Unbekannt")
            return

        command, message = actions[self.path]

        result = subprocess.run(
            ["systemctl", "--user", command, "toolipfs.service"],
            capture_output=True, text=True, timeout=30
        )

        if result.returncode == 0:
            self.reply(200, message)
        else:
            self.reply(500, result.stderr or "Fehler")

    def reply(self, status, message):
        data = message.encode()
        self.send_response(status)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass

ThreadingHTTPServer(("127.0.0.1", 8765), Handler).serve_forever()
PYTHON

# Fauxmo Konfiguration
cat > "$BASE/config.json" <<'JSON'
{
  "FAUXMO": {
    "ip_address": "auto"
  },
  "PLUGINS": {
    "SimpleHTTPPlugin": {
      "DEVICES": [
        {
          "name": "ToolIPFS",
          "port": 12340,
          "on_cmd": "http://127.0.0.1:8765/on",
          "off_cmd": "http://127.0.0.1:8765/off",
          "method": "GET",
          "use_fake_state": true,
          "initial_state": "off"
        }
      ]
    }
  }
}
JSON

# ToolIPFS systemd Dienst
cat > "$SYSTEMD/toolipfs.service" <<EOF
[Unit]
Description=ToolIPFS Daemon
After=network.target

[Service]
Type=simple
ExecStart=$RIPFS
KillSignal=SIGTERM
TimeoutStopSec=30
Restart=no

[Install]
WantedBy=default.target
EOF

# HTTP Steuerdienst
cat > "$SYSTEMD/toolipfs-control.service" <<EOF
[Unit]
Description=ToolIPFS Alexa Control

[Service]
Type=simple
ExecStart=$VENV/bin/python $BASE/control.py
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
EOF

# Alexa / Fauxmo Dienst
cat > "$SYSTEMD/toolipfs-alexa.service" <<EOF
[Unit]
Description=ToolIPFS Alexa Interface
After=network.target toolipfs-control.service

[Service]
Type=simple
WorkingDirectory=$BASE
ExecStart=$VENV/bin/fauxmo -c $BASE/config.json -vv
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
EOF

chmod 600 "$BASE/config.json"

# Autostart auch ohne aktive Desktop-Anmeldung
sudo loginctl enable-linger "$USER"

systemctl --user daemon-reload
systemctl --user enable --now toolipfs-control.service
systemctl --user enable --now toolipfs-alexa.service

echo
echo "=================================="
echo " Installation abgeschlossen"
echo "=================================="
echo
echo "Alexa-Gerät: ToolIPFS"
echo
echo "Dienststatus:"
systemctl --user --no-pager status toolipfs-alexa.service
echo
echo "Jetzt Alexa nach neuen Geräten suchen lassen."
