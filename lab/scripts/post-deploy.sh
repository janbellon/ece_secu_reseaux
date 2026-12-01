#!/usr/bin/env bash
# Configuration appliquee APRES "clab deploy" :
#   1. tags VLAN sur les ports OVS (segmentation L2)
#   2. adresses IP et route par defaut du plan de donnees (interface eth1) des noeuds Linux
# La passerelle VyOS se configure seule via son startup-config (vyos/config.boot).
# A lancer avec les droits root (le Makefile utilise sudo).
set -euo pipefail

BRIDGE="br-ctf"
PREFIX="clab-ctf"   # prefixe des conteneurs crees par containerlab (name: ctf)

echo "== 1. Application des VLANs sur les ports OVS =="
# Ports d'acces : le noeud envoie du trafic non tagge, OVS ajoute le tag du VLAN.
ovs-vsctl set port p-web      tag=100
ovs-vsctl set port p-bastion  tag=100
ovs-vsctl set port p-loki     tag=20
ovs-vsctl set port p-mimir    tag=20
ovs-vsctl set port p-alloy    tag=20
ovs-vsctl set port p-grafana  tag=20
ovs-vsctl set port p-attacker tag=10
# Port trunk vers VyOS : transporte les trois VLANs tagges.
ovs-vsctl set port p-gw trunks=10,20,100
echo "VLANs appliques."

echo "== 2. Adressage des noeuds (eth1) =="
# Format : nom_noeud ip/prefixe passerelle
config_noeud() {
  local noeud="$1" cidr="$2" gw="$3"
  local ctr="${PREFIX}-${noeud}"
  local pid
  pid="$(podman inspect -f '{{.State.Pid}}' "$ctr")"
  if [ -z "$pid" ] || [ "$pid" = "0" ]; then
    echo "  [!] $ctr introuvable ou arrete, ignore."
    return 0
  fi
  # Entre dans l'espace de noms reseau du conteneur et configure eth1.
  nsenter -t "$pid" -n ip addr add "$cidr" dev eth1 2>/dev/null || true
  nsenter -t "$pid" -n ip link set eth1 up
  # Route par defaut via la passerelle VyOS du VLAN (routage inter-VLAN + NAT sortant).
  nsenter -t "$pid" -n ip route replace default via "$gw" dev eth1
  echo "  $noeud -> $cidr (gw $gw)"
}

# DMZ (VLAN 100)
config_noeud web      10.10.100.10/24 10.10.100.1
config_noeud bastion  10.10.100.20/24 10.10.100.1
# Admin (VLAN 20)
config_noeud grafana  10.10.20.10/24  10.10.20.1
config_noeud loki     10.10.20.11/24  10.10.20.1
config_noeud mimir    10.10.20.12/24  10.10.20.1
config_noeud alloy    10.10.20.13/24  10.10.20.1
# Users (VLAN 10)
config_noeud attacker 10.10.10.10/24  10.10.10.1

echo "Post-deploiement termine."
