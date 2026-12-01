# Serveur web de la DMZ : nginx mal configure + depot apt signe contenant un
# paquet backdoore. Le depot est construit a part pour que la cle de signature
# ne se retrouve pas dans l'image finale.
FROM debian:12-slim AS repo
RUN apt-get update \
    && apt-get install -y --no-install-recommends dpkg-dev apt-utils gnupg \
    && rm -rf /var/lib/apt/lists/*
COPY build-repo.sh /usr/local/sbin/build-repo.sh
RUN bash /usr/local/sbin/build-repo.sh /out/debian

FROM debian:12-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends nginx \
    && rm -rf /var/lib/apt/lists/*

COPY nginx.conf /etc/nginx/sites-available/default
COPY html/ /var/www/html/
COPY files/ /var/www/files/
# Hors racine web, atteint par le path traversal.
COPY ctf/creds.txt /var/www/secret/creds.txt
COPY --from=repo /out/debian /var/www/html/debian

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
