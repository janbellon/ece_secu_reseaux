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
            mermaid-cli
            yamllint
            shellcheck
            gnumake
          ];

          shellHook = ''
            export CLAB_RUNTIME=podman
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
        # Socket API utilise par containerlab.
        systemd.sockets.podman.wantedBy = [ "sockets.target" ];

        virtualisation.vswitch.enable = true;

        environment.systemPackages = with pkgs; [
          containerlab
          openvswitch
          iptables
          mermaid-cli
        ];

        boot.kernelModules = [ "openvswitch" "8021q" "veth" ];
      };
    };
}
