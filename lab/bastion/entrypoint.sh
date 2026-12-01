#!/bin/sh
# Point d'entree du bastion : genere les cles hote, demarre le transfert des logs
# vers Alloy, puis lance sshd au premier plan.
set -e

# Cles hote SSH (generees au premier demarrage).
ssh-keygen -A

# Transfert des logs systeme (dont les evenements sshd) vers le collecteur Alloy.
# busybox syslogd en mode remote (UDP 1514).
syslogd -R 10.10.20.13:1514 2>/dev/null || true

# sshd au premier plan ; les evenements d'authentification partent dans syslog.
exec /usr/sbin/sshd -D
