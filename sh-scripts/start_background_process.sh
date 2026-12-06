#!/bin/sh
set -eu

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
RELEASE_DIR="$PROJECT_DIR/release"
INSTALL_DIR="/opt/systeminfo"
SERVICE_NAME="systeminfo"
CADDY_CONF="/etc/caddy/conf.d/systeminfo.caddy"
HOSTNAME_LOCAL="$(hostname).local"

SKIP_RUST_BUILD=1
SKIP_VUE_BUILD=1

while [ $# -gt 0 ]; do
  case "$1" in
    --build-rust)
      SKIP_RUST_BUILD=""
      shift
      ;;
    --build-vue)
      SKIP_VUE_BUILD=""
      shift
      ;;
    -h|--help)
      echo "Usage: $0 [--build-rust] [--build-vue]"
      exit 0
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

# --- privilege escalation: root, sudo or doas ---
if [ "$(id -u)" -eq 0 ]; then
  SUDO=""
elif command -v sudo >/dev/null 2>&1; then
  SUDO="sudo"
elif command -v doas >/dev/null 2>&1; then
  SUDO="doas"
else
  echo "Error: need root, sudo or doas" >&2
  exit 1
fi

# --- init system: systemd or OpenRC ---
if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  INIT="systemd"
elif command -v rc-service >/dev/null 2>&1; then
  INIT="openrc"
else
  echo "Error: no supported init system found (need systemd or OpenRC)" >&2
  exit 1
fi

svc_start() {
  case "$INIT" in
    systemd) $SUDO systemctl start "$1" ;;
    openrc)  $SUDO rc-service "$1" start ;;
  esac
}
svc_stop() {
  case "$INIT" in
    systemd) $SUDO systemctl stop "$1" ;;
    openrc)  $SUDO rc-service "$1" stop ;;
  esac
}
svc_enable() {
  case "$INIT" in
    systemd) $SUDO systemctl enable "$1" ;;
    openrc)  $SUDO rc-update add "$1" default ;;
  esac
}
svc_reload() {
  case "$INIT" in
    systemd) $SUDO systemctl reload "$1" ;;
    openrc)  $SUDO rc-service "$1" reload || $SUDO rc-service "$1" restart ;;
  esac
}

# True if at least one regular file matches the glob pattern in $1 (leave it unquoted on purpose).
has_match() {
  for _f in $1; do
    [ -f "$_f" ] && return 0
  done
  return 1
}

if [ -z "$SKIP_VUE_BUILD" ]; then
  echo "==> [1/5] Building Vue frontend..."
  (cd "$PROJECT_DIR/frontend" && npm install && npm run build)
else
  echo "==> [1/5] Skipping Vue frontend!!!"
fi

if [ -z "$SKIP_RUST_BUILD" ]; then
  echo "==> [2/5] Building Rust relay (release)..."
  (cd "$PROJECT_DIR/relay" && cargo build --release)
else
  echo "==> [2/5] Skipping Rust relay (release)!!!"
fi

echo "==> [3/5] Installing binaries and static files to $INSTALL_DIR..."
$SUDO mkdir -p "$INSTALL_DIR/www"
svc_stop "$SERVICE_NAME" 2>/dev/null || true

if [ -n "$SKIP_RUST_BUILD" ]; then
  if [ -e "$INSTALL_DIR/relay" ]; then
    echo "==> Relay binary found. Skipping Installing Relay Binary"
  else
    echo "==> Relay binary Not Found. Checking $RELEASE_DIR for Binary"
    if [ -f "$RELEASE_DIR/relay" ]; then
      echo "==> Installing Relay Binary from $RELEASE_DIR"
      $SUDO cp "$RELEASE_DIR/relay" "$INSTALL_DIR/relay"
      $SUDO chmod +x "$INSTALL_DIR/relay"
    else
      echo "Error: $RELEASE_DIR doesnt Exist. Failed to Find Valid Binary for Background Relay" >&2
      exit 1
    fi
  fi
else
  $SUDO cp "$PROJECT_DIR/relay/target/release/relay" "$INSTALL_DIR/relay"
  $SUDO chmod +x "$INSTALL_DIR/relay"
fi

MISSING=""
if [ -n "$SKIP_VUE_BUILD" ]; then
  for pattern in "index.html" "assets/index-*.css" "assets/index-*.js"; do
    if ! has_match "$INSTALL_DIR/www/$pattern"; then
      MISSING=1
      echo "==> Frontend file matching '$pattern' in '$INSTALL_DIR'/www missing."
    fi
  done
  if [ -n "$MISSING" ]; then
    if [ -d "$RELEASE_DIR/frontend" ]; then
      echo "==> Installing Frontend Files from $RELEASE_DIR"
      $SUDO rm -rf "$INSTALL_DIR/www/"*
      $SUDO cp -r "$RELEASE_DIR/frontend/"* "$INSTALL_DIR/www/"
    else
      echo "Error: $RELEASE_DIR doesnt Exist. Failed to Find Valid Frontend Files" >&2
      exit 1
    fi
  fi
else
  $SUDO rm -rf "$INSTALL_DIR/www/"*
  $SUDO cp -r "$PROJECT_DIR/frontend/dist/"* "$INSTALL_DIR/www/"
fi

# The prebuilt relay is linked against glibc. Alpine (musl) needs the gcompat shim to run it;
# a relay built here with --build-rust is native and needs nothing extra.
if command -v apk >/dev/null 2>&1 && [ -n "$SKIP_RUST_BUILD" ]; then
  if [ ! -e /lib64/ld-linux-x86-64.so.2 ] && [ ! -e /lib/ld-linux-x86-64.so.2 ]; then
    echo "==> Alpine detected: installing gcompat so the prebuilt (glibc) relay can run..."
    $SUDO apk add gcompat libgcc
  fi
fi

if command -v caddy >/dev/null 2>&1; then
    echo "caddy is already installed."
else
    echo "caddy is not installed. Installing now..."
    if command -v apt-get >/dev/null 2>&1; then
        $SUDO apt-get update && $SUDO apt-get install -y caddy
    elif command -v apk >/dev/null 2>&1; then
        $SUDO apk add caddy
    else
        echo "Error: no supported package manager (apt-get / apk). Install caddy manually." >&2
        exit 1
    fi
fi

echo "==> [4/5] Ensuring service & global Caddy config exist..."

if [ "$INIT" = "systemd" ]; then
  SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"
else
  SERVICE_FILE="/etc/init.d/${SERVICE_NAME}"
fi

if [ ! -f "$SERVICE_FILE" ]; then
  if [ "$INIT" = "systemd" ]; then
    $SUDO tee "$SERVICE_FILE" > /dev/null << SERVICE_EOF
[Unit]
Description=SystemInfo Hardware Telemetry Relay
After=network.target

[Service]
Type=simple
User=root
ExecStart=${INSTALL_DIR}/relay
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
SERVICE_EOF
    $SUDO systemctl daemon-reload
  else
    $SUDO tee "$SERVICE_FILE" > /dev/null << SERVICE_EOF
#!/sbin/openrc-run

description="SystemInfo Hardware Telemetry Relay"
command="${INSTALL_DIR}/relay"
supervisor="supervise-daemon"
respawn_delay=2
respawn_max=0
output_log="/var/log/${SERVICE_NAME}.log"
error_log="/var/log/${SERVICE_NAME}.log"

depend() {
    need net
}
SERVICE_EOF
    $SUDO chmod +x "$SERVICE_FILE"
  fi
  svc_enable "$SERVICE_NAME"
fi

$SUDO mkdir -p /etc/caddy/conf.d
if ! grep -q "import /etc/caddy/conf.d/\*.caddy" /etc/caddy/Caddyfile 2>/dev/null; then
  if [ -f /etc/caddy/Caddyfile ]; then
    echo "==> Backing up existing /etc/caddy/Caddyfile to /etc/caddy/Caddyfile.bak"
    $SUDO cp /etc/caddy/Caddyfile /etc/caddy/Caddyfile.bak
  fi
  $SUDO tee /etc/caddy/Caddyfile > /dev/null << 'MAIN_CADDY_EOF'
{
    auto_https off
}
:80 {
    import /etc/caddy/conf.d/*.caddy
}
MAIN_CADDY_EOF
fi

$SUDO tee "$CADDY_CONF" > /dev/null << CADDY_EOF
redir /systeminfo /systeminfo/ permanent

handle /systeminfo/api/* {
    reverse_proxy 127.0.0.1:9870
}

handle_path /systeminfo/* {
    root * ${INSTALL_DIR}/www
    file_server
    try_files {path} /index.html
}
CADDY_EOF

$SUDO caddy validate --config /etc/caddy/Caddyfile

# Make sure Caddy runs at boot and is up (no-op if it already is), then pick up the new config.
svc_enable caddy 2>/dev/null || true
svc_start caddy 2>/dev/null || true
svc_reload caddy

echo "==> [5/5] Starting $SERVICE_NAME..."
svc_start "$SERVICE_NAME"

echo "Done! Live at http://localhost/systeminfo/"
echo "If Avahi Is Enabled then also available at http://${HOSTNAME_LOCAL}/systeminfo/"
if command -v lbu >/dev/null 2>&1; then
  echo "Diskless Alpine: run 'lbu include $INSTALL_DIR' (once) and 'lbu commit' so this survives a reboot."
fi
