#!/usr/bin/env bash
# ⚡ scripts/optimize.sh - apply tuning and install the watchdog (v2.5.1)
# Author: OfficialOnePesewa · Telegram: @OfficialOnePesewa
# Does NOT touch ZIVPN, UDP Custom, BadVPN (7100/7200/7300), 3x-ui or Trojan.
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
. "$ROOT_DIR/lib/detect.sh"

CONF_SRC="$ROOT_DIR/config/99-op-optimizer.conf"
SYSCTL_FILE="/etc/sysctl.d/99-op-optimizer.conf"
TUNE_BIN="/usr/local/sbin/op-optimizer-qdisc"
TUNE_UNIT="/etc/systemd/system/op-optimizer-qdisc.service"
WD_SVC="/etc/systemd/system/op-optimizer-watchdog.service"
WD_TIMER="/etc/systemd/system/op-optimizer-watchdog.timer"
BACKUP_ROOT="/var/backups/op-vps-optimizer"
BK="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"

[ "$(id -u)" -eq 0 ] || { echo "❌ Run as root (sudo)."; exit 1; }
[ -f "$CONF_SRC" ] || { echo "❌ Missing $CONF_SRC"; exit 1; }

op_banner
echo
echo "📋 Detected system:"
op_show_system
echo

echo "🔍 Checking kernel and BBR..."
modprobe tcp_bbr 2>/dev/null || true
AVAIL="$(sysctl -n net.ipv4.tcp_available_congestion_control 2>/dev/null)"
if ! echo " $AVAIL " | grep -q " bbr "; then
  echo "❌ BBR is not available in kernel $KERNEL."
  echo "   Install a kernel with BBR (XanMod gives BBRv3) and run again."
  exit 1
fi
case "$KERNEL" in
  *xanmod*) echo "🚀 XanMod kernel detected: BBRv3 build." ;;
  *)        echo "ℹ️  Stock kernel: using BBR (usually BBRv1). BBRv3 needs a kernel that ships it." ;;
esac

if ! command -v ethtool >/dev/null 2>&1; then
  echo "📦 Installing ethtool for NIC tuning..."
  apt-get install -y -qq ethtool >/dev/null 2>&1 || true
fi

echo "💾 Backing up current settings to $BK ..."
mkdir -p "$BK"
sysctl -a 2>/dev/null | grep -E '^(net\.|fs\.|vm\.swappiness)' > "$BK/sysctl-before.txt"
ip route show default > "$BK/default-route-before.txt" 2>/dev/null
[ -f "$SYSCTL_FILE" ] && cp -a "$SYSCTL_FILE" "$BK/"
cp -a /etc/sysctl.conf "$BK/" 2>/dev/null
ln -sfn "$BK" "$BACKUP_ROOT/latest"

echo "⚡ Applying kernel tuning..."
install -m 644 "$CONF_SRC" "$SYSCTL_FILE"
if sysctl -p "$SYSCTL_FILE" > "$BK/sysctl-apply.log" 2>&1; then
  echo "   ✅ Kernel settings applied"
else
  echo "   ⚠️  Some keys are not supported by this kernel and were skipped."
  echo "      Details: $BK/sysctl-apply.log"
fi

echo "🌐 Writing network interface and route tuning..."
cat > "$TUNE_BIN" <<'EOF'
#!/bin/sh
# Applies fq queue, NIC tuning and a larger initial window on the default route.
# Safe to run repeatedly. Used at boot and by the watchdog.
DEF=$(ip route show default 2>/dev/null | head -n1)
IF=$(echo "$DEF" | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')
[ -n "$IF" ] || exit 0

tc qdisc replace dev "$IF" root fq 2>/dev/null
ip link set dev "$IF" txqueuelen 10000 2>/dev/null
ethtool -G "$IF" rx 4096 tx 4096 >/dev/null 2>&1 || true
ethtool -K "$IF" gro on gso on tso on >/dev/null 2>&1 || true

# Larger initial window: faster first data on slow or lossy mobile links
ROUTE=$(echo "$DEF" | sed 's/ initcwnd [0-9]*//; s/ initrwnd [0-9]*//')
[ -n "$ROUTE" ] && ip route replace $ROUTE initcwnd 30 initrwnd 30 2>/dev/null || true
exit 0
EOF
chmod +x "$TUNE_BIN"
"$TUNE_BIN"

echo "🔁 Making network tuning persist across reboots..."
cat > "$TUNE_UNIT" <<'EOF'
[Unit]
Description=OP VPS Optimizer: queue, NIC and route tuning
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/op-optimizer-qdisc
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

echo "🛡️  Installing watchdog (checks every 5 minutes)..."
cat > "$WD_SVC" <<EOF
[Unit]
Description=OP VPS Optimizer watchdog

[Service]
Type=oneshot
ExecStart=$ROOT_DIR/scripts/watchdog.sh
EOF
cat > "$WD_TIMER" <<'EOF'
[Unit]
Description=Run OP VPS Optimizer watchdog every 5 minutes

[Timer]
OnBootSec=2min
OnUnitActiveSec=5min
Unit=op-optimizer-watchdog.service

[Install]
WantedBy=timers.target
EOF

systemctl daemon-reload
systemctl enable --now op-optimizer-qdisc.service >/dev/null 2>&1
systemctl enable --now op-optimizer-watchdog.timer >/dev/null 2>&1

echo
echo "🎉 Optimization applied."
echo "   🚦 Congestion control : $(sysctl -n net.ipv4.tcp_congestion_control)"
echo "   📦 Default qdisc      : $(sysctl -n net.core.default_qdisc)"
echo "   🎬 Streaming tuning   : enabled (paced output, thin-stream handling)"
echo "   📱 Mobile resilience  : enabled (loss recovery, NAT keepalive, MTU black-hole detection)"
echo "   🛡️  Watchdog           : every 5 minutes (log: /var/log/op-optimizer.log)"
echo "   📊 Test real speed    : sudo op-speedtest"
exit 0
