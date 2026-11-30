{ inputs, ... }:
{
  imports = [
    inputs.home-manager.darwinModules.home-manager

    ./package-managers
    ./users
  ];

  networking.dns = [
    "2606:4700:4700::1111"
    "2606:4700:4700::1001"
    "1.1.1.1"
    "1.0.0.1"
  ];

}
