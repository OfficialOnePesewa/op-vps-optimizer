# 🚀 OP VPS Optimizer · Streaming Edition v2.5.0

BBR congestion control and TCP/UDP tuning for smooth streaming, fast page loads, quick downloads, and stable connections on weak mobile networks. Detects your VPS provider, OS and version. Works on Debian and Ubuntu.

## 📥 Install (one line)

```bash
curl -fsSL https://raw.githubusercontent.com/OfficialOnePesewa/op-vps-optimizer/main/install.sh | sudo bash
```

## 🎛️ Commands

- `sudo op-optimize`: apply the optimization
- `sudo op-status`: show provider, OS, tuning, watchdog and protected ports
- `sudo op-speedtest`: measure download and upload speed
- `sudo op-rollback`: undo everything

## 🛡️ Watchdog

A systemd timer checks the tuning every 5 minutes and re-applies anything that drifted. Log: `/var/log/op-optimizer.log`

## 📝 Notes

- BBRv3 needs a kernel that ships it (for example XanMod). Stock kernels use BBR.
- Does not reboot the VPS. Does not touch ZIVPN, UDP Custom, BadVPN (7100/7200/7300), 3x-ui or Trojan.
- Backups are saved in `/var/backups/op-vps-optimizer/`.
- Weak mobile signal on the customer's phone can't be fixed by the server. The optimizer only reduces server-side stalls.

## 👤 Author

**OfficialOnePesewa** · Telegram: [@OfficialOnePesewa](https://t.me/OfficialOnePesewa)
OP Data Solutions
