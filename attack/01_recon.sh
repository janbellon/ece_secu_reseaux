#!/usr/bin/env bash
# Etape 1 : decouverte des hotes et services de la DMZ.
set -euo pipefail
cd "$(dirname "$0")"
. ./lib.sh

titre "Reconnaissance reseau (nmap)"

info "Hotes actifs dans 10.10.100.0/24"
nmap -sn 10.10.100.0/24

info "Ports et versions des cibles"
nmap -sV -p- --open "$WEB" "$BASTION"

ok "Cibles : web=$WEB (80/tcp), bastion=$BASTION (22/tcp)"
