#!/bin/bash
# Restore WireGuard from a backup on a fresh Ubuntu VPS
# Usage 1: save backup base64 to /root/wg-backup.txt
# Usage 2: bash restore.sh <new_server_public_ip>
set -e

NEW_IP="$1"
if [ -z "$NEW_IP" ]; then
  echo "Usage: bash restore.sh <new_server_public_ip>"
  exit 1
fi
if [ ! -f /root/wg-backup.txt ]; then
  echo "ERROR: /root/wg-backup.txt not found. Save the backup base64 there first."
  exit 1
fi

apt update -y
apt install -y wireguard qrencode

base64 -d /root/wg-backup.txt > /root/wgbackup.tar.gz
tar xzf /root/wgbackup.tar.gz -C /
mkdir -p /etc/wireguard
cp -a /root/wgbackup/etc/wireguard/. /etc/wireguard/

if ! grep -q '^net.ipv4.ip_forward=1' /etc/sysctl.conf; then
  echo 'net.ipv4.ip_forward=1' >> /etc/sysctl.conf
fi
sysctl -p
systemctl enable --now wg-quick@wg0

for f in /root/*.conf; do
  sed -i "s|^Endpoint = .*:51820|Endpoint = $NEW_IP:51820|" "$f"
done

echo "=== RESTORED. New endpoint: $NEW_IP:51820 ==="
echo "--- wg show ---"
wg show
echo "--- client configs (re-import these on each device) ---"
for f in /root/client*.conf; do echo "===== $f ====="; cat "$f"; done
echo "=== END ==="
