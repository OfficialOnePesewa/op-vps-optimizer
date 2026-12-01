#!/usr/bin/env bash
# 🛡️ scripts/watchdog.sh - keeps the tuning active (runs every 5 min via systemd)
# Author: OfficialOnePesewa · Telegram: @OfficialOnePesewa
set -u

LOG="/var/log/op-optimizer.log"
SYSCTL_FILE="/etc/sysctl.d/99-op-optimizer.conf"
TUNE_BIN="/usr/local/sbin/op-optimizer-qdisc"

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }

# Keep the log small (reset above 1 MB)
if [ -f "$LOG" ] && [ "$(stat -c%s "$LOG" 2>/dev/null || echo 0)" -gt 1048576 ]; then
  : > "$LOG"
fi

[ -f "$SYSCTL_FILE" ] || { log "config missing, watchdog idle"; exit 0; }

# 1) Congestion control and key sysctls
CC_NOW="$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)"
if [ "$CC_NOW" != "bbr" ]; then
  log "congestion control drifted to '$CC_NOW', re-applying"
  sysctl -p "$SYSCTL_FILE" >/dev/null 2>&1
fi

# 2) Queue discipline and initial window on the default route
DEF="$(ip route show default 2>/dev/null | head -n1)"
IF="$(echo "$DEF" | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')"
if [ -n "$IF" ] && ! tc qdisc show dev "$IF" root 2>/dev/null | grep -q ' fq '; then
  log "fq queue missing on $IF, re-applying"
  "$TUNE_BIN"
fi
if [ -n "$DEF" ] && ! echo "$DEF" | grep -q 'initcwnd'; then
  log "initial window missing on default route, re-applying"
  "$TUNE_BIN"
fi

exit 0
