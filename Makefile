# Containerlab et OVS demandent root : les images sont construites dans le
# stockage root pour etre visibles par containerlab.
# Les recettes sont en sh POSIX (pas de /bin/bash sur NixOS). sudo recoit le
# PATH courant, sinon les outils de la devShell nix sont introuvables en root.
# containerlab >= 0.78 n'a plus de runtime podman : il utilise son runtime
# docker, branche sur l'API compatible Docker du podman root.

PODMAN_SOCK ?= unix:///run/podman/podman.sock
SUDO        ?= sudo env "PATH=$(PATH)" DOCKER_HOST=$(PODMAN_SOCK)
PODMAN      ?= $(SUDO) podman
CLAB        ?= $(SUDO) containerlab
OVS         ?= $(SUDO) ovs-vsctl
TOPO        := ctf.clab.yml
LABDIR      := lab
SCHEMADIR   := docs/schemas
MMDC        ?= mmdc
# Ex. : make deploy CLAB_FLAGS=--log-level=debug
CLAB_FLAGS  ?=

NODES := lb web bastion attacker grafana loki mimir alloy gw
GRAFANA_PASS_FILE := $(LABDIR)/.grafana-admin-password
PKI_DIR := $(LABDIR)/pki
DATADIR := $(LABDIR)/data
VYOS_IMAGE := localhost/vyos:1.5
# Doivent correspondre au bloc mgmt de ctf.clab.yml.
MGMT_NET    := clab-ctf-mgmt
MGMT_BR     := br-clab-ctf
MGMT_SUBNET := 172.30.0.0/24
MGMT_GW     := 172.30.0.1

# Les cibles shell-% ne doivent pas etre declarees .PHONY, sinon make ignore
# la regle a motif.
.PHONY: help build ovs-up ovs-down deploy post-deploy destroy redeploy attack \
        schemas lint clean purge-data data-dirs grafana-password vyos-image check-images mgmt-up info pki

help:
	@echo "Cibles disponibles :"
	@echo "  make vyos-image ISO=f  Construit l'image VyOS a partir d'une ISO VyOS 1.5"
	@echo "  make pki               CA locale + certificat apt.ctf.local / grafana.ctf.local"
	@echo "  make build             Construit les images web, bastion, attacker"
	@echo "  make deploy            Construit, cree l'OVS, deploie le lab et applique VLANs/IP"
	@echo "  make info              Etat du lab : noeuds, ports OVS, adresses, acces"
	@echo "  make post-deploy       Reapplique VLANs, IP et isolation mgmt (apres un redemarrage de noeud)"
	@echo "  make destroy           Detruit le lab et supprime le pont OVS (conserve les logs)"
	@echo "  make purge-data        Supprime les donnees Loki/Mimir"
	@echo "  make redeploy          destroy puis deploy"
	@echo "  make attack            Lance la chaine d'attaque depuis le noeud attacker"
	@echo "  make shell-<noeud>     Ouvre un shell dans un noeud ($(NODES))"
	@echo "  make grafana-password  Affiche le mot de passe admin de Grafana"
	@echo "  make schemas           Compile les schemas Mermaid en PNG"
	@echo "  make lint              yamllint + shellcheck"

# Prefixe localhost/ explicite : sans lui, containerlab cherche docker.io/ctf/...
build:
	$(PODMAN) build -t localhost/ctf/web:latest       $(LABDIR)/web
	$(PODMAN) build -t localhost/ctf/bastion:latest   $(LABDIR)/bastion
	$(PODMAN) build -t localhost/ctf/attacker:latest  $(LABDIR)/attacker

# Pas d'image VyOS publique : on monte l'ISO puis son squashfs (lecture seule)
# et on importe le systeme de fichiers. $(wildcard) developpe le ~.
ISO_FILE = $(firstword $(wildcard $(ISO)))
vyos-image:
	@test -n "$(ISO_FILE)" || { echo "ISO introuvable : make vyos-image ISO=chemin/vers/vyos.iso"; exit 1; }
	$(SUDO) sh -c 'set -e; d=$$(mktemp -d); mkdir $$d/iso $$d/fs; \
	  trap "umount $$d/fs $$d/iso 2>/dev/null; rmdir $$d/fs $$d/iso $$d" EXIT; \
	  mount -o loop,ro "$(ISO_FILE)" $$d/iso; \
	  mount -o loop,ro -t squashfs $$d/iso/live/filesystem.squashfs $$d/fs; \
	  tar -C $$d/fs -c . | podman import --change CMD=/sbin/init - $(VYOS_IMAGE)'

check-images:
	@$(PODMAN) image exists $(VYOS_IMAGE) || { echo "Image $(VYOS_IMAGE) absente : make vyos-image ISO=..."; exit 1; }
	@case "$$(readlink -f /etc/hosts)" in /nix/store/*) \
	  echo "Attention : /etc/hosts en lecture seule, containerlab echouera au destroy"; \
	  echo "(make destroy nettoie quand meme). NixOS : environment.etc.hosts.mode = \"0644\"";; esac
	@command -v docker >/dev/null || { echo "Commande docker absente : containerlab l'utilise pour ouvrir le CLI VyOS."; \
	  echo "NixOS : virtualisation.podman.dockerCompat = true (inclus dans nixosModules.ctf-lab)"; exit 1; }
	@test -d /lib/modules || { echo "/lib/modules absent (monte par containerlab dans VyOS). NixOS : importer"; \
	  echo "nixosModules.ctf-lab, ou : sudo mkdir -p /lib && sudo ln -s /run/booted-system/kernel-modules/lib/modules /lib/modules"; exit 1; }

ovs-up:
	$(SUDO) $(LABDIR)/scripts/ovs-setup.sh

ovs-down:
	-$(OVS) del-br br-ctf

$(GRAFANA_PASS_FILE):
	@umask 077; head -c 24 /dev/urandom | base64 | tr -d '/+=' > $@
	@echo "Mot de passe Grafana genere dans $@"

grafana-password: $(GRAFANA_PASS_FILE)
	@cat $(GRAFANA_PASS_FILE)

# Genere une seule fois ; supprimer lab/pki/haproxy.pem pour renouveler le
# certificat serveur (la CA est conservee).
pki: $(PKI_DIR)/haproxy.pem

$(PKI_DIR)/haproxy.pem:
	$(LABDIR)/scripts/pki.sh $(PKI_DIR)

# Loki et Mimir ne tournent pas avec le meme uid selon l'image : on ouvre les
# droits plutot que de dependre de l'uid.
data-dirs:
	mkdir -p $(DATADIR)/loki $(DATADIR)/mimir
	chmod 0777 $(DATADIR)/loki $(DATADIR)/mimir

# netavark ne cree le pont qu'au premier conteneur, or containerlab le cherche
# des la creation du reseau : on cree reseau et pont a l'avance. Un pont
# existant est reutilise tel quel par netavark, sans adresse : on pose la
# passerelle. DNS podman inutile ici (containerlab passe par /etc/hosts).
mgmt-up:
	@cfg="$$($(PODMAN) network inspect $(MGMT_NET) -f '{{.NetworkInterface}} {{.DNSEnabled}}' 2>/dev/null)"; \
	if [ -z "$$cfg" ]; then \
	  $(PODMAN) network create --disable-dns --interface-name $(MGMT_BR) \
	    --subnet $(MGMT_SUBNET) --gateway $(MGMT_GW) $(MGMT_NET); \
	elif [ "$$cfg" != "$(MGMT_BR) false" ]; then \
	  echo "Le reseau $(MGMT_NET) existe avec une autre configuration ($$cfg) : lancer make destroy"; exit 1; \
	fi
	$(SUDO) sh -c 'ip link show $(MGMT_BR) >/dev/null 2>&1 || ip link add $(MGMT_BR) type bridge; \
	  ip addr replace $(MGMT_GW)/$(lastword $(subst /, ,$(MGMT_SUBNET))) dev $(MGMT_BR); \
	  ip link set $(MGMT_BR) up'

deploy: check-images pki build ovs-up mgmt-up data-dirs $(GRAFANA_PASS_FILE)
	cd $(LABDIR) && $(SUDO) GF_ADMIN_PASSWORD="$$(cat $(notdir $(GRAFANA_PASS_FILE)))" containerlab deploy $(CLAB_FLAGS) -t $(TOPO)
	$(MAKE) post-deploy

post-deploy:
	$(SUDO) $(LABDIR)/scripts/post-deploy.sh

info:
	@$(SUDO) $(LABDIR)/scripts/info.sh

destroy:
	cd $(LABDIR) && $(CLAB) destroy -t $(TOPO) --cleanup || true
	-$(SUDO) sh -c 'rm -f /var/run/netns/clab-ctf-*'
	-$(SUDO) $(LABDIR)/scripts/hosts.sh del /etc/hosts
	-$(PODMAN) network rm -f $(MGMT_NET)
	-$(SUDO) ip link del $(MGMT_BR) 2>/dev/null
	$(MAKE) ovs-down

purge-data:
	$(SUDO) rm -rf $(DATADIR)

redeploy: destroy deploy

attack:
	$(PODMAN) exec -it clab-ctf-attacker bash -lc '/opt/attack/00_run_all.sh'

shell-%:
	$(PODMAN) exec -it clab-ctf-$* sh -lc 'command -v bash >/dev/null && exec bash || exec sh'

schemas:
	@mkdir -p $(SCHEMADIR)/out
	@for f in $(SCHEMADIR)/*.mmd; do \
	  name=$$(basename $$f .mmd); \
	  echo "Compilation $$name"; \
	  $(MMDC) -i $$f -o $(SCHEMADIR)/out/$$name.png -p $(SCHEMADIR)/puppeteer-config.json || exit 1; \
	done

lint:
	yamllint -d relaxed $(LABDIR)/$(TOPO) $(LABDIR)/monitoring
	shellcheck -x $(LABDIR)/scripts/*.sh $(LABDIR)/*/*.sh attack/*.sh

clean:
	rm -f $(SCHEMADIR)/out/*.png
