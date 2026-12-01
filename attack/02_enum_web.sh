#!/usr/bin/env bash
# Etape 2 : exploration du service web.
# Enumere les repertoires et liste le depot de paquets.
set -uo pipefail
cd "$(dirname "$0")"
. ./lib.sh

titre "Enumeration du serveur web http://$WEB"

info "Page d'accueil :"
curl -s "http://$WEB/" || true

info "Enumeration des repertoires"
if command -v gobuster >/dev/null 2>&1; then
  gobuster dir -u "http://$WEB" -w wordlist.txt -q || true
else
  # Repli sans gobuster : on teste chaque entree de la liste avec curl.
  info "(gobuster absent, repli sur curl)"
  while read -r mot; do
    [ -z "$mot" ] && continue
    code="$(curl -s -o /dev/null -w '%{http_code}' "http://$WEB/$mot")"
    if [ "$code" != "404" ]; then
      ok "/$mot -> HTTP $code"
    fi
  done < wordlist.txt
fi

info "Contenu du depot de paquets /repo/ (autoindex) :"
curl -s "http://$WEB/repo/" || true

info "Contenu du partage /files/ (autoindex) :"
curl -s "http://$WEB/files/" || true

ok "Enumeration terminee."
info "Pistes : le depot /repo/ expose un paquet, et /files/ mentionne un dossier secret voisin."
