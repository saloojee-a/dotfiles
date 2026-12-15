{
  description = "macOS workstation and headless NixOS development VM";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    rust-overlay.url = "github:oxalica/rust-overlay";
    rust-overlay.inputs.nixpkgs.follows = "nixpkgs";
    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    # Track Brew main because rolling cask definitions can require newer DSL features.
    nix-homebrew.inputs.brew-src.url = "github:Homebrew/brew";
    pi-nix.url = "github:sadjow/pi-nix";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs @ {
    self,
    nix-darwin,
    nixpkgs,
    nix-homebrew,
    home-manager,
    ...
  }: let
    configurationName = "mac";
    homeDirectory = "/Users/${username}";
    hostName = "omnx-mac";
    platform = "aarch64-darwin";
    username = "asaloojee";
  in {
    formatter = nixpkgs.lib.genAttrs [platform "aarch64-linux"] (
      system: nixpkgs.legacyPackages.${system}.alejandra
    );

    darwinConfigurations.${configurationName} = nix-darwin.lib.darwinSystem {
      specialArgs = {
        inherit homeDirectory hostName username;
        inherit inputs;
        piNix = inputs.pi-nix;
      };
      modules = [
        ./modules/shared.nix
        ./modules/homebrew.nix
        ./modules/macos-defaults.nix
        ./modules/fonts.nix
        ./modules/sketchybar.nix
        ({pkgs, ...}: {
          nix = {
            gc = {
              automatic = true;
              interval = {
                Hour = 3;
                Minute = 15;
                Weekday = 7;
              };
              options = "--delete-older-than 30d";
            };
            optimise.automatic = true;
          };
          networking = {
            computerName = hostName;
            hostName = hostName;
            localHostName = hostName;
          };
          nixpkgs.hostPlatform = platform;

          system.primaryUser = username;
          users.users.${username} = {
            name = username;
            home = homeDirectory;
            shell = pkgs.nushell;
          };

          security.pam.services.sudo_local.touchIdAuth = true;

          system.configurationRevision = self.rev or self.dirtyRev or null;
          system.stateVersion = 6;
        })
        nix-homebrew.darwinModules.nix-homebrew
        {
          nix-homebrew = {
            enable = true;
            enableRosetta = true;
            user = username;

            # Homebrew >=7.0.17 requires valid revisions for update-report.
            # Homebrew itself is Nix-managed, so before and after are identical.
            extraEnv = let
              brewRevision = inputs.nix-homebrew.inputs.brew-src.rev;
            in {
              HOMEBREW_UPDATE_BEFORE = brewRevision;
              HOMEBREW_UPDATE_AFTER = brewRevision;
            };
          };
        }
        home-manager.darwinModules.home-manager
      ];
    };

    nixosConfigurations.dev = nixpkgs.lib.nixosSystem {
      specialArgs = {
        inherit inputs username;
        homeDirectory = "/home/${username}";
        piNix = inputs.pi-nix;
      };
      modules = [
        home-manager.nixosModules.home-manager
        ./modules/shared.nix
        ./hosts/dev-vm
      ];
    };
  };
}
