#!/bin/sh
# Ajoute la CA du lab (montee par containerlab) aux certificats de confiance.
update-ca-certificates >/dev/null 2>&1 || true
exec "$@"
