{ pkgs, primaryUser, ... }:
{
  home-manager.users.${primaryUser.username} = {
    home = {
      stateVersion = "25.11";

      packages = with pkgs; [
        cf
        kubectl
        sops
        terraform
      ];
    };
    programs = {
      agents = {
        enable = true;
        skills = ./skills;
      };
      core.enable = true;
      git.settings.user = { inherit (primaryUser) name email; };
      keys = {
        enable = true;
        hosts = {
          "github.com".key = "github-work";
          "gitlab.com".key = "main";
        };
        signing = {
          key = "main";
          github = "github-work";
        };
      };
      terminal.enable = true;
    };
  };
}
