#!/bin/bash
# WireGuard remote-access server setup
# Usage: bash server-setup.sh <server_public_ip> <client_count>
# Example: bash server-setup.sh 1.2.3.4 2
# Creates one server (10.8.0.1) and N clients (10.8.0.2, 10.8.0.3, ...)
set -e

SERVER_IP="$1"
COUNT="${2:-2}"

if [ -z "$SERVER_IP" ]; then
  echo "Usage: bash server-setup.sh <server_public_ip> [client_count]"
  echo "Example: bash server-setup.sh 1.2.3.4 2"
  exit 1
fi

NIC=$(ip -4 route | awk '/default/ {print $5; exit}')
echo "[INFO] Server IP: $SERVER_IP | NIC: $NIC | Clients: $COUNT"

apt update -y
apt install -y wireguard qrencode
mkdir -p /etc/wireguard
cd /etc/wireguard
umask 077

wg genkey | tee server_private.key | wg pubkey > server_public.key

cat > /etc/wireguard/wg0.conf <<EOF
[Interface]
Address = 10.8.0.1/24
ListenPort = 51820
PrivateKey = $(cat server_private.key)
PostUp = iptables -A FORWARD -i wg0 -j ACCEPT; iptables -t nat -A POSTROUTING -o $NIC -j MASQUERADE
PostDown = iptables -D FORWARD -i wg0 -j ACCEPT; iptables -t nat -D POSTROUTING -o $NIC -j MASQUERADE
EOF

i=2
while [ $i -lt $((COUNT + 2)) ]; do
  NAME="client$((i-1))"
  wg genkey | tee ${NAME}_private.key | wg pubkey > ${NAME}_public.key
  cat >> /etc/wireguard/wg0.conf <<EOF

[Peer]
PublicKey = $(cat ${NAME}_public.key)
AllowedIPs = 10.8.0.$i/32
EOF
  cat > /root/$NAME.conf <<EOF
[Interface]
Address = 10.8.0.$i/32
PrivateKey = $(cat ${NAME}_private.key)
DNS = 223.5.5.5

[Peer]
PublicKey = $(cat server_public.key)
Endpoint = $SERVER_IP:51820
AllowedIPs = 10.8.0.0/24
PersistentKeepalive = 25
EOF
  i=$((i+1))
done

if ! grep -q '^net.ipv4.ip_forward=1' /etc/sysctl.conf; then
  echo 'net.ipv4.ip_forward=1' >> /etc/sysctl.conf
fi
sysctl -p
systemctl enable --now wg-quick@wg0

echo "=== SERVER READY ==="
echo "--- server public key ---"
cat server_public.key
echo "--- client configs ---"
for f in /root/client*.conf; do echo "===== $f ====="; cat "$f"; done
echo "=== END ==="
