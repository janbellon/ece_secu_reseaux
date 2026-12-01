#!/usr/bin/env bash
# Etape 2 : enumeration du serveur web.
set -euo pipefail
cd "$(dirname "$0")"
. ./lib.sh

titre "Enumeration de http://$WEB"

curl -fsS "http://$WEB/"

info "Enumeration des repertoires"
if command -v gobuster >/dev/null 2>&1; then
  gobuster dir -u "http://$WEB" -w wordlist.txt -q || true
else
  while read -r mot; do
    [ -z "$mot" ] && continue
    code="$(curl -s -o /dev/null -w '%{http_code}' "http://$WEB/$mot")"
    if [ "$code" != "404" ]; then ok "/$mot -> HTTP $code"; fi
  done < wordlist.txt
fi

info "Depot /repo/"
curl -fsS "http://$WEB/repo/"

info "Partage /files/"
curl -fsS "http://$WEB/files/"
curl -fsS "http://$WEB/files/notes.txt"

ok "Pistes : paquet apt-helper dans /repo/, dossier secret voisin de /files/."
