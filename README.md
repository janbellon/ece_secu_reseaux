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
| 100  | dmz   | 10.10.100.0/24  | lb (HAProxy), web, bastion |

Un load balancer HAProxy (`lb`) termine le TLS et sert deux domaines : `apt.ctf.local` (depot apt
sur nginx) et `grafana.ctf.local` (reserve au VLAN admin et a l'hote). Les certificats viennent
d'une PKI locale auto-signee (`make pki`).

(Si l'image n'apparait pas, compiler les schemas : `make schemas`.)

## Prerequis

Sur la machine hote (NixOS recommande) :

- **Podman** avec le socket API actif. Containerlab (>= 0.78) n'a plus de runtime podman : il
  utilise son runtime docker, branche sur l'API compatible Docker de podman
  (`DOCKER_HOST=unix:///run/podman/podman.sock`, fixe par le Makefile) ;
- **Open vSwitch** (module noyau `openvswitch` charge) ;
- **Containerlab** ;
- l'image **VyOS 1.5** (`localhost/vyos:1.5`). Il n'en existe pas de publique : telecharger une ISO
  VyOS 1.5 (rolling, https://vyos.net/get/nightly-builds/) puis `make vyos-image ISO=vyos.iso`, qui
  importe son systeme de fichiers dans podman.

Le `flake.nix` fournit le tout :

```
nix develop            # devShell avec containerlab, ovs, iptables, mmdc...
```

Le devShell ne fournit que les clients. Les services (podman avec son socket, Open vSwitch) doivent
tourner sur l'hote : importer le module `nixosModules.ctf-lab` dans la configuration NixOS.

```nix
# flake.nix de la machine
inputs.ctf-lab.url = "path:/chemin/vers/ece_secu_reseaux";
# ...
nixosConfigurations.<machine> = nixpkgs.lib.nixosSystem {
  modules = [ ./configuration.nix inputs.ctf-lab.nixosModules.ctf-lab ];
};
```

ou, sans flake, ajouter dans `configuration.nix` :

```nix
virtualisation.vswitch.enable = true;
virtualisation.podman.enable = true;
virtualisation.podman.dockerSocket.enable = true;
virtualisation.podman.dockerCompat = true;   # commande docker, utilisee par containerlab
boot.kernelModules = [ "openvswitch" "8021q" ];
# containerlab et le lab ecrivent dans /etc/hosts (en lecture seule par defaut sur NixOS)
environment.etc.hosts.mode = "0644";
# containerlab monte /lib/modules dans VyOS
systemd.tmpfiles.rules = [ "L+ /lib/modules - - - - /run/booted-system/kernel-modules/lib/modules" ];
```

puis `sudo nixos-rebuild switch` et verifier `systemctl status ovsdb vswitchd podman.socket`.

> Containerlab et OVS necessitent les droits root : le Makefile utilise `sudo` en lui transmettant le
> `PATH` courant, pour que les outils de `nix develop` restent accessibles en root. Podman doit venir
> du systeme (module `nixosModules.ctf-lab`), car containerlab passe par son socket.
> Les images custom sont construites dans le stockage root (`sudo podman`) pour etre vues par
> containerlab.

## Lancement

```
nix develop            # entre dans l'environnement
make deploy            # PKI si absente, images, OVS, deploiement, VLANs + IP
```

`make deploy` lance `make pki` au besoin : CA racine dans `lab/pki/ca.crt` (generee une fois) et
certificat HAProxy pour les deux domaines. Ce repertoire contient des cles privees et n'est pas
versionne.

Verification rapide :

```
make info              # noeuds, ports OVS, adresses, acces et mot de passe Grafana
make shell-attacker    # shell dans le poste attaquant
make attack            # enchaine la chaine d'attaque et affiche les trois flags
```

Les domaines du lab sont listes dans `lab/hosts.ctf`. `make post-deploy` les ajoute directement
aux `/etc/hosts` : dans chaque conteneur avec les adresses des VLANs, et sur l'hote avec les adresses
du reseau de gestion (172.30.0.230 pour le load balancer, 172.30.0.220 pour le bastion, fixees par
`mgmt-ipv4`). `make destroy` les retire de l'hote. Un `nixos-rebuild` regenere `/etc/hosts` et efface ces
entrees : relancer alors `make post-deploy`.

Acces depuis l'hote uniquement, directement par le reseau de gestion (aucun port publie), une fois
`lab/pki/ca.crt` importee dans le navigateur (sinon avertissement de certificat) :

- Grafana : https://grafana.ctf.local (`admin`, mot de passe genere au premier deploiement :
  `make grafana-password`)
- Depot apt : https://apt.ctf.local
- Bastion : `ssh deploy@bastion.ctf.local`

En ligne de commande : `curl --cacert lab/pki/ca.crt https://apt.ctf.local/`.

Utiliser le depot depuis une machine Debian du lab (la CA doit etre de confiance) :

```
curl -fsSL https://apt.ctf.local/debian/ctf-archive-keyring.gpg -o /etc/apt/keyrings/ctf.gpg
echo "deb [signed-by=/etc/apt/keyrings/ctf.gpg] https://apt.ctf.local/debian bookworm main" \
  > /etc/apt/sources.list.d/ctf.list
apt update && apt install apt-helper
```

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
    pki.sh                CA locale + certificat HAProxy (make pki)
    info.sh               etat du lab (make info)
  lb/haproxy.cfg          load balancer : TLS, apt.ctf.local, grafana.ctf.local
  vyos/config.boot        routage, NAT, pare-feu VyOS
  web/                    nginx + depot apt signe + paquet backdoore (build-repo.sh, nginx.conf...)
  bastion/                bastion Alpine SSH (Dockerfile, sshd_config, sudoers, entrypoint)
  attacker/               poste offensif (Dockerfile, hosts, confiance dans la CA)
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
