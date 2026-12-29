{ pkgs, primaryUser, ... }:
{
  home-manager.users.${primaryUser.username} = {
    home = {
      stateVersion = "25.11";

      packages = with pkgs; [
        google-chrome
        opentofu
      ];
    };
    programs = {
      agents.enable = true;
      core.enable = true;
      git.settings.user = { inherit (primaryUser) name email; };
      keys = {
        enable = true;
        hosts = {
          "github.com".key = "main";
          "gitlab.com".key = "main";
        };
        signing.key = "main";
      };
      terminal.enable = true;
    };
  };
}
