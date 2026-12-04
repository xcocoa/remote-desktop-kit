#!/bin/bash
# Add one client to an existing WireGuard server (hot reload, no downtime)
# Usage: bash add-client.sh <server_public_ip>
set -e

SERVER_IP="$1"
if [ -z "$SERVER_IP" ]; then
  echo "Usage: bash add-client.sh <server_public_ip>"
  exit 1
fi

cd /etc/wireguard
N=$(($(grep -c '^\[Peer\]' wg0.conf) + 2))
NAME="client$((N-1))"
SERVER_PUB=$(cat server_public.key)

wg genkey | tee ${NAME}_private.key | wg pubkey > ${NAME}_public.key
cat >> wg0.conf <<EOF

[Peer]
PublicKey = $(cat ${NAME}_public.key)
AllowedIPs = 10.8.0.$N/32
EOF
wg syncconf wg0 <(wg-quick strip wg0)

cat > /root/$NAME.conf <<EOF
[Interface]
Address = 10.8.0.$N/32
PrivateKey = $(cat ${NAME}_private.key)
DNS = 223.5.5.5

[Peer]
PublicKey = $SERVER_PUB
Endpoint = $SERVER_IP:51820
AllowedIPs = 10.8.0.0/24
PersistentKeepalive = 25
EOF

echo "=== NEW CLIENT $NAME (10.8.0.$N) ==="
cat /root/$NAME.conf
echo "=== QR ==="
qrencode -t ANSIUTF8 < /root/$NAME.conf
echo "=== END ==="
