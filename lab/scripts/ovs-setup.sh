#!/usr/bin/env bash
# Cree le pont OVS avant "clab deploy" (containerlab ne le cree pas).
# fail-mode secure sans flux : rien ne passe tant que post-deploy.sh n'a pas
# pose les tags VLAN, ce qui evite une fenetre en L2 plat.
set -euo pipefail

BRIDGE="br-ctf"

if ! ovs-vsctl --timeout=5 show >/dev/null 2>&1; then
  cat >&2 <<'EOF'
[!] Open vSwitch ne tourne pas sur l'hote (db.sock absent).
    NixOS : activer virtualisation.vswitch.enable = true (ou importer
    nixosModules.ctf-lab), puis sudo nixos-rebuild switch.
    Verifier : systemctl status ovsdb vswitchd
EOF
  exit 1
fi

if ! ovs-vsctl br-exists "$BRIDGE"; then
  ovs-vsctl add-br "$BRIDGE"
fi
ovs-vsctl set-fail-mode "$BRIDGE" secure
ovs-ofctl del-flows "$BRIDGE"
ip link set "$BRIDGE" up

echo "Pont $BRIDGE pret (trafic bloque jusqu'au post-deploiement)."
