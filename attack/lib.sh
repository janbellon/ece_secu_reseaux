#!/usr/bin/env bash
# Commun aux scripts d'attaque, executes depuis le conteneur attacker.

LB="${LB:-10.10.100.30}"
BASTION="${BASTION:-10.10.100.20}"
APT="${APT:-https://apt.ctf.local}"
GRAFANA="${GRAFANA:-https://grafana.ctf.local}"
# Identifiants et flags transmis d'une etape a l'autre.
STATE="${STATE:-/tmp/ctf-attack.env}"

titre() { echo; echo ">> $*"; }
info()  { echo "[*] $*"; }
ok()    { echo "[+] $*"; }
flag()  { echo "[FLAG] $*"; }
die()   { echo "[-] $*" >&2; exit 1; }

sauver() { printf '%s=%q\n' "$1" "$2" >> "$STATE"; }

charger() {
  # shellcheck disable=SC1090
  [ -f "$STATE" ] && . "$STATE"
  return 0
}
