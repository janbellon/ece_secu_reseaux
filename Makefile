# Makefile global du lab CTF securite reseaux.
# Deploiement du lab, acces aux noeuds, compilation des schemas.
#
# Containerlab et OVS necessitent les droits root : les cibles concernees utilisent sudo.
# Les images sont construites dans le stockage root pour etre vues par containerlab (sudo).

SHELL := /bin/bash

# Runtime containerlab.
export CLAB_RUNTIME := podman

# Outils (surchargeables).
PODMAN      ?= sudo podman
CLAB        ?= sudo -E containerlab
OVS         ?= sudo ovs-vsctl
TOPO        := ctf.clab.yml
LABDIR      := lab
SCHEMADIR   := docs/schemas
MMDC        ?= mmdc

NODES := web bastion attacker grafana loki mimir alloy gw

.PHONY: help build ovs-up ovs-down deploy post-deploy destroy redeploy attack schemas lint clean $(addprefix shell-,$(NODES))

help:
	@echo "Cibles disponibles :"
	@echo "  make build        Construit les images web, bastion, attacker"
	@echo "  make deploy       Construit, cree l'OVS, deploie le lab et applique VLANs/IP"
	@echo "  make destroy      Detruit le lab et supprime le pont OVS"
	@echo "  make redeploy     destroy puis deploy"
	@echo "  make attack       Lance la chaine d'attaque depuis le noeud attacker"
	@echo "  make shell-web    Ouvre un shell dans un noeud (web, bastion, attacker, gw, grafana...)"
	@echo "  make schemas      Compile les schemas Mermaid en PNG (mmdc)"
	@echo "  make lint         Verifie la syntaxe (yaml, shell)"

# --- Construction des images custom ---
build:
	$(PODMAN) build -t ctf/web:latest       $(LABDIR)/web
	$(PODMAN) build -t ctf/bastion:latest   $(LABDIR)/bastion
	$(PODMAN) build -t ctf/attacker:latest  $(LABDIR)/attacker

# --- Open vSwitch ---
ovs-up:
	sudo $(LABDIR)/scripts/ovs-setup.sh

ovs-down:
	-$(OVS) del-br br-ctf

# --- Deploiement ---
deploy: build ovs-up
	cd $(LABDIR) && $(CLAB) deploy -t $(TOPO)
	$(MAKE) post-deploy

post-deploy:
	sudo $(LABDIR)/scripts/post-deploy.sh

destroy:
	cd $(LABDIR) && $(CLAB) destroy -t $(TOPO) --cleanup || true
	$(MAKE) ovs-down

redeploy: destroy deploy

# --- Attaque ---
attack:
	$(PODMAN) exec -it clab-ctf-attacker bash -lc '/opt/attack/00_run_all.sh'

# --- Acces aux noeuds (make shell-web, shell-bastion, ...) ---
shell-%:
	$(PODMAN) exec -it clab-ctf-$* sh -lc 'bash || sh'

# --- Schemas Mermaid -> PNG ---
schemas:
	@mkdir -p $(SCHEMADIR)/out
	@for f in $(SCHEMADIR)/*.mmd; do \
	  name=$$(basename $$f .mmd); \
	  echo "Compilation $$name"; \
	  $(MMDC) -i $$f -o $(SCHEMADIR)/out/$$name.png -p $(SCHEMADIR)/puppeteer-config.json; \
	done

# --- Validation statique ---
lint:
	@command -v yamllint >/dev/null && yamllint -d relaxed $(LABDIR)/$(TOPO) || echo "yamllint absent"
	@for s in $(LABDIR)/scripts/*.sh attack/*.sh $(LABDIR)/*/*.sh; do \
	  bash -n $$s && echo "OK $$s"; \
	done

clean:
	rm -f $(SCHEMADIR)/out/*.png
