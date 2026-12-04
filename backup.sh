#!/bin/bash
# Backup all WireGuard keys and client configs as one base64 string
# Save the output securely - it contains all private keys
set -e
mkdir -p /root/wgbackup/etc/wireguard /root/wgbackup/root
cp -a /etc/wireguard/. /root/wgbackup/etc/wireguard/
cp -a /root/*.conf /root/wgbackup/root/ 2>/dev/null || true
cp /etc/sysctl.conf /root/wgbackup/etc/ 2>/dev/null || true
tar czf /root/wgbackup.tar.gz -C / root/wgbackup
echo "=== BACKUP START (KEEP SECRET) ==="
base64 -w0 /root/wgbackup.tar.gz
echo ""
echo "=== BACKUP END ==="
