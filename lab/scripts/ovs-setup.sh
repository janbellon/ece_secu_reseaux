#!/usr/bin/env bash
# Cree le pont OVS avant "clab deploy" (containerlab ne le cree pas).
# fail-mode secure sans flux : rien ne passe tant que post-deploy.sh n'a pas
# pose les tags VLAN, ce qui evite une fenetre en L2 plat.
set -euo pipefail

BRIDGE="br-ctf"

if ! ovs-vsctl br-exists "$BRIDGE"; then
  ovs-vsctl add-br "$BRIDGE"
fi
ovs-vsctl set-fail-mode "$BRIDGE" secure
ovs-ofctl del-flows "$BRIDGE"
ip link set "$BRIDGE" up

echo "Pont $BRIDGE pret (trafic bloque jusqu'au post-deploiement)."
