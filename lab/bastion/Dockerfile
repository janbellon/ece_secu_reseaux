# Bastion SSH de la DMZ (Alpine Linux).
# Vulnerabilites : identifiants de service faibles/fuites + regle sudo dangereuse.
FROM alpine:3.19

# openssh : serveur SSH ; sudo + findutils : chaine de privesc ; shadow : chpasswd.
RUN apk add --no-cache openssh sudo findutils shadow

# Configuration sshd.
COPY sshd_config /etc/ssh/sshd_config

# Compte de service "deploy" avec le mot de passe fuite (reutilise depuis le serveur web).
RUN adduser -D -s /bin/sh deploy \
    && echo 'deploy:S3rv1ceD3ploy2026' | chpasswd

# Regle sudo volontairement vulnerable.
COPY sudoers.d/ctf /etc/sudoers.d/ctf
RUN chmod 0440 /etc/sudoers.d/ctf

# Flag utilisateur : accessible une fois connecte en tant que deploy.
RUN printf '%s\n' 'flag{feu_ssh_creds_fuit3es}' > /home/deploy/flag.txt \
    && chown deploy:deploy /home/deploy/flag.txt \
    && chmod 0600 /home/deploy/flag.txt

# Indice pour la suite : rappel de la regle sudo.
RUN printf '%s\n' \
    'Acces de deploiement OK.' \
    'Note interne : la maintenance utilise "sudo find" sans mot de passe.' \
    > /home/deploy/README.txt \
    && chown deploy:deploy /home/deploy/README.txt

# Flag root : lisible uniquement apres elevation de privileges.
RUN printf '%s\n' 'flag{guerrier_r00t_sud0_sans_mdp}' > /root/flag \
    && chmod 0600 /root/flag

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 22
CMD ["/usr/local/bin/entrypoint.sh"]
