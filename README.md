# Challenge final - Securite Reseaux (CTF)

Lab CTF reseau deploye avec **Containerlab sur Podman**. Il comprend une infrastructure segmentee
(VLANs, pare-feu VyOS, switch Open vSwitch), une stack de supervision (Grafana / Loki / Mimir /
Alloy), des vulnerabilites volontaires et trois flags a recuperer.

Le projet couvre les trois volets de l'enonce :

1. **Defensif** - concevoir l'infrastructure, inserer des vulnerabilites, cacher les flags.
2. **Offensif** - decouvrir et recuperer les flags.
3. **Reponse a incident** - detecter, assurer la continuite, remedier.

Documentation detaillee dans [`docs/`](docs/index.md).

## Schema de l'infrastructure

![Topologie](docs/schemas/out/topologie.png)

Routeur sur un baton : VyOS route entre trois VLANs portes par un switch Open vSwitch.

| VLAN | Nom   | Sous-reseau     | Noeuds |
|------|-------|-----------------|--------|
| 10   | users | 10.10.10.0/24   | attacker |
| 20   | admin | 10.10.20.0/24   | grafana, loki, mimir, alloy |
| 100  | dmz   | 10.10.100.0/24  | web, bastion |

(Si l'image n'apparait pas, compiler les schemas : `make schemas`.)

## Prerequis

Sur la machine hote (NixOS recommande) :

- **Podman** avec le socket API actif (requis par containerlab) ;
- **Open vSwitch** (module noyau `openvswitch` charge) ;
- **Containerlab** ;
- l'image **VyOS >= 1.5** importee localement sous le tag `vyos:1.5`
  (voir la [doc containerlab VyOS](https://containerlab.dev/manual/kinds/vyosnetworks_vyos/)).

Le `flake.nix` fournit le tout :

```
nix develop            # devShell avec containerlab, ovs, iptables, mmdc...
```

Un module NixOS `nixosModules.ctf-lab` active podman et openvswitch sur la machine hote
(a importer dans la configuration systeme).

> Containerlab et OVS necessitent les droits root : le Makefile utilise `sudo` en lui transmettant le
> `PATH` courant, pour que les outils de `nix develop` restent accessibles en root. Podman doit venir
> du systeme (module `nixosModules.ctf-lab`), car containerlab passe par son socket.
> Les images custom sont construites dans le stockage root (`sudo podman`) pour etre vues par
> containerlab.

## Lancement

```
nix develop            # entre dans l'environnement
make deploy            # construit les images, cree l'OVS, deploie, applique VLANs + IP
```

Verification rapide :

```
make shell-attacker    # shell dans le poste attaquant
make attack            # enchaine la chaine d'attaque et affiche les trois flags
```

Acces aux interfaces, depuis l'hote uniquement (ports publies sur 127.0.0.1) :

- Grafana : http://localhost:3000 (`admin`, mot de passe genere au premier deploiement :
  `make grafana-password`)
- Web : http://localhost:8080
- Bastion : `ssh deploy@localhost -p 2222`

Les adresses IP, tags VLAN et filtres du reseau de gestion sont poses depuis l'hote apres le
deploiement. Ils sont perdus si un noeud redemarre : relancer alors `make post-deploy`.

Arret :

```
make destroy           # detruit le lab et supprime le pont OVS
make purge-data        # supprime aussi les logs Loki / metriques Mimir (lab/data/)
```

## Attaque et flags

Voir [`docs/02-attaque.md`](docs/02-attaque.md). Les scripts sont dans `attack/` et montes dans le
conteneur attacker sous `/opt/attack`.

Trois flags au format `flag{...}` : un sur le web (path traversal), un sur le bastion (identifiants
fuites), un en root (privesc sudo).

## Structuration du projet

```
flake.nix                 devShell + module NixOS (outils de deploiement)
Makefile                  deploiement, acces aux noeuds, compilation des schemas
README.md                 ce fichier
lab/
  ctf.clab.yml            topologie containerlab (podman)
  scripts/
    ovs-setup.sh          cree le pont OVS (avant deploiement)
    post-deploy.sh        VLANs, IP, isolation du reseau mgmt (apres deploiement)
  vyos/config.boot        routage, NAT, pare-feu VyOS
  web/                    serveur nginx + depot apt + paquet backdoore (Dockerfile, nginx.conf...)
  bastion/                bastion Alpine SSH (Dockerfile, sshd_config, sudoers, entrypoint)
  attacker/               poste offensif (Dockerfile)
  monitoring/
    grafana/              provisioning (datasources, dashboards, alertes) + dashboards
    loki/                 configuration Loki
    mimir/                configuration Mimir
    alloy/                configuration Alloy (collecteur syslog)
attack/
  01_recon.sh 02_enum_web.sh 03_exploit_web.sh 04_bastion.sh
  00_run_all.sh lib.sh wordlist.txt
docs/
  index.md                sommaire
  01-conception.md        conception de l'infra et vulnerabilites
  02-attaque.md           plan d'attaque
  03-reponse-incident.md  detection, PCA/PRA, remediation
  schemas/                sources Mermaid (.mmd) + PNG compiles (out/)
```

## Avertissement

Infrastructure volontairement vulnerable, a usage pedagogique uniquement. A deployer dans un
environnement isole (pas d'exposition sur un reseau de production ou public).
