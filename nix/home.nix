{
  config,
  homeDirectory,
  pkgs,
  lib,
  username,
  ...
}: {
  imports = [
    ./home/fastfetch.nix
    ./home/pi-agent.nix
    ./home/opencode.nix
  ];
  home.username = username;
  home.homeDirectory = homeDirectory;
  home.stateVersion = "24.11";
  # Rolling nixpkgs and Home Manager can briefly diverge at branch-off.
  home.enableNixpkgsReleaseCheck = false;
  xdg.enable = true;

  # Adopt new defaults for stateVersion > 24.11
  gtk.gtk4.theme = null;

  programs.home-manager.enable = true;

  # Keep Nushell minimal; opt into individual integrations below.
  home.shell.enableNushellIntegration = false;

  # A fresh macOS login may not have XDG_CONFIG_HOME until env.nu loads it.
  home.file = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    "Library/Application Support/nushell/env.nu".text = ''
      source "${config.xdg.configHome}/nushell/env.nu"
    '';
    "Library/Application Support/nushell/config.nu".text = ''
      source "${config.xdg.configHome}/nushell/config.nu"
    '';
  };

  home.sessionVariables = {
    LC_ALL = "en_CA.UTF-8";
    LANG = "en_CA.UTF-8";
    EDITOR = "nvim";
    VISUAL = "nvim";
    COREPACK_ENABLE_AUTO_PIN = "0";
    PNPM_HOME = "$HOME/.local/share/pnpm";
    PNPM_CONFIG_STORE_DIR = "$HOME/.local/share/pnpm/store";
    COMPOSER_PHAR_PATH = "/run/current-system/sw/bin/composer";

    # Reuse vtsls's bundled TypeScript 5 SDK for embedded-language servers;
    # the system TypeScript 7 package does not include the JavaScript SDK.
    TYPESCRIPT_SDK = "${pkgs.vtsls}/lib/vtsls-language-server/packages/service/node_modules/typescript/lib";
  };

  home.sessionPath = [
    "$HOME/.local/share/pnpm/bin"
    "$HOME/.local/share/pnpm"
    "$HOME/.local/bin"
    "$HOME/.cargo/bin"
    "$HOME/google-cloud-sdk/bin"
    "$HOME/go/bin"
  ];

  programs = {
    aerospace = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (import ./home/aerospace.nix {inherit pkgs;});
    bat = import ./home/bat.nix {inherit pkgs;};
    eza = import ./home/eza.nix {inherit pkgs;};
    fzf = import ./home/fzf.nix {inherit pkgs;};
    ghostty = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (import ./home/ghostty.nix);
    git = import ./home/git.nix {inherit pkgs;};
    jujutsu = import ./home/jujutsu.nix {inherit pkgs;};
    nushell = import ./home/nushell.nix {inherit lib pkgs;};
    superfile = import ./home/superfile.nix;
    zoxide = (import ./home/zoxide.nix {inherit pkgs;}) // {enableNushellIntegration = true;};

    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
  };
}
