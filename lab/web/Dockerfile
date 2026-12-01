# Serveur web de la DMZ : nginx + depot de paquets Debian.
# Contient les deux vulnerabilites web (path traversal via alias, depot expose)
# et le paquet apt backdoore.
FROM debian:12-slim

# nginx pour servir le site, dpkg-dev pour construire le paquet et son index.
RUN apt-get update \
    && apt-get install -y --no-install-recommends nginx dpkg-dev \
    && rm -rf /var/lib/apt/lists/*

# Configuration nginx avec les mauvaises configurations volontaires.
COPY nginx.conf /etc/nginx/sites-available/default

# Contenu web : site, partage de fichiers et secret hors racine.
COPY html/ /var/www/html/
COPY files/ /var/www/files/
COPY ctf/creds.txt /var/www/secret/creds.txt

# Construction du paquet backdoore dans le depot au build de l'image.
COPY build-deb.sh /usr/local/sbin/build-deb.sh
RUN chmod +x /usr/local/sbin/build-deb.sh \
    && mkdir -p /var/www/html/repo \
    && /usr/local/sbin/build-deb.sh /var/www/html/repo

EXPOSE 80
# nginx au premier plan (le conteneur reste actif).
CMD ["nginx", "-g", "daemon off;"]
