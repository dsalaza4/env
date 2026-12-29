{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.programs.core.enable = lib.mkEnableOption "core — command-line tools, git, direnv and containers";

  config = lib.mkIf config.programs.core.enable {
    home.packages = with pkgs; [
      awscli2
      bat
      cargo-dist
      coreutils
      docker-client
      gh
      glab
      gnugrep
      htop
      jq
      just
      nodejs-slim
      pnpm
      python313
      rustup
      tree
      unzip
      wget
      yq
      zoom-us
    ];

    programs = {
      direnv = {
        enable = true;
        enableZshIntegration = true;
        nix-direnv.enable = true;
      };
      git.enable = true;
    };

    services.colima = {
      enable = true;
      profiles.default = {
        isActive = true;
        isService = true;
        setDockerHost = true;
      };
    };
  };
}
