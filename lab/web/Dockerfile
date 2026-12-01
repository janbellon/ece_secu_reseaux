# Serveur web de la DMZ : nginx mal configure + depot apt avec paquet backdoore.
FROM debian:12-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends nginx dpkg-dev \
    && rm -rf /var/lib/apt/lists/*

COPY nginx.conf /etc/nginx/sites-available/default

COPY html/ /var/www/html/
COPY files/ /var/www/files/
# Hors racine web, atteint par le path traversal.
COPY ctf/creds.txt /var/www/secret/creds.txt

COPY build-deb.sh /usr/local/sbin/build-deb.sh
RUN chmod +x /usr/local/sbin/build-deb.sh \
    && /usr/local/sbin/build-deb.sh /var/www/html/repo

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
