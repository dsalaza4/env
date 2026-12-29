{
  config,
  lib,
  ...
}:
{
  options.programs.terminal.enable = lib.mkEnableOption "terminal — zsh with Starship and a Terminal.app profile";

  config = lib.mkIf config.programs.terminal.enable {
    targets.darwin.defaults."com.apple.Terminal" = {
      "Default Window Settings" = "env";
      "Startup Window Settings" = "env";
    };

    # `targets.darwin.defaults` would replace every other profile. With no colors
    # set, this one follows the macOS light and dark appearance.
    home.activation.terminalProfile = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run /usr/bin/defaults write com.apple.Terminal "Window Settings" -dict-add env "$(cat ${./env.terminal})"
    '';

    programs = {
      starship = {
        enable = true;
        settings = {
          add_newline = true;
          direnv.disabled = false;
          git_metrics.disabled = false;
          nix_shell.disabled = true;
          nodejs.disabled = true;
        };
      };

      zsh = {
        enable = true;
        enableCompletion = true;
        autosuggestion.enable = true;
        syntaxHighlighting.enable = true;
        sessionVariables = {
          # awscli2 pipes every command through less unless this is empty
          AWS_PAGER = "";
          EDITOR = "vim";
        };
        oh-my-zsh = {
          enable = true;
          plugins = [ "git" ];
        };
        initContent = ''
          if test -f "$HOME/.zshrc.profile"; then
            source "$HOME/.zshrc.profile"
          fi
        '';
      };
    };
  };
}
