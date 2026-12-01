# Poste de l'attaquant (VLAN users). Contient les outils offensifs.
FROM debian:12-slim

# Outils de reconnaissance et d'exploitation.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       nmap curl ca-certificates openssh-client sshpass \
       netcat-openbsd dpkg-dev iproute2 iputils-ping \
    && rm -rf /var/lib/apt/lists/*

# gobuster si disponible dans le depot (sinon les scripts basculent sur curl).
RUN apt-get update && (apt-get install -y --no-install-recommends gobuster || true) \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/attack
# Les scripts sont montes depuis l'hote (voir bind dans ctf.clab.yml).
CMD ["sleep", "infinity"]
