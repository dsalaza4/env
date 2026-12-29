{
  lib,
  pkgs,
  primaryUser,
  ...
}:
{
  # GUI sessions can set $USER to an account alias (e.g. the SSO email), which
  # breaks nix-darwin's "/etc/profiles/per-user/$USER" PATH entry.
  environment.profiles = lib.mkOrder 900 [ "/etc/profiles/per-user/${primaryUser.username}" ];

  system = {
    stateVersion = 6;
    primaryUser = primaryUser.username;
    defaults = {
      loginwindow = {
        GuestEnabled = false;
        DisableConsoleAccess = true;
      };
      dock = {
        autohide = true;
        show-recents = false;
      };
      finder = {
        AppleShowAllFiles = true;
        AppleShowAllExtensions = true;
        _FXShowPosixPathInTitle = true;
        ShowPathbar = true;
        ShowStatusBar = true;
      };
      NSGlobalDomain = {
        AppleInterfaceStyleSwitchesAutomatically = true;
        ApplePressAndHoldEnabled = true;
        InitialKeyRepeat = 30;
        KeyRepeat = 5;
        NSAutomaticSpellingCorrectionEnabled = false;
        NSAutomaticCapitalizationEnabled = false;
        NSAutomaticPeriodSubstitutionEnabled = false;
      };
    };
  };

  users.users.${primaryUser.username}.home = "/Users/${primaryUser.username}";

  home-manager = {
    useUserPackages = true;
    useGlobalPkgs = true;
    backupFileExtension = "bak";
  };

  nix.enable = false;

  launchd.daemons.nix-gc = {
    script = ''
      : > /var/log/nix-gc.log
      /nix/var/nix/profiles/default/bin/nix-env --delete-generations --profile /nix/var/nix/profiles/system +5
      /nix/var/nix/profiles/default/bin/nix-collect-garbage
      /nix/var/nix/profiles/default/bin/nix-store --optimise
    '';
    serviceConfig = {
      RunAtLoad = false;
      StartCalendarInterval = [
        {
          Weekday = 5;
          Hour = 22;
          Minute = 0;
        }
      ];
      StandardOutPath = "/var/log/nix-gc.log";
      StandardErrorPath = "/var/log/nix-gc.log";
    };
  };

  nixpkgs.config.allowUnfree = true;

  fonts.packages = [ pkgs.nerd-fonts.fira-code ];
  time.timeZone = "America/Bogota";
  security.pam.services.sudo_local.touchIdAuth = true;

  # Services whose DNS nix-darwin manages; an empty dns list resets them to automatic.
  networking.knownNetworkServices = [
    "Thunderbolt Bridge"
    "Wi-Fi"
  ];
}
