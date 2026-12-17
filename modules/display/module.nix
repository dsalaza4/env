{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.display;

  dir = "/Library/Displays/Contents/Resources/Overrides";
  path = m: "${dir}/DisplayVendorID-${m.vendor}/DisplayProductID-${m.product}";

  override =
    name: m:
    pkgs.runCommand "display-override-${name}"
      {
        nativeBuildInputs = [ pkgs.python3 ];
        sizes = builtins.toJSON m.hidpi;
      }
      ''
        python3 - <<'EOF'
        import json, os, plistlib, struct
        # Each entry is the backing (2x) pixel size, two big-endian uint32s.
        modes = [struct.pack(">II", 2 * w, 2 * h)
                 for w, h in (map(int, s.split("x")) for s in json.loads(os.environ["sizes"]))]
        with open(os.environ["out"], "wb") as f:
            plistlib.dump({"scale-resolutions": modes}, f)
        EOF
      '';
in
{
  options.display.monitors = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          vendor = lib.mkOption {
            type = lib.types.str;
            description = "DisplayVendorID in lowercase hex";
          };
          product = lib.mkOption {
            type = lib.types.str;
            description = "DisplayProductID in lowercase hex";
          };
          hidpi = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            description = "HiDPI \"looks like\" sizes to offer, as WIDTHxHEIGHT";
          };
        };
      }
    );
    default = { };
    description = "External monitors that get extra HiDPI modes, chosen in System Settings > Displays";
  };

  config = lib.mkIf (cfg.monitors != { }) {
    system.activationScripts.postActivation.text = lib.concatStrings (
      lib.mapAttrsToList (name: m: ''
        install -D -m 644 ${override name m} "${path m}"
      '') cfg.monitors
    );
  };
}
