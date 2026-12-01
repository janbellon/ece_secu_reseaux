# Poste de l'attaquant (VLAN users).
FROM debian:12-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       nmap curl ca-certificates openssh-client sshpass gobuster \
       netcat-openbsd iproute2 iputils-ping \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/attack
CMD ["sleep", "infinity"]
