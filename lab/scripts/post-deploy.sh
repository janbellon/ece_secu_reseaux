#!/usr/bin/env bash
# Applique apres "clab deploy" : tags VLAN, adressage eth1, isolation du reseau
# de gestion (eth0), puis ouvre le pont. Idempotent : a rejouer apres tout
# redemarrage de noeud (make post-deploy), car IP et regles sont perdues.
set -euo pipefail

BRIDGE="br-ctf"
PREFIX="clab-ctf"
MGMT_NET="clab-ctf-mgmt"

declare -A VLAN=(
  [p-web]=100 [p-bastion]=100
  [p-loki]=20 [p-mimir]=20 [p-alloy]=20 [p-grafana]=20
  [p-attacker]=10
)

manquants=0
for port in p-gw "${!VLAN[@]}"; do
  if ! ovs-vsctl port-to-br "$port" >/dev/null 2>&1; then
    echo "[!] port OVS $port absent" >&2
    manquants=1
  fi
done
if [ "$manquants" -ne 0 ]; then
  echo "[!] Ports manquants : le pont reste bloque. Verifier 'ovs-vsctl show'." >&2
  exit 1
fi

for port in "${!VLAN[@]}"; do
  ovs-vsctl set port "$port" tag="${VLAN[$port]}"
done
ovs-vsctl set port p-gw trunks=10,20,100
echo "VLANs appliques."

pid_de() {
  local pid
  pid="$(podman inspect -f '{{.State.Pid}}' "${PREFIX}-$1" 2>/dev/null || true)"
  if [ -z "$pid" ] || [ "$pid" = "0" ]; then
    echo "[!] ${PREFIX}-$1 introuvable ou arrete" >&2
    return 1
  fi
  echo "$pid"
}

config_noeud() {
  local noeud="$1" cidr="$2" gw="$3" pid
  pid="$(pid_de "$noeud")"
  nsenter -t "$pid" -n ip addr replace "$cidr" dev eth1
  nsenter -t "$pid" -n ip link set eth1 up
  nsenter -t "$pid" -n ip route replace default via "$gw" dev eth1
  echo "  $noeud -> $cidr (gw $gw)"
}

config_noeud web      10.10.100.10/24 10.10.100.1
config_noeud bastion  10.10.100.20/24 10.10.100.1
config_noeud grafana  10.10.20.10/24  10.10.20.1
config_noeud loki     10.10.20.11/24  10.10.20.1
config_noeud mimir    10.10.20.12/24  10.10.20.1
config_noeud alloy    10.10.20.13/24  10.10.20.1
config_noeud attacker 10.10.10.10/24  10.10.10.1

# Sans cela, eth0 donne un acces direct a toute la supervision en contournant
# VyOS. Noeuds sans port publie : eth0 coupee.
for noeud in attacker loki mimir alloy; do
  nsenter -t "$(pid_de "$noeud")" -n ip link set eth0 down
done

# Noeuds avec port publie : eth0 n'accepte que les connexions venant de l'hote
# vers le port publie et ne peut initier aucune connexion.
mgmt_gw="$(podman network inspect "$MGMT_NET" -f '{{range .Subnets}}{{.Gateway}}{{end}}' 2>/dev/null || true)"
mgmt_gw="${mgmt_gw:-172.30.0.1}"

filtre_mgmt() {
  local noeud="$1" port="$2" pid
  pid="$(pid_de "$noeud")"
  ipt() { nsenter -t "$pid" -n iptables -w "$@"; }
  ipt -F INPUT
  ipt -F OUTPUT
  ipt -A INPUT  -i eth0 -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
  ipt -A INPUT  -i eth0 -s "$mgmt_gw" -p tcp --dport "$port" -j ACCEPT
  ipt -A INPUT  -i eth0 -j DROP
  ipt -A OUTPUT -o eth0 -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
  ipt -A OUTPUT -o eth0 -j DROP
  echo "  $noeud : eth0 limitee a tcp/$port depuis $mgmt_gw"
}

filtre_mgmt web     80
filtre_mgmt bastion 22
filtre_mgmt grafana 3000

# nginx a pu ouvrir son socket syslog avant que eth1 ait une adresse.
podman exec "${PREFIX}-web" nginx -s reload

ovs-ofctl add-flow "$BRIDGE" "priority=0,actions=normal"
echo "Post-deploiement termine, pont ouvert."
