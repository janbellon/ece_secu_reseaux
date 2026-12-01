#!/usr/bin/env bash
# Variables et fonctions communes aux scripts d'attaque.
# Les scripts sont concus pour s'executer depuis le conteneur "attacker" (VLAN users).

# Cibles du lab (DMZ).
WEB="${WEB:-10.10.100.10}"
BASTION="${BASTION:-10.10.100.20}"

# Identifiants recoltes pendant l'attaque (remplis par 03_exploit_web.sh).
DEPLOY_USER="${DEPLOY_USER:-deploy}"
DEPLOY_PASS="${DEPLOY_PASS:-}"

titre() {
  echo ""
  echo "=================================================================="
  echo ">> $*"
  echo "=================================================================="
}

info() { echo "[*] $*"; }
ok()   { echo "[+] $*"; }
flag() { echo "[FLAG] $*"; }
