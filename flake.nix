{
  description = "Unified NixOS and nix-darwin configurations";

  inputs = {
    # We use the platform-specific nixpkgs input so we can update each independently.
    # Often nixos target has dependencies that dont build successfully on darwin.
    # Both track the same upstream, but stay separately pinned/updated.
    nixpkgs.url = "https://flakehub.com/f/DeterminateSystems/nixpkgs-weekly/0.1";
    nixpkgs-darwin.url = "https://flakehub.com/f/DeterminateSystems/nixpkgs-weekly/0.1";

    nix-darwin.url = "github:nix-darwin/nix-darwin";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs-darwin";

    # Two home-manager inputs so each can be pinned/updated independently
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    home-manager-darwin.url = "github:nix-community/home-manager";
    home-manager-darwin.inputs.nixpkgs.follows = "nixpkgs-darwin";

    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    # Darwin homebrew inputs
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
    # Custom taps
    homebrew-luckypipewrench-tap = {
      url = "github:luckypipewrench/homebrew-tap";
      flake = false;
    };

    ponytail.url = "github:DietrichGebert/ponytail";
    ponytail.flake = false;

    nur.url = "github:nix-community/NUR";

    colibri-social.url = "github:colibri-social/colibri.social";

    albedo.url = "git+https://tangled.org/okami.mom/albedo";

    arctis-sound-manager = {
      url = "github:loteran/Arctis-Sound-Manager?dir=nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-darwin,
      nix-darwin,
      home-manager,
      home-manager-darwin,
      sops-nix,
      ponytail,
      nur,
      colibri-social,
      albedo,
      arctis-sound-manager,
      nix-homebrew,
      homebrew-core,
      homebrew-cask,
      homebrew-luckypipewrench-tap,
    }:
    let
      # Helper function to create a system configuration
      # hostname is automatically derived from the attribute name
      mkSystem =
        hostname:
        {
          username,
          system,
          isWorkDevice,
          gitConfig ? { },
        }:
        let
          # we cant rely on pkgs.stdenv.hostPlatform.isDarwin here yet
          isDarwin = nixpkgs.lib.hasSuffix "-darwin" system;

          # Common configuration shared across all systems
          commonConfig =
            { pkgs, ... }:
            {
              # Allow unfree packages
              nixpkgs.config.allowUnfree = true;

              nixpkgs.overlays = [ nur.overlays.default ];

              # Allow already installed version
              nixpkgs.config.permittedInsecurePackages = [
                "electron-39.8.10"
              ];

              # Enable flakes
              nix.settings = {
                trusted-users = [
                  "root"
                  username
                ];
                experimental-features = [
                  "nix-command"
                  "flakes"
                ];
                download-buffer-size = 524288000; # 500 MiB
              };

              # Clean up nix store and remove old generations automatically
              nix.gc = {
                automatic = true;
                options = "--delete-older-than 30d";
              }
              // (
                if pkgs.stdenv.hostPlatform.isDarwin then
                  # On macbook try to run daily since trigger is fire and forget
                  # so it would not run when device is off
                  {
                    interval = {
                      Hour = 16;
                      Minute = 0;
                    };
                  }
                else
                  # On nixOS, this will run the next time the device is on after this was triggered
                  # so weekly is fine
                  {
                    dates = "weekly";
                  }
              );

              # Optimize the Nix store periodically
              nix.optimise.automatic = true;
            };

          # User configuration
          userConfig =
            { pkgs, ... }:
            {
              users.users.${username} =
                if pkgs.stdenv.hostPlatform.isDarwin then
                  {
                    name = username;
                    home = "/Users/${username}";
                  }
                else
                  {
                    isNormalUser = true;
                    uid = 1000; # Standard first user ID
                    group = "users"; # This maps to GID 100 on NixOS
                    description = username;
                    extraGroups = [
                      "networkmanager"
                      "wheel"
                      "audio"
                      "docker"
                    ];
                    shell = pkgs.zsh;
                    ignoreShellProgramCheck = true;
                    packages = [ ];
                  };
            };

        in
        if isDarwin then
          nix-darwin.lib.darwinSystem {
            inherit system;
            specialArgs = {
              inherit
                username
                isWorkDevice
                gitConfig
                ponytail
                homebrew-core
                homebrew-cask
                homebrew-luckypipewrench-tap
                colibri-social
                albedo
                ;
            };
            modules = [
              commonConfig
              userConfig
              ./home-manager
              home-manager-darwin.darwinModules.home-manager
              sops-nix.darwinModules.sops
              ./sops
              ./nix-cache
              ./nix-cache/darwin-push.nix
              ./darwin
              nix-homebrew.darwinModules.nix-homebrew
              {
                networking.hostName = hostname;
                # Required by nix-darwin for options like homebrew.enable
                system.primaryUser = username;
                system.stateVersion = 6;
                nixpkgs.hostPlatform = system;
              }
            ];
          }
        else
          nixpkgs.lib.nixosSystem {
            inherit system;
            specialArgs = {
              inherit
                system
                username
                isWorkDevice
                gitConfig
                hostname
                ponytail
                colibri-social
                albedo
                ;
            };
            modules = [
              commonConfig
              userConfig
              ./home-manager
              home-manager.nixosModules.home-manager
              arctis-sound-manager.nixosModules.default
              sops-nix.nixosModules.sops
              ./sops
              ./nix-cache
              ./nix-cache/linux-push.nix
              ./nixos
              {
                networking.hostName = hostname;
                system.stateVersion = "25.05";
              }
            ];
          };
    in
    {
      darwinConfigurations =
        nixpkgs.lib.mapAttrs
          (hostname: cfg: mkSystem hostname (cfg // { system = cfg.system or "aarch64-darwin"; }))
          {
            # Personal MacBook Pro
            "Big-M1ac" = {
              username = "basti";
              isWorkDevice = false;
            };

            # Work MacBook Pro @liqid
            "Sebastian-Di-Luzio-MacBook-Pro-MBP-L1682" = {
              username = "sebastian.diluzio";
              isWorkDevice = true;
              gitConfig = {
                email = "sebastian.diluzio@liqid.de";
              };
            };
          };

      nixosConfigurations =
        nixpkgs.lib.mapAttrs
          (hostname: cfg: mkSystem hostname (cfg // { system = cfg.system or "x86_64-linux"; }))
          {
            # Personal gaming PC
            "nixos" = {
              username = "basti";
              isWorkDevice = false;
            };
          };

      # `nix run .#update`: bumps hand-pinned packages by running every update.sh under home-manager/.
      apps = nixpkgs.lib.genAttrs [ "aarch64-darwin" "x86_64-linux" ] (sys: {
        update = {
          type = "app";
          program = nixpkgs.lib.getExe (
            nixpkgs.legacyPackages.${sys}.writeShellApplication {
              name = "update";
              runtimeInputs = with nixpkgs.legacyPackages.${sys}; [
                git
                gh
                gnused
                gnugrep
              ];
              text = ''
                cd "$(git rev-parse --show-toplevel)"
                find home-manager -name update.sh -print0 | sort -z |
                  while IFS= read -r -d "" script; do
                    echo "==> $script"
                    "$script"
                  done
              '';
            }
          );
        };
      });

      formatter = nixpkgs.lib.genAttrs [ "aarch64-darwin" "x86_64-linux" ] (
        sys:
        nixpkgs.legacyPackages.${sys}.nixfmt-tree.override {
          # Auto-generated by nixos-generate-config; don't reformat it.
          settings.excludes = [ "nixos/hardware/**" ];
        }
      );
    };
}
