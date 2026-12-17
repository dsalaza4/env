{ inputs, ... }:
{
  imports = [
    inputs.home-manager.darwinModules.home-manager

    ./package-managers
    ./users
  ];

  display.monitors.xiaomi = {
    vendor = "61a9";
    product = "34b1";
    hidpi = [ "3072x1286" ];
  };
}
