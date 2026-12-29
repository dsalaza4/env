{ inputs, ... }:
{
  imports = [
    inputs.home-manager.darwinModules.home-manager

    ./users
  ];

  programs._1password-gui.enable = true;

  networking.dns = [
    "2606:4700:4700::1111"
    "2606:4700:4700::1001"
    "1.1.1.1"
    "1.0.0.1"
  ];

  display.monitors.xiaomi = {
    vendor = "61a9";
    product = "34b1";
    hidpi = [ "3072x1286" ];
  };
}
