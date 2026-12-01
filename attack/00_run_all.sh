#!/usr/bin/env bash
# Enchaine les quatre etapes et verifie que les trois flags ont ete obtenus.
set -euo pipefail
cd "$(dirname "$0")"
. ./lib.sh

rm -f "$STATE"
./01_recon.sh
./02_enum_web.sh
./03_exploit_web.sh
./04_bastion.sh

charger
for f in FLAG1 FLAG2 FLAG3; do
  [ -n "${!f:-}" ] || die "$f non recupere"
done
echo
ok "Chaine complete : $FLAG1 $FLAG2 $FLAG3"
