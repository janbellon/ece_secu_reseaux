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

Le plan de donnees utilise l'interface `eth1` de chaque noeud. L'interface `eth0` est reliee au
reseau de gestion de containerlab, qui contournerait le pare-feu : `post-deploy.sh` la coupe sur les
noeuds que l'hote n'a pas a joindre (attacker, web, grafana, loki, mimir, alloy) et la filtre sur les
autres (lb sur 80/443, bastion sur 22) pour n'accepter que les connexions venant de l'hote. Les noeuds n'ont aucune
capacite reseau (sauf attacker, pour nmap) : un root dans un conteneur ne peut pas lever ce filtre.

Le pont OVS est cree en `fail-mode secure` sans aucun flux : il ne commute rien tant que les tags
VLAN ne sont pas poses, ce qui evite une fenetre en L2 plat pendant le deploiement.

## Segmentation reseau

![VLANs](schemas/out/vlans.png)

| VLAN | Nom   | Sous-reseau     | Passerelle    | Contenu |
|------|-------|-----------------|---------------|---------|
| 10   | users | 10.10.10.0/24   | 10.10.10.1    | poste attaquant |
| 20   | admin | 10.10.20.0/24   | 10.10.20.1    | Grafana, Loki, Mimir, Alloy |
| 100  | dmz   | 10.10.100.0/24  | 10.10.100.1   | load balancer, serveur web, bastion SSH |

Les VLANs sont appliques sur les ports OVS apres deploiement (voir `lab/scripts/post-deploy.sh`) :
ports d'acces tagges pour les noeuds, port trunk vers VyOS.

## Load balancer, domaines et PKI

Le noeud `lb` (HAProxy, 10.10.100.30) est le seul point d'entree HTTP(S) du lab. L'hote le joint
directement sur le reseau de gestion, a une adresse fixe (`mgmt-ipv4: 172.30.0.230`) : aucun port
n'est publie, car le DNAT de podman vers 127.0.0.1 ne fonctionne pas sur le pont pre-cree par le
Makefile. Il termine le TLS, redirige le HTTP vers le HTTPS et route selon le
nom d'hote :

| Domaine | Backend | Acces |
|---------|---------|-------|
| `apt.ctf.local` (et nom inconnu) | nginx `10.10.100.10:80` | tous |
| `grafana.ctf.local` | Grafana `10.10.20.10:3000` | VLAN admin et hote uniquement (403 sinon) |

Le certificat couvre les deux domaines et est signe par une CA racine locale auto-signee, generee par
`make pki` (`lab/scripts/pki.sh`, fichiers dans `lab/pki/`). La CA est creee une seule fois ; le
certificat serveur se renouvelle en supprimant `lab/pki/haproxy.pem`. Le poste attaquant fait
confiance a cette CA.

Il n'y a pas de serveur DNS : les enregistrements sont definis dans `lab/hosts.ctf` et ajoutes par
`post-deploy.sh` (`lab/scripts/hosts.sh`) directement aux `/etc/hosts` des conteneurs, avec les
adresses des VLANs, et de l'hote, avec les adresses de gestion (deux colonnes dans `lab/hosts.ctf`). Ils sont places entre deux marqueurs, ce qui rend
l'ajout idempotent et permet de les retirer proprement.

nginx n'est plus joignable qu'a travers HAProxy et journalise le vrai client grace a l'en-tete
`X-Forwarded-For` (`real_ip`). HAProxy envoie aussi ses propres logs a Alloy (label `app="haproxy"`).

## Politique de securite (pare-feu)

![Flux](schemas/out/flux-firewall.png)

Le pare-feu VyOS applique une politique de transit **par defaut en rejet**, avec des autorisations
explicites (fichier `lab/vyos/config.boot`) :

- users -> dmz : TCP 80, 443 vers le load balancer, TCP 22 vers le bastion ;
- dmz -> admin : syslog 1514 vers Alloy (10.10.20.13), et TCP 3000 de HAProxy vers Grafana ;
- admin -> tout : administration ;
- le trafic rejete est journalise (regle 900 avec `log`) et exploite par Grafana.

Le VLAN users n'a aucun acces direct au VLAN admin, et HAProxy refuse `grafana.ctf.local` aux
clients hors admin. Depuis la DMZ compromise, l'attaquant ne peut que pousser du syslog vers Alloy ;
seul le load balancer joint Grafana, et Loki et Mimir (API sans authentification) restent hors
d'atteinte.

Le NAT de sortie ne sert en pratique qu'au VLAN admin : aucune regle n'autorise users ou dmz vers
`eth0`.

## Monitoring

![Monitoring](schemas/out/monitoring.png)

La stack de supervision est integree au lab :

- **Alloy** recoit les logs en syslog (UDP/TCP 1514) depuis le serveur web, le bastion et VyOS, et
  en extrait les labels `app` (tag syslog) et `host` ;
- il pousse les logs vers **Loki**, ses metriques et celles de l'hote (`prometheus.exporter.unix`)
  vers **Mimir** ;
- **Grafana** expose un tableau de bord de securite et des regles d'alerte provisionnees.

Le serveur web envoie ses logs nginx directement en syslog ; le bastion les relaie avec rsyslog ;
VyOS envoie ses logs de pare-feu. Loki et Mimir stockent dans `lab/data/` (bind) : les donnees
survivent a `make destroy` pour l'analyse post-incident, avec une retention Loki de 72 h.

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
**flag 1**, le nom du compte du bastion et l'indication que son mot de passe se trouve dans le
paquet `apt-helper`.

### V2 - Depot apt avec paquet backdoore

`https://apt.ctf.local/debian/` est un vrai depot apt (`dists/bookworm/main`, `pool/`), utilisable par
`apt` : l'index `Release` est signe en GPG (`InRelease`, `Release.gpg`) et la cle publique est publiee
(`ctf-archive-keyring.gpg`). Il est construit par `lab/web/build-repo.sh` dans une etape de build
separee : la cle de signature n'est pas presente dans l'image nginx.

Le paquet `apt-helper_1.0` a ete remplace par une version dont le script `postinst` a ete backdoore.
La signature est valide, car c'est la chaine de construction elle-meme qui est compromise : signer le
depot ne protege pas contre ce scenario. L'`autoindex` sur `/debian/` facilite la decouverte.
L'analyse du paquet (`dpkg-deb -e`) est le seul moyen d'obtenir le mot de passe du compte de
service.

### V3 - Bastion SSH : identifiants faibles et privesc sudo (narratif CVE-2026-123158)

Le bastion Alpine (`lab/bastion/`) utilise un compte de service `deploy` dont le mot de passe est
embarque dans le paquet backdoore. Le **flag 2** se trouve dans son home.

Une regle sudo dangereuse (`lab/bastion/sudoers.d/ctf`) autorise `deploy` a lancer `find` en root
sans mot de passe. `find -exec` permet d'executer une commande arbitraire et de lire le **flag 3**
dans `/root/flag`.

## Emplacement des flags

| Flag | Emplacement | Vulnerabilite |
|------|-------------|---------------|
| 1 | `/var/www/secret/creds.txt` (web) | path traversal nginx |
| 2 | `/home/deploy/flag.txt` (bastion) | identifiants fuites |
| 3 | `/root/flag` (bastion) | privesc sudo find |
