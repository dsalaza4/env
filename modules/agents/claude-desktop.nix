{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "claude-desktop";
  version = "20.3155.2";
  build = "1847149e60d3b83cb48e04053a2fc80581d4eea5";

  src = fetchurl {
    url = "https://downloads.claude.ai/releases/darwin/universal/${finalAttrs.version}/Claude-${finalAttrs.build}.zip";
    hash = "sha256-v+zxbvvlqmVm1e3ZAeg8wdIHq4TFYRcfVhxfuEO3V2s=";
  };

  nativeBuildInputs = [ unzip ];
  sourceRoot = ".";

  # Rewriting the bundle would break its code signature.
  dontFixup = true;

  installPhase = ''
    mkdir -p $out/Applications
    cp -R Claude.app $out/Applications/
  '';

  meta = {
    description = "Claude desktop app";
    homepage = "https://claude.ai/download";
    license = lib.licenses.unfree;
    platforms = lib.platforms.darwin;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
