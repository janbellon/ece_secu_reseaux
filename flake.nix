{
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
        # Les outils offensifs sont dans le conteneur attacker, pas sur l'hote.
        # podman vient du systeme (module ci-dessous) : containerlab utilise son socket.
        devShells.default = pkgs.mkShell {
          name = "ctf-secu-reseaux";

          packages = with pkgs; [
            containerlab
            openvswitch
            iptables       # filtrage de eth0 dans les noeuds (post-deploy.sh)
            openssl        # make pki
            mermaid-cli
            yamllint
            shellcheck
            gnumake
          ];

          shellHook = ''
            # containerlab n'a plus de runtime podman : API Docker du socket podman.
            export DOCKER_HOST=unix:///run/podman/podman.sock
            echo "make deploy | make attack | make destroy"
          '';
        };
      })
    //
    {
      # Prerequis systeme de l'hote, a importer dans sa configuration NixOS.
      nixosModules.ctf-lab = { config, pkgs, lib, ... }: {
        virtualisation.podman = {
          enable = true;
          dockerCompat = true;
          defaultNetwork.settings.dns_enabled = true;
        };
        # API compatible Docker utilisee par containerlab (runtime docker).
        systemd.sockets.podman.wantedBy = [ "sockets.target" ];
        virtualisation.podman.dockerSocket.enable = true;

        virtualisation.vswitch.enable = true;

        environment.systemPackages = with pkgs; [
          containerlab
          openvswitch
          iptables
          mermaid-cli
        ];

        boot.kernelModules = [ "openvswitch" "8021q" "veth" ];

        # containerlab ecrit ses entrees dans /etc/hosts (deploy/destroy) : copie
        # modifiable au lieu d'un lien vers le store, regeneree a chaque rebuild.
        # post-deploy.sh y ajoute aussi les domaines du lab (lab/hosts.ctf).
        environment.etc.hosts.mode = "0644";

        # containerlab monte /lib/modules dans VyOS, chemin absent sur NixOS.
        systemd.tmpfiles.rules = [
          "L+ /lib/modules - - - - /run/booted-system/kernel-modules/lib/modules"
        ];
      };
    };
}
