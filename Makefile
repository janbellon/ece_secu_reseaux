# Containerlab et OVS demandent root : les images sont construites dans le
# stockage root pour etre visibles par containerlab.
# Les recettes sont en sh POSIX (pas de /bin/bash sur NixOS). sudo recoit le
# PATH courant, sinon les outils de la devShell nix sont introuvables en root.

SUDO        ?= sudo env "PATH=$(PATH)" CLAB_RUNTIME=podman
PODMAN      ?= $(SUDO) podman
CLAB        ?= $(SUDO) containerlab
OVS         ?= $(SUDO) ovs-vsctl
TOPO        := ctf.clab.yml
LABDIR      := lab
SCHEMADIR   := docs/schemas
MMDC        ?= mmdc

NODES := web bastion attacker grafana loki mimir alloy gw
GRAFANA_PASS_FILE := $(LABDIR)/.grafana-admin-password
DATADIR := $(LABDIR)/data

# Les cibles shell-% ne doivent pas etre declarees .PHONY, sinon make ignore
# la regle a motif.
.PHONY: help build ovs-up ovs-down deploy post-deploy destroy redeploy attack \
        schemas lint clean purge-data data-dirs grafana-password

help:
	@echo "Cibles disponibles :"
	@echo "  make build             Construit les images web, bastion, attacker"
	@echo "  make deploy            Construit, cree l'OVS, deploie le lab et applique VLANs/IP"
	@echo "  make post-deploy       Reapplique VLANs, IP et isolation mgmt (apres un redemarrage de noeud)"
	@echo "  make destroy           Detruit le lab et supprime le pont OVS (conserve les logs)"
	@echo "  make purge-data        Supprime les donnees Loki/Mimir"
	@echo "  make redeploy          destroy puis deploy"
	@echo "  make attack            Lance la chaine d'attaque depuis le noeud attacker"
	@echo "  make shell-<noeud>     Ouvre un shell dans un noeud ($(NODES))"
	@echo "  make grafana-password  Affiche le mot de passe admin de Grafana"
	@echo "  make schemas           Compile les schemas Mermaid en PNG"
	@echo "  make lint              yamllint + shellcheck"

build:
	$(PODMAN) build -t ctf/web:latest       $(LABDIR)/web
	$(PODMAN) build -t ctf/bastion:latest   $(LABDIR)/bastion
	$(PODMAN) build -t ctf/attacker:latest  $(LABDIR)/attacker

ovs-up:
	$(SUDO) $(LABDIR)/scripts/ovs-setup.sh

ovs-down:
	-$(OVS) del-br br-ctf

$(GRAFANA_PASS_FILE):
	@umask 077; head -c 24 /dev/urandom | base64 | tr -d '/+=' > $@
	@echo "Mot de passe Grafana genere dans $@"

grafana-password: $(GRAFANA_PASS_FILE)
	@cat $(GRAFANA_PASS_FILE)

# Loki et Mimir ne tournent pas avec le meme uid selon l'image : on ouvre les
# droits plutot que de dependre de l'uid.
data-dirs:
	mkdir -p $(DATADIR)/loki $(DATADIR)/mimir
	chmod 0777 $(DATADIR)/loki $(DATADIR)/mimir

deploy: build ovs-up data-dirs $(GRAFANA_PASS_FILE)
	cd $(LABDIR) && $(SUDO) GF_ADMIN_PASSWORD="$$(cat $(notdir $(GRAFANA_PASS_FILE)))" containerlab deploy -t $(TOPO)
	$(MAKE) post-deploy

post-deploy:
	$(SUDO) $(LABDIR)/scripts/post-deploy.sh

destroy:
	cd $(LABDIR) && $(CLAB) destroy -t $(TOPO) --cleanup || true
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
