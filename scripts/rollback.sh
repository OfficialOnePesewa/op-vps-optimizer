#!/usr/bin/env bash
# ↩️ scripts/rollback.sh - undo OP VPS Optimizer changes (v2.5.1)
# Author: OfficialOnePesewa · Telegram: @OfficialOnePesewa
ROOT_DIR="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
. "$ROOT_DIR/lib/detect.sh"

[ "$(id -u)" -eq 0 ] || { echo "❌ Run as root (sudo)."; exit 1; }

BACKUP_ROOT="/var/backups/op-vps-optimizer"
BK="$(readlink -f "$BACKUP_ROOT/latest" 2>/dev/null || true)"
SYSCTL_FILE="/etc/sysctl.d/99-op-optimizer.conf"
TUNE_BIN="/usr/local/sbin/op-optimizer-qdisc"
TUNE_UNIT="/etc/systemd/system/op-optimizer-qdisc.service"
WD_SVC="/etc/systemd/system/op-optimizer-watchdog.service"
WD_TIMER="/etc/systemd/system/op-optimizer-watchdog.timer"

op_banner
echo
echo "↩️  Rolling back OP VPS Optimizer..."

systemctl disable --now op-optimizer-watchdog.timer >/dev/null 2>&1
systemctl disable --now op-optimizer-qdisc.service >/dev/null 2>&1
rm -f "$WD_TIMER" "$WD_SVC" "$TUNE_UNIT" "$TUNE_BIN" "$SYSCTL_FILE"
systemctl daemon-reload

if [ -n "$BK" ] && [ -f "$BK/sysctl-before.txt" ]; then
  echo "♻️  Restoring previous values from $BK ..."
  while IFS= read -r line; do
    sysctl -w "$(echo "$line" | sed 's/ *= */=/')" >/dev/null 2>&1
  done < "$BK/sysctl-before.txt"
else
  echo "⚠️  No backup found. Setting congestion control back to cubic."
  sysctl -w net.ipv4.tcp_congestion_control=cubic >/dev/null 2>&1
fi

IF="$(ip route show default 2>/dev/null | head -n1 | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')"
[ -n "$IF" ] && tc qdisc replace dev "$IF" root fq_codel 2>/dev/null

echo "✅ Rollback complete. Network settings are back to their previous values."
echo "👤 $OP_AUTHOR · $OP_TELEGRAM"
