#!/usr/bin/env bash
# Cree le pont Open vSwitch utilise comme switch du lab.
# Containerlab ne cree pas le pont OVS lui-meme : il doit exister avant le deploiement.
# A lancer avec les droits root (le Makefile utilise sudo).
set -euo pipefail

BRIDGE="br-ctf"

# Cree le pont s'il n'existe pas deja (idempotent).
if ovs-vsctl br-exists "$BRIDGE"; then
  echo "Pont $BRIDGE deja present."
else
  ovs-vsctl add-br "$BRIDGE"
  echo "Pont $BRIDGE cree."
fi

# Active le pont cote systeme.
ip link set "$BRIDGE" up

echo "OVS pret. Les ports seront ajoutes par containerlab au deploiement."
