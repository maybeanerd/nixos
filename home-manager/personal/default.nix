# Personal-only Home Manager settings (not loaded on work machines).
{
  pkgs,
  lib,
  osConfig,
  isWorkDevice,
  colibri-social,
  ...
}:

let
  # Upstream pins its own nixpkgs, so this hits their cachix cache.
  colibriSocial = colibri-social.packages.${pkgs.stdenv.hostPlatform.system}.default;

  commonPersonal = with pkgs; [
    audacity
    ffmpeg # necessary for audacity video file support
    colibriSocial
  ];

  nixosPersonal =
    with pkgs;
    lib.optionals (stdenv.hostPlatform.isLinux) [
      immich-cli
      bitwarden-desktop
      discord
      signal-desktop
      element-desktop
      tidal-hifi
      vlc
      libreoffice-stable
      pavucontrol # for audio management
      prusa-slicer
      wootility
    ];

  darwinPersonal =
    with pkgs;
    lib.optionals (stdenv.hostPlatform.isDarwin) [
      qbittorrent
      localsend # on NixOS this comes from programs.localsend (opens the firewall)
    ];

in
lib.mkIf (!isWorkDevice) {
  home.packages = commonPersonal ++ nixosPersonal ++ darwinPersonal;

  programs = {
    thunderbird = {
      enable = true;
      profiles.default = {
        isDefault = true;
      };
    };
  };

  services = {
    nextcloud-client = {
      enable = pkgs.stdenv.hostPlatform.isLinux;
      startInBackground = true;
    };
  };

  accounts = {
    email.accounts.diluzio = {
      realName = "Sebastian Di Luzio";
      address = "sebastian@diluz.io";
      userName = "sebastian@diluz.io";
      imap = {
        host = "imap.servivum.com";
        port = 993;
        tls.enable = true;
      };
      smtp = {
        host = "smtp.servivum.com";
        port = 587;
        tls.useStartTls = true;
      };

      passwordCommand = "cat ${osConfig.sops.secrets.smtp_password.path}";

      thunderbird = {
        enable = true;
        profiles = [ "default" ];
      };
    };

    email.accounts.gmail = {
      primary = true;
      realName = "Sebastian Di Luzio";
      address = "sebidiluzio@gmail.com";
      userName = "sebidiluzio@gmail.com";
      imap = {
        host = "imap.gmail.com";
        port = 993;
        tls.enable = true;
      };
      smtp = {
        host = "smtp.gmail.com";
        port = 465;
      };

      thunderbird = {
        enable = true;
        # Force OAuth2 (value 10) for both incoming and outgoing servers
        settings = id: {
          "mail.server.server_${id}.authMethod" = 10;
          "mail.smtpserver.smtp_${id}.authMethod" = 10;
        };
      };
    };
  };
}
