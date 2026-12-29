let
  home-manager = {
    agents = import ./agents/module.nix;
    core = import ./core/module.nix;
    keys = import ./keys/module.nix;
    terminal = import ./terminal/module.nix;
  };
  darwin = {
    display = import ./display/module.nix;
    system = import ./system/module.nix;
  };
  all = {
    home-manager.sharedModules = builtins.attrValues home-manager;
    imports = builtins.attrValues darwin;
  };
in
{
  inherit
    home-manager
    darwin
    all
    ;
}
