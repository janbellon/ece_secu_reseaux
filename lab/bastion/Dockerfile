# Bastion SSH de la DMZ : mot de passe de service fuite + sudo find NOPASSWD.
FROM alpine:3.19

# findutils : find GNU (-exec) ; shadow : chpasswd ; rsyslog : envoi des logs
# avec nom d'hote (busybox syslogd -R n'en met pas).
RUN apk add --no-cache openssh sudo findutils shadow rsyslog

COPY sshd_config /etc/ssh/sshd_config
COPY rsyslog.conf /etc/rsyslog.conf

RUN adduser -D -s /bin/sh deploy \
    && echo 'deploy:S3rv1ceD3ploy2026' | chpasswd

COPY sudoers.d/ctf /etc/sudoers.d/ctf
RUN chmod 0440 /etc/sudoers.d/ctf

RUN printf '%s\n' 'flag{feu_ssh_creds_fuit3es}' > /home/deploy/flag.txt \
    && chown deploy:deploy /home/deploy/flag.txt \
    && chmod 0600 /home/deploy/flag.txt

RUN printf '%s\n' \
    'Acces de deploiement OK.' \
    'Note interne : la maintenance utilise "sudo find" sans mot de passe.' \
    > /home/deploy/README.txt \
    && chown deploy:deploy /home/deploy/README.txt

RUN printf '%s\n' 'flag{guerrier_r00t_sud0_sans_mdp}' > /root/flag \
    && chmod 0600 /root/flag

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 22
CMD ["/usr/local/bin/entrypoint.sh"]
