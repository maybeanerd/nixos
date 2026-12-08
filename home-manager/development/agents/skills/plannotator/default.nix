{
  lib,
  pkgs,
  isWorkDevice,
  ...
}:
let
  # Bumped by update.sh (weekly via the flake.lock workflow); binaries and plugin must match.
  # update.sh reads the hashes in file order: darwin, linux, source. Keep that order.
  version = "0.29.26";

  assets = {
    aarch64-darwin = {
      file = "plannotator-darwin-arm64";
      hash = "sha256-4SBQPRrT+stqNO5hKFiJJ7HcSKSe8C5Iz2eOna1wyxw=";
    };
    x86_64-linux = {
      file = "plannotator-linux-x64";
      hash = "sha256-psSuCzskc4uszrSsv3yf9fftgtB9qZO9SxEFMYJ0LyQ=";
    };
  };

  system = pkgs.stdenv.hostPlatform.system;
  asset = assets.${system} or (throw "plannotator: unsupported system ${system}");

  # Not in nixpkgs; prebuilt Bun binary from GitHub releases.
  plannotator = pkgs.stdenvNoCC.mkDerivation {
    pname = "plannotator";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/backnotprop/plannotator/releases/download/v${version}/${asset.file}";
      hash = asset.hash;
    };
    dontUnpack = true;
    dontStrip = true; # stripping breaks Bun-compiled binaries
    # The Linux releases are dynamically linked against glibc; NixOS needs a
    # patched interpreter, otherwise the binary cannot start at all.
    nativeBuildInputs = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.autoPatchelfHook ];
    buildInputs = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.stdenv.cc.cc.lib ];
    installPhase = "install -Dm755 $src $out/bin/plannotator";
    meta = {
      mainProgram = "plannotator";
      platforms = [
        "aarch64-darwin"
        "x86_64-linux"
      ];
    };
  };

  plannotatorSrc = pkgs.fetchFromGitHub {
    owner = "backnotprop";
    repo = "plannotator";
    rev = "v${version}";
    hash = "sha256-DmimgLTApkNvdA1LcDV0enpkBal5BJmNTf3/yvYgybo=";
  };

  # Claude Code plugin: apps/hook ships hooks only. The skills (/plannotator-review etc.)
  # live in apps/skills and are normally copied by the upstream installer, so graft them in.
  plannotatorPlugin = pkgs.runCommand "plannotator-plugin" { } ''
    cp -r ${plannotatorSrc}/apps/hook $out
    chmod -R u+w $out
    mkdir $out/skills
    cp -r ${plannotatorSrc}/apps/skills/claude/* ${plannotatorSrc}/apps/skills/core/plannotator $out/skills/
  '';
in
{
  config = lib.mkMerge [
    { home.packages = [ plannotator ]; }
    (lib.mkIf isWorkDevice {
      home.file.".claude/skills/plannotator".source = plannotatorPlugin;
    })
    (lib.mkIf (!isWorkDevice) {
      # The plugin brings its own commands and tool; it is not pinned to `version` above.
      programs.opencode.settings.plugins = [
        {
          package = "@plannotator/opencode@latest";
          options = {
            workflow = "plan-agent";
            planningAgents = [ "plan" ];
          };
        }
      ];
    })
  ];
}
