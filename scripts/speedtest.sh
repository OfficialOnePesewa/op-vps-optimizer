#!/usr/bin/env bash
# 🚀 scripts/speedtest.sh - measure this VPS's download and upload speed (v2.5.1)
# Author: OfficialOnePesewa · Telegram: @OfficialOnePesewa
# Uses Cloudflare's speed servers. No extra installs needed.
ROOT_DIR="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
. "$ROOT_DIR/lib/detect.sh"

op_banner
echo
echo "🚀 Speed test (Cloudflare network)"
echo

command -v curl >/dev/null 2>&1 || { echo "❌ curl is required."; exit 1; }

echo "📥 Download test (100 MB)..."
DL="$(curl -fsS -o /dev/null -w '%{speed_download}' --max-time 120 \
      'https://speed.cloudflare.com/__down?bytes=100000000' 2>/dev/null || true)"
if [ -n "$DL" ]; then
  awk -v s="$DL" 'BEGIN { printf "   ✅ Download: %.2f MB/s  (%.1f Mbps)\n", s/1000000, s*8/1000000 }'
else
  echo "   ⚠️  Download test failed. Check outbound HTTPS."
fi

echo "📤 Upload test (25 MB)..."
TMP_UP="$(mktemp)"
head -c 25000000 /dev/urandom > "$TMP_UP" 2>/dev/null
UL="$(curl -fsS -o /dev/null -w '%{speed_upload}' --max-time 120 \
      -X POST --data-binary @"$TMP_UP" \
      'https://speed.cloudflare.com/__up' 2>/dev/null || true)"
rm -f "$TMP_UP"
if [ -n "$UL" ]; then
  awk -v s="$UL" 'BEGIN { printf "   ✅ Upload:   %.2f MB/s  (%.1f Mbps)\n", s/1000000, s*8/1000000 }'
else
  echo "   ⚠️  Upload test failed. Check outbound HTTPS."
fi

echo
echo "👤 $OP_AUTHOR · $OP_TELEGRAM"
