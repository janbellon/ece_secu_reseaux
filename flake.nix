{
  # Flake du lab CTF securite reseaux.
  # Fournit :
  #   - un devShell avec tous les outils de deploiement et d'attaque
  #   - un module NixOS qui active podman et openvswitch sur la machine hote
  description = "Lab CTF securite reseaux - Containerlab sur Podman";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
      in
      {
        # Shell de developpement : nix develop
        # Contient les outils de deploiement (containerlab, ovs, mmdc) et d'attaque (nmap...).
        devShells.default = pkgs.mkShell {
          name = "ctf-secu-reseaux";

          packages = with pkgs; [
            # Deploiement du lab
            containerlab          # orchestrateur de la topologie
            openvswitch           # fournit ovs-vsctl pour les VLANs
            podman                # runtime des conteneurs (si absent du systeme)

            # Compilation des schemas Mermaid -> PNG
            mermaid-cli           # fournit la commande mmdc

            # Construction du paquet .deb backdoore
            dpkg

            # Outils offensifs (partie attaque)
            nmap
            gobuster
            curl
            openssh
            netcat-gnu
            jq

            # Validation statique
            yamllint
            shellcheck
            gnumake
          ];

          # Variables utiles : containerlab doit cibler podman.
          shellHook = ''
            export CLAB_RUNTIME=podman
            echo "devShell CTF pret. Runtime containerlab : $CLAB_RUNTIME"
            echo "Commandes principales : make deploy | make attack | make schemas | make destroy"
          '';
        };
      })
    //
    {
      # Module NixOS a importer dans la configuration de la machine hote.
      # Active les prerequis systeme que le devShell seul ne peut pas fournir.
      nixosModules.ctf-lab = { config, pkgs, lib, ... }: {
        # Podman avec le socket API (requis par containerlab).
        virtualisation.podman = {
          enable = true;
          dockerCompat = true;            # fournit l'alias docker -> podman
          defaultNetwork.settings.dns_enabled = true;
        };
        # Active le socket podman.service pour l'API utilisee par containerlab.
        systemd.sockets.podman.wantedBy = [ "sockets.target" ];

        # Open vSwitch pour le switch VLAN du lab.
        virtualisation.vswitch.enable = true;

        # Outils disponibles au niveau systeme.
        environment.systemPackages = with pkgs; [
          containerlab
          openvswitch
          mermaid-cli
          dpkg
        ];

        # Modules noyau necessaires au datapath OVS et aux veth de containerlab.
        boot.kernelModules = [ "openvswitch" "8021q" "veth" ];
      };
    };
}
