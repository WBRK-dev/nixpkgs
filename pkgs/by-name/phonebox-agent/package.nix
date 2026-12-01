# PhoneBox desktop agent, from the official release zip (a self-contained .NET single-file binary).
#
# The binary is not stripped or shrunk by the fixup phase: a .NET single-file bundle keeps its managed
# assemblies appended to the ELF file, and the usual fixup steps would cut them off. Only the interpreter
# and RPATH are set; OpenSSL is on the RPATH because .NET loads it with dlopen at run time.
{
  lib,
  stdenv,
  fetchurl,
  unzip,
  patchelf,
  openssl,
  zlib,
}:

let
  version = "0.10.4";
  sources = {
    x86_64-linux = {
      arch = "x64";
      hash = "sha256-PmaNCNdBY3kWl/Ml/tvC/waQFnij3j5ziNu27iiRntk=";
    };
    aarch64-linux = {
      arch = "arm64";
      hash = "sha256-WkZKdyjXtQx5tAC6vLxi4HE6I27DnBNEvh1ke9DC+XY=";
    };
  };
  src' =
    sources.${stdenv.hostPlatform.system}
      or (throw "phonebox-agent: no release build for ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "phonebox-agent";
  inherit version;

  src = fetchurl {
    url = "https://github.com/ersinkoc/phonebox/releases/download/v${version}/PhoneBoxAgent-${version}-linux-${src'.arch}.zip";
    inherit (src') hash;
  };

  nativeBuildInputs = [
    unzip
    patchelf
  ];

  sourceRoot = ".";
  unpackCmd = "unzip -q $curSrc -d source";

  dontConfigure = true;
  dontBuild = true;
  # Keep the appended .NET bundle intact.
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/phonebox $out/bin
    cp -r source/. $out/lib/phonebox/
    rm -f $out/lib/phonebox/*.pdb
    chmod +x $out/lib/phonebox/PhoneBoxAgent

    patchelf \
      --set-interpreter "$(cat $NIX_CC/nix-support/dynamic-linker)" \
      --set-rpath "${
        lib.makeLibraryPath [
          stdenv.cc.cc
          zlib
          openssl
        ]
      }" \
      $out/lib/phonebox/PhoneBoxAgent

    # A symlink, not a wrapper: the agent finds its data files next to the real executable.
    ln -s $out/lib/phonebox/PhoneBoxAgent $out/bin/PhoneBoxAgent

    runHook postInstall
  '';

  meta = {
    description = "Desktop agent for PhoneBox, a desk panel and touch control deck on an Android phone";
    homepage = "https://github.com/ersinkoc/phonebox";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames sources;
    mainProgram = "PhoneBoxAgent";
  };
}
