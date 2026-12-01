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

## Deploiement

### Prerequis communs

Quelle que soit la distribution, l'hote doit fournir :

- **Podman** (rootful) avec le socket API actif. Containerlab (>= 0.78) n'a plus de runtime podman :
  il utilise son runtime docker, branche sur l'API compatible Docker de podman
  (`DOCKER_HOST=unix:///run/podman/podman.sock`, fixe par le Makefile) ;
- une commande **`docker`** (containerlab l'appelle pour ouvrir le CLI VyOS) : le paquet
  `podman-docker` / l'option `dockerCompat` suffit, Docker Engine n'est pas necessaire ;
- **Open vSwitch** (service actif, modules noyau `openvswitch` et `8021q` charges) ;
- **Containerlab** >= 0.78 ;
- `iptables`, `iproute2`, `openssl`, `make` ;
- l'image **VyOS 1.5** (`localhost/vyos:1.5`). Il n'en existe pas de publique : telecharger une ISO
  VyOS 1.5 (rolling, https://vyos.net/get/nightly-builds/) puis `make vyos-image ISO=vyos.iso`, qui
  importe son systeme de fichiers dans podman.

> Containerlab et OVS necessitent les droits root : le Makefile utilise `sudo` en lui transmettant le
> `PATH` courant (outils installes hors de `/usr/bin` toujours accessibles en root). Les images
> custom sont construites dans le stockage root (`sudo podman`) pour etre vues par containerlab.

### 1. Linux (Debian / Ubuntu)

Cible : Debian 13 (trixie) ou Ubuntu 24.04 (procedure non encore validee sur une machine reelle).
Debian 12 fournit un podman 4.3 ancien : preferer une distribution plus recente.

**Paquets** :

```
sudo apt update
sudo apt install -y podman podman-docker netavark aardvark-dns \
  openvswitch-switch iptables iproute2 openssl make git curl
```

Verifier que podman utilise bien netavark (le Makefile cree le reseau de gestion avec
`--interface-name`) :

```
sudo podman info --format '{{.Host.NetworkBackend}}'    # doit afficher : netavark
```

**Containerlab** (script officiel, ou depot apt `https://netdevops.fury.site/apt/`) :

```
bash -c "$(curl -sL https://get.containerlab.dev)"
containerlab version                                     # >= 0.78
```

**Services et modules noyau** :

```
sudo systemctl enable --now podman.socket openvswitch-switch
printf 'openvswitch\n8021q\n' | sudo tee /etc/modules-load.d/ctf-lab.conf
sudo modprobe -a openvswitch 8021q
```

Verifier : `systemctl status podman.socket openvswitch-switch`, `ls -l /run/podman/podman.sock`
et `sudo ovs-vsctl show`.

**Outils optionnels** : `sudo apt install yamllint shellcheck` pour `make lint`, et
`sudo npm install -g @mermaid-js/mermaid-cli` pour `make schemas` (les PNG sont deja versionnes).

**Image VyOS** :

```
make vyos-image ISO=~/Telechargements/vyos-1.5-rolling-amd64.iso
```

Ensuite, depuis la racine du depot :

```
export DOCKER_HOST=unix:///run/podman/podman.sock   # pour lancer containerlab a la main
make deploy
```

> Si Docker Engine est deja installe, le desactiver (`sudo systemctl disable --now docker.socket
> docker`) : le paquet `podman-docker` le remplace, et les regles iptables de Docker (politique
> `FORWARD` a `DROP`) peuvent bloquer le trafic des ponts du lab.

### 2. NixOS

Le `flake.nix` fournit un devShell avec les clients (containerlab, ovs, iptables, openssl, mmdc,
yamllint, shellcheck) :

```
nix develop
```

Le devShell ne fournit que les clients. Les services (podman avec son socket, Open vSwitch) doivent
tourner sur l'hote : importer le module `nixosModules.ctf-lab` dans la configuration NixOS. Podman
doit venir du systeme, car containerlab passe par son socket.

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

Ensuite :

```
nix develop            # entre dans l'environnement
make vyos-image ISO=chemin/vers/vyos.iso
make deploy
```

## Lancement

```
make deploy            # PKI si absente, images, OVS, deploiement, VLANs + IP
```

`make deploy` verifie d'abord les prerequis (image VyOS, commande `docker`, `/lib/modules`,
`/etc/hosts` modifiable), puis lance `make pki` au besoin : CA racine dans `lab/pki/ca.crt`
(generee une fois) et certificat HAProxy pour les deux domaines. Ce repertoire contient des cles
privees et n'est pas versionne.

Verification rapide :

```
make info              # noeuds, ports OVS, adresses, acces et mot de passe Grafana
make shell-attacker    # shell dans le poste attaquant
make attack            # enchaine la chaine d'attaque et affiche les trois flags
```

Les domaines du lab sont listes dans `lab/hosts.ctf`. `make post-deploy` les ajoute directement
aux `/etc/hosts` : dans chaque conteneur avec les adresses des VLANs, et sur l'hote avec les adresses
du reseau de gestion (172.30.0.230 pour le load balancer, 172.30.0.220 pour le bastion, fixees par
`mgmt-ipv4`). `make destroy` les retire de l'hote. Sur NixOS, un `nixos-rebuild` regenere
`/etc/hosts` et efface ces entrees : relancer alors `make post-deploy`.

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
