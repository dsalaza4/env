{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.programs.agents.enable = lib.mkEnableOption "agents — the Claude desktop app with Claude Code settings";

  config = lib.mkIf config.programs.agents.enable {
    nixpkgs.config.allowUnfreePredicate = pkg: lib.getName pkg == "claude-desktop";

    home.packages = [ (pkgs.callPackage ./claude-desktop.nix { }) ];

    # `claude --desktop` only finds the app at /Applications/Claude.app.
    home.activation.claudeDesktopLink = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run ln -sfn "${config.home.homeDirectory}/Applications/Home Manager Apps/Claude.app" /Applications/Claude.app
    '';

    programs.claude-code = {
      enable = true;
      # Claude Desktop bundles its own Claude Code; keep only settings and skills.
      package = null;
    };
  };
}
