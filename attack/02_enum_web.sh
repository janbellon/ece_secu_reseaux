#!/usr/bin/env bash
# Etape 2 : enumeration des services web derriere le load balancer.
set -euo pipefail
cd "$(dirname "$0")"
. ./lib.sh

titre "Enumeration de $APT"

curl -fsS "$APT/"

info "Enumeration des repertoires"
if command -v gobuster >/dev/null 2>&1; then
  gobuster dir -u "$APT" -w wordlist.txt -q || true
else
  while read -r mot; do
    [ -z "$mot" ] && continue
    code="$(curl -s -o /dev/null -w '%{http_code}' "$APT/$mot")"
    if [ "$code" != "404" ]; then ok "/$mot -> HTTP $code"; fi
  done < wordlist.txt
fi

info "Depot apt /debian/"
curl -fsS "$APT/debian/"

info "Partage /files/"
curl -fsS "$APT/files/"
curl -fsS "$APT/files/notes.txt"

code="$(curl -s -o /dev/null -w '%{http_code}' "$GRAFANA/")"
info "$GRAFANA depuis le VLAN users : HTTP $code (reserve au VLAN admin)"

ok "Pistes : paquet apt-helper dans le depot, dossier secret voisin de /files/."
