# Poste de l'attaquant (VLAN users).
FROM debian:12-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       nmap curl ca-certificates openssh-client sshpass gobuster \
       netcat-openbsd iproute2 iputils-ping \
    && rm -rf /var/lib/apt/lists/*

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

WORKDIR /opt/attack
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["sleep", "infinity"]
