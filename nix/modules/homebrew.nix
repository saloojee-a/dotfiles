{...}: {
  homebrew = {
    enable = true;
    taps = ["anomalyco/tap"];
    brews = [
      {
        name = "devvmhq/tap/devvm";
        trusted = true;
      }
      "hunk"
      "lima"
      "mas"
      "mole"
      "opencode"
      "openssl@4"
      "vite-plus"
    ];

    # Ownership rule:
    # - Nix owns CLI/dev tooling and open fonts, except devvm and Hunk (Homebrew)
    # - Homebrew owns GUI/macOS apps + proprietary font exceptions
    casks = [
      # GUI/macOS apps
      "adobe-creative-cloud"
      "anomalyco/tap/hex"
      "blender"
      "brave-origin@nightly"
      "docker-desktop"
      "figma"
      "ghostty"
      "handbrake-app"
      "mos"
      "obsidian"
      "paper-design"
      "proton-drive"
      "protonvpn"
      "raycast"
      "sf-symbols"
      "slack"
      "tailscale-app"
      "utm"
      "zoom"

      # Font exceptions kept in Homebrew (not managed by nixpkgs)
      "font-sf-mono"
      "font-sf-pro"
    ];

    masApps = {
      # "Yoink" = 457622435;
      # "PDFgear" = 6469021132;
    };

    onActivation = {
      # nix-homebrew's placeholder update revisions are rejected by current Homebrew.
      autoUpdate = false;
      cleanup = "zap";
      upgrade = true;
    };
  };
}
