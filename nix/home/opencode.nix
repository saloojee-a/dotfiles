{
  config,
  lib,
  pkgs,
  ...
}: let
  dotfiles = "${config.home.homeDirectory}/dotfiles";
  piMcp = builtins.fromJSON (builtins.readFile ../../.pi/agent/mcp.json);
  # Match each boolean flag with or without =true, before or after positional arguments.
  withFlags = command:
    lib.concatMap (flag: lib.concatMap (arg: ["${command} ${arg}" "${command} * ${arg}"]) [flag "${flag}=true"]);
  # Native command rules cover common code writes, not arbitrary `gh api` requests.
  blockedCommands =
    [
      "sudo"
      "gh pr merge"
      "gh pr update-branch"
      "gh repo delete"
      "gh repo sync */*"
      "git commit"
      "git commit-tree"
      "git merge"
      "git rebase"
      "git cherry-pick"
      "git revert"
      "git am"
      "git pull"
      "git push"
      "jj commit"
      "jj ci"
      "jj new"
      "jj describe"
      "jj desc"
      "jj split"
      "jj squash"
      "jj rebase"
      "jj git push"
      "jj git pull"
    ]
    ++ withFlags "gh pr close" ["-d" "--delete-branch"]
    ++ withFlags "gh release delete" ["--cleanup-tag"]
    ++ withFlags "gh repo create" ["--push"];
in {
  # OpenCode itself is installed via Homebrew on macOS.
  xdg.configFile = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    "opencode/AGENTS.md".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/.pi/agent/AGENTS.md";
    "opencode/opencode.json".text = builtins.toJSON {
      "$schema" = "https://opencode.ai/config.json";
      default_agent = "plan";
      agents = {
        plan.model = "opencode-go/kimi-k3.1-pro";
        build.model = "opencode-go/deepseek-v4.1-flash";
      };
      formatter = false;
      mcp.servers.superlogical = {
        type = "remote";
        inherit (piMcp.mcpServers.superlogical) url;
      };
      policies =
        map (command: {
          action = "tool.use";
          resource = "shell:${command} *";
          effect = "deny";
        })
        blockedCommands;
    };
    # The opencode app rewrites this file in place when settings change, which
    # replaces the home-manager symlink. Nix stays the source of truth here.
    "opencode/cli.json" = {
      text = builtins.toJSON {
        "$schema" = "https://opencode.ai/v2/cli.json";
        theme.name = "tokyonight";
        theme.mode = "system";
        highlights = false;
        session.thinking = "hide";
        session.sidebar = "hide";
        tabs.mode = "off";
      };
      force = true;
    };
  };
}
