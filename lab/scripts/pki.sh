#!/usr/bin/env bash
# PKI locale du lab : CA racine auto-signee (generee une seule fois) et
# certificat serveur HAProxy pour les domaines du lab.
set -euo pipefail

DIR="${1:-$(dirname "$0")/../pki}"
DOMAINS=(apt.ctf.local grafana.ctf.local)

umask 077
mkdir -p "$DIR"
cd "$DIR"

if [ ! -f ca.key ]; then
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
    -keyout ca.key -out ca.crt -days 3650 \
    -subj "/O=CTF Lab/CN=CTF Lab Root CA" \
    -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign"
  echo "CA creee : $DIR/ca.crt"
fi

san="$(printf 'DNS:%s,' "${DOMAINS[@]}")"
openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
  -keyout lb.key -out lb.csr -subj "/O=CTF Lab/CN=${DOMAINS[0]}"
openssl x509 -req -in lb.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -out lb.crt -days 825 -extfile <(printf '%s\n' \
    "subjectAltName=${san%,}" \
    "basicConstraints=CA:FALSE" \
    "keyUsage=critical,digitalSignature" \
    "extendedKeyUsage=serverAuth")
rm -f lb.csr

# Format attendu par HAProxy : certificat, chaine puis cle.
cat lb.crt ca.crt lb.key > haproxy.pem
chmod 0644 ca.crt lb.crt

openssl verify -CAfile ca.crt lb.crt
echo "Certificat serveur : ${DOMAINS[*]}"
