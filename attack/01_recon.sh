#!/usr/bin/env bash
# Etape 1 : decouverte des hotes et services de la DMZ.
set -euo pipefail
cd "$(dirname "$0")"
. ./lib.sh

titre "Reconnaissance reseau (nmap)"

info "Hotes actifs dans 10.10.100.0/24"
nmap -sn 10.10.100.0/24

info "Ports et versions des cibles"
nmap -sV -p- --open "$LB" "$BASTION"

info "Noms servis par le certificat TLS du load balancer"
nmap -p 443 --script ssl-cert "$LB" | grep -i 'subject alternative name' || true

ok "Cibles : $LB (HAProxy 80/443 : apt.ctf.local, grafana.ctf.local), bastion $BASTION (22/tcp)"
