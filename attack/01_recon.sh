#!/usr/bin/env bash
# Etape 1 : reconnaissance reseau.
# Decouvre les hotes et les services ouverts dans la DMZ.
set -uo pipefail
cd "$(dirname "$0")"
. ./lib.sh

titre "Reconnaissance reseau (nmap)"

info "Balayage du sous-reseau DMZ 10.10.100.0/24 (hotes actifs)"
nmap -sn 10.10.100.0/24

info "Scan des ports et versions sur les cibles connues"
nmap -sV -p- --open "$WEB" "$BASTION"

ok "Reconnaissance terminee."
info "Cibles : web=$WEB (80/tcp), bastion=$BASTION (22/tcp)"
info "Ce scan genere un pic de connexions et de 404 cote serveur (visible dans Grafana)."
