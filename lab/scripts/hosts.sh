#!/usr/bin/env bash
# Ajoute ou retire les enregistrements du lab (lab/hosts.ctf) dans un fichier
# hosts, entre deux marqueurs. Idempotent. Le fichier est reecrit sur place :
# les /etc/hosts des conteneurs sont des montages, on ne doit pas les remplacer.
# Usage : hosts.sh add|del FICHIER [lab|hote]   (colonne d'adresses, lab par defaut)
set -euo pipefail

action="${1:-}" cible="${2:-}" vue="${3:-lab}"
records="$(dirname "$0")/../hosts.ctf"
debut="# BEGIN ctf-lab"
fin="# END ctf-lab"

case "$action:$vue" in
  add:lab|add:hote|del:*) ;;
  *) echo "Usage : $0 add|del FICHIER [lab|hote]" >&2; exit 2 ;;
esac

if [ ! -w "$cible" ]; then
  echo "[!] $cible non modifiable, enregistrements ignores" >&2
  exit 0
fi

nouveau="$(sed "/^$debut\$/,/^$fin\$/d" "$cible")"
if [ "$action" = add ]; then
  bloc="$(grep -Ev '^[[:space:]]*(#|$)' "$records" | awk -v vue="$vue" '{
    ip = (vue == "hote") ? $2 : $1
    noms = ""
    for (i = 3; i <= NF; i++) noms = noms " " $i
    print ip noms
  }')"
  nouveau="$(printf '%s\n%s\n%s\n%s' "$nouveau" "$debut" "$bloc" "$fin")"
fi
printf '%s\n' "$nouveau" > "$cible"
