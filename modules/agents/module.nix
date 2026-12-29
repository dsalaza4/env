{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.agents;
in
{
  options.programs.agents = {
    enable = lib.mkEnableOption "agents — the Claude desktop app with Claude Code settings";

    skills = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "directory of Claude Code skills, one subdirectory each";
    };
  };

  config = lib.mkIf cfg.enable {
    nixpkgs.config.allowUnfreePredicate = pkg: lib.getName pkg == "claude-desktop";

    home.packages = [ (pkgs.callPackage ./claude-desktop.nix { }) ];

    programs.claude-code = {
      enable = true;
      # Claude Desktop bundles its own Claude Code; keep only settings and skills.
      package = null;
      skills = lib.mkIf (cfg.skills != null) cfg.skills;
    };
  };
}
