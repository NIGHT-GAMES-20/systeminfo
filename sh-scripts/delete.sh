#!/bin/sh
set -eu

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
    INIT="none"
fi

echo "==> [1/4] Closing running kiosk browser & removing autostarts..."
pkill -f "systeminfo-kiosk-viewer.py" 2>/dev/null || true
rm -f "$HOME/.local/bin/systeminfo-kiosk-viewer.py"
rm -f "$HOME/.config/autostart/systeminfo-kiosk.desktop"
rm -f "$HOME/.config/autostart/kiosk.desktop"
rm -f "$HOME/.config/systeminfo-kiosk.env"
rm -f "$HOME/.local/bin/start-systeminfo-kiosk.sh"
rm -f "$HOME/.local/bin/kill-systeminfo-kiosk.sh"
rm -rf "$HOME/.local/share/systeminfo-kiosk" "$HOME/.cache/systeminfo-kiosk"

echo "==> [2/4] Stopping and removing service ($INIT)..."
for svc in systeminfo systeminfo-relay; do
    case "$INIT" in
        systemd)
            if systemctl list-unit-files | grep -q "^${svc}.service"; then
                $SUDO systemctl stop "$svc" 2>/dev/null || true
                $SUDO systemctl disable "$svc" 2>/dev/null || true
            fi
            ;;
        openrc)
            if [ -e "/etc/init.d/$svc" ]; then
                $SUDO rc-service "$svc" stop 2>/dev/null || true
                $SUDO rc-update del "$svc" default 2>/dev/null || true
            fi
            ;;
    esac
    $SUDO rm -f "/etc/systemd/system/${svc}.service" "/etc/init.d/${svc}" "/var/log/${svc}.log"
done
if [ "$INIT" = "systemd" ]; then
    $SUDO systemctl daemon-reload
fi

echo "==> [3/4] Removing /opt/systeminfo..."
$SUDO rm -rf /opt/systeminfo

echo "==> [4/4] Removing Caddy site config..."
$SUDO rm -f /etc/caddy/conf.d/systeminfo.caddy
case "$INIT" in
    systemd)
        if systemctl is-active --quiet caddy; then
            $SUDO systemctl reload caddy 2>/dev/null || true
        fi
        ;;
    openrc)
        if rc-service caddy status >/dev/null 2>&1; then
            $SUDO rc-service caddy reload 2>/dev/null || true
        fi
        ;;
esac

echo ""
echo "Cleanup complete!"
if command -v lbu >/dev/null 2>&1; then
    echo "Diskless Alpine: run 'lbu commit' to persist this cleanup."
fi
