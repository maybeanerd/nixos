# Declarative config for the public-read "nix" attic cache at attic.cluster.diluz.io.
# Substituter/public-key aren't secret and apply to every machine;
# the upstream caches (Colibri Social, Albedo, Tangled) are public-read too.
# the cache is public-read, so pulling needs no token.
#
# Pushing is still authenticated and personal-machines/cicd-only. It uses Nix's post-build-hook, which
# only fires for paths actually built locally, so we never re-upload packages that
# are already cached upstream. The hook just needs `attic` already logged in; that
# one-time login is done by a platform-specific oneshot service in
# ./linux-push.nix / ./darwin-push.nix.
{
  config,
  lib,
  pkgs,
  isWorkDevice,
  ...
}:
{
  config = lib.mkMerge [
    {
      nix.settings = {
        substituters = [
          "https://attic.cluster.diluz.io/nix"
          "https://colibri-social.cachix.org"
          "https://albedo.cachix.org"
          "https://tg.cachix.org"
        ];
        trusted-public-keys = [
          "nix:cBtilShOB836/+8B2n16OYO6RWg42SVWiUloOgvpLx8="
          "colibri-social.cachix.org-1:KYhrIJSEvn9u5QnWIRADiWKAY8pFv9rDBC0qTgMdLcU="
          "albedo.cachix.org-1:IS9j0mxv++EvWfedcgFRTQFBUBL+H/ahWy0LzK67qJ0="
          "tg.cachix.org-1:e2ux5xNOJcVN2s4iA0+Q1Ptc50scVTx63EDRr8S6B+Q="
        ];
      };
    }
    (lib.mkIf (!isWorkDevice) {
      environment.systemPackages = [ pkgs.attic-client ];

      # Fires only for paths actually built in this run.
      nix.settings.post-build-hook = pkgs.writeShellScript "attic-post-build-hook" ''
        set -eu
        set -f
        export IFS=

        echo "Uploading to Attic cache..."
        if ! ${pkgs.attic-client}/bin/attic push nix $OUT_PATHS 2>&1; then
          echo "Warning: Attic push failed, but continuing the build."
        fi
        exit 0
      '';
    })
  ];
}
