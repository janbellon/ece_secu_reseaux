# Partie 1 - Conception de l'infrastructure

## Objectif

Construire une infrastructure reseau segmentee et supervisee, deployee avec Containerlab sur Podman,
dans laquelle sont inserees des vulnerabilites volontaires et documentees, ainsi que des flags CTF.

## Architecture generale

![Topologie](schemas/out/topologie.png)

L'infrastructure repose sur un routeur sur un baton :

- un switch **Open vSwitch** (`br-ctf`) assure la separation de niveau 2 en trois VLANs ;
- une passerelle **VyOS** route entre les VLANs via des sous-interfaces 802.1q, applique le pare-feu
  et le NAT de sortie.

Le plan de donnees utilise l'interface `eth1` de chaque noeud. L'interface `eth0` reste dediee au
reseau de gestion de containerlab.

## Segmentation reseau

![VLANs](schemas/out/vlans.png)

| VLAN | Nom   | Sous-reseau     | Passerelle    | Contenu |
|------|-------|-----------------|---------------|---------|
| 10   | users | 10.10.10.0/24   | 10.10.10.1    | poste attaquant |
| 20   | admin | 10.10.20.0/24   | 10.10.20.1    | Grafana, Loki, Mimir, Alloy |
| 100  | dmz   | 10.10.100.0/24  | 10.10.100.1   | serveur web, bastion SSH |

Les VLANs sont appliques sur les ports OVS apres deploiement (voir `lab/scripts/post-deploy.sh`) :
ports d'acces tagges pour les noeuds, port trunk vers VyOS.

## Politique de securite (pare-feu)

![Flux](schemas/out/flux-firewall.png)

Le pare-feu VyOS applique une politique de transit **par defaut en rejet**, avec des autorisations
explicites (fichier `lab/vyos/config.boot`) :

- users -> dmz : TCP 22, 80, 443 (acces aux services exposes) ;
- users -> admin : TCP 3000 uniquement (consultation de Grafana) ;
- dmz -> admin : syslog 1514, Loki 3100, Mimir 9009 (remontee des logs/metriques) ;
- admin -> tout : administration ;
- le trafic rejete est journalise (regle 900 avec `log`).

Cette segmentation limite la propagation : depuis la DMZ compromise, l'attaquant ne peut pas
rebondir librement vers le VLAN users, et l'acces au VLAN admin est restreint.

## Monitoring

![Monitoring](schemas/out/monitoring.png)

La stack de supervision est integree au lab :

- **Alloy** recoit les logs en syslog (UDP/TCP 1514) depuis le serveur web, le bastion et VyOS ;
- il pousse les logs vers **Loki** et ses metriques vers **Mimir** ;
- **Grafana** expose un tableau de bord de securite et des regles d'alerte provisionnees.

Le serveur web envoie ses logs nginx directement en syslog ; le bastion transfere ses logs via
busybox `syslogd -R` ; VyOS envoie ses logs de pare-feu.

## Vulnerabilites volontaires

Les identifiants de CVE utilises sont fictifs (narratif pedagogique). Les failles sont implementees
par des mauvaises configurations credibles et reellement exploitables.

### V1 - Path traversal nginx (narratif CVE-2026-123633 / CVE-2026-123007)

Dans `lab/web/nginx.conf`, la directive `alias` se termine par un slash alors que le bloc `location`
n'en a pas :

```
location /files {
    alias /var/www/files/;
}
```

Cette configuration permet de remonter d'un niveau avec `/files../` et d'atteindre le parent de
`/var/www/files`, ou se trouve le repertoire `secret/`. Le fichier `secret/creds.txt` contient le
**flag 1** et les identifiants du bastion.

### V2 - Depot apt expose avec paquet backdoore

L'`autoindex` est actif sur `/repo/`, ce qui expose le depot de paquets. Le paquet `apt-helper_1.0`
a ete remplace par une version dont le script `postinst` a ete backdoore (voir `lab/web/build-deb.sh`).
L'analyse du paquet (`dpkg-deb -e`) revele les identifiants du compte de service. Cela illustre une
compromission de chaine d'approvisionnement.

### V3 - Bastion SSH : identifiants faibles et privesc sudo (narratif CVE-2026-123158)

Le bastion Alpine (`lab/bastion/`) utilise un compte de service `deploy` dont le mot de passe est
fuite (reutilisation depuis le serveur web). Le **flag 2** se trouve dans son home.

Une regle sudo dangereuse (`lab/bastion/sudoers.d/ctf`) autorise `deploy` a lancer `find` en root
sans mot de passe. `find -exec` permet d'executer une commande arbitraire et de lire le **flag 3**
dans `/root/flag`.

## Emplacement des flags

| Flag | Emplacement | Vulnerabilite |
|------|-------------|---------------|
| 1 | `/var/www/secret/creds.txt` (web) | path traversal nginx |
| 2 | `/home/deploy/flag.txt` (bastion) | identifiants fuites |
| 3 | `/root/flag` (bastion) | privesc sudo find |
