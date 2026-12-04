# Development tooling: common packages, programs, and conditional work apps.
{
  pkgs,
  lib,
  username,
  gitConfig,
  isWorkDevice,
  osConfig,
  ...
}:

let
  commonPackages = with pkgs; [
    nixfmt-tree
    nixd
    nil
    helm-ls
    htop
    kubernetes-helm
    tldr
    sops
    clamav # antivirus
    devenv
    speedtest-go
    k9s
  ];

  nixosPackages =
    with pkgs;
    lib.optionals (stdenv.hostPlatform.isLinux) [
      docker
      kubernetes
    ];

  darwinPackages =
    with pkgs;
    lib.optionals (stdenv.hostPlatform.isDarwin) [
      stats # macOS only package https://github.com/exelban/stats
      mise # dynamic executables wont work on nixos
    ];

  personalDarwinPackages =
    with pkgs;
    lib.optionals (stdenv.hostPlatform.isDarwin && !isWorkDevice) [
      orbstack # managed on work devices
    ];

  workPackages =
    with pkgs;
    lib.optionals isWorkDevice [
      _1password-cli
      bruno
      claude-agent-acp
      cyberduck
      google-cloud-sdk
      google-cloud-sql-proxy
      tableplus
      terraform
    ];

  # Tangled knot HTTP auth (OAuth via PDS, session stored in OS keyring)
  # https://tangled.org/pds.dad/git-credential-tangled
  tangledKnotUrl = "https://knot.bumsco.de";
  tangledHandle = "maybeanerd.com";
  git-credential-tangled = pkgs.buildGoModule {
    pname = "git-credential-tangled";
    version = "latest";
    src = pkgs.fetchgit {
      url = "https://tangled.org/pds.dad/git-credential-tangled";
      rev = "8e1a108ed958c8ef08ed0b61689eaf56071269d0";
      hash = "sha256-Tt2GIMxBkm1uWpxoIJjE6nXnuG4/aXDeFZvLoUowZzk=";
    };
    vendorHash = "sha256-LJiIEppjwVZqyPvZIP3djTDYTWmT1oGXr8jQKtSgldM=";
    doCheck = false;
    meta.mainProgram = "git-credential-tangled";
  };

  personalPackages = lib.optionals (!isWorkDevice) [
    git-credential-tangled
  ];

  /*
    To add the key from the yubikey:
    gpg --edit-card
    gpg/card> fetch
    gpg/card> quit

    gpg --edit-key 0x175DFE07EC04518E
    gpg> trust
    Your decision? 5
    Do you really want to set this key to ultimate trust? (y/N) y
    gpg> quit
  */
  gpgKeyID = "175DFE07EC04518E";

  # Supply-chain: only install package versions older than this window.
  minReleaseAgeDays = 7;
  minReleaseAgeMinutes = minReleaseAgeDays * 24 * 60;

in
{
  imports = [
    ./agents
  ];

  home.packages =
    commonPackages
    ++ nixosPackages
    ++ darwinPackages
    ++ personalDarwinPackages
    ++ personalPackages
    ++ workPackages;

  # GUI apps (GitHub Desktop, Zed, etc.) launch git without devenv/mise on
  # PATH, so lefthook's `assert_lefthook_installed` aborts their hook runs.
  # Skip lefthook session-wide for anything launched outside a shell.
  launchd.agents.lefthook-env = lib.mkIf isWorkDevice {
    enable = true;
    config = {
      Label = "io.nix.lefthook-env";
      ProgramArguments = [
        "/bin/launchctl"
        "setenv"
        "LEFTHOOK"
        "0"
      ];
      RunAtLoad = true;
    };
  };

  home.file = {
    # YubiKey U2F mapping file deployment (pam_u2f)
    # This file contains per-user U2F registrations generated via pamu2fcfg.
    ".config/Yubico/u2f_keys" = {
      text = lib.concatStrings [
        username
        ":JCA7Tjva+fImbo3LF4F4Jki0Kh12HLq1uTqZ1Qd/8AKDRpN8NvIrAI3jqNDNFpqkaQEjzFTnpx5f2L2Mq6L8bw==,DVL13wkNExtCeNTvtpcbqWH4GGnexDHmKPj6HQHt+uVHeIXg4w2BUB4lrCqHWdKQRJGIZai+TVTOktysxiz1qg==,es256,+presence"
        ":V26nRWI7mQpkDaifK6VqzAj4MSzhI2z+rvoeULWQGYYZltWrnn2djgp7Cs3daGm4KpIAFJVaM/SB4WgABzQoYA==,ZpRIVW6cvSuv6Ipj/tkP26Iovym/7Brsil7AFcBFzuPTteD8HYeT/BFQTv34mP05+h3lVOZrIs0AYLVtxJ5qLw==,es256,+presence"
      ];
    };
  }
  // lib.optionalAttrs (pkgs.stdenv.hostPlatform.isDarwin) {
    "Library/Preferences/pnpm/rc" = {
      text = "minimum-release-age=${toString minReleaseAgeMinutes}\n";
    };
  }
  // lib.optionalAttrs (pkgs.stdenv.hostPlatform.isLinux) {
    ".config/pnpm/rc" = {
      text = "minimum-release-age=${toString minReleaseAgeMinutes}\n";
    };
  };

  services.gpg-agent = {
    enable = true;
    # https://github.com/drduh/config/blob/master/gpg-agent.conf
    defaultCacheTtl = 28800; # 8 hours
    maxCacheTtl = 86400; # 24 hours
    pinentry = {
      package = pkgs.pinentry-curses;
    };
    extraConfig = ''
      ttyname $GPG_TTY
    '';
  };

  programs = {
    npm = {
      enable = true;
      # Do not pull Node here; binary will be provided differently.
      package = null;
      settings = {
        "min-release-age" = minReleaseAgeDays;
      };
    };

    direnv = {
      enable = true;
      enableZshIntegration = true;
      config = {
        # Auto-allow in worktrees
        whitelist.prefix = [
          "/Users/${username}/Documents/git-repos/worktrees"
          "/Users/${username}/Documents/GitHub/worktrees"
        ];
      };
    };

    zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;
      oh-my-zsh = {
        enable = true;
        plugins = [
          "git"
          "git-auto-fetch"
        ]
        ++ lib.optionals (pkgs.stdenv.hostPlatform.isDarwin) [
          "mise"
          "brew"
        ];
        theme = "jonathan";
      };
      shellAliases = {
        ll = "ls -la";
        ssh = "kitten ssh";

        fu = "nix flake update";
        fuu = "nix run .#update"; # bumps hand-pinned packages (update.sh scripts)
        fl = "nix flake lock";
        develop = "nix develop";

        ff = "fastfetch";
        neofetch = "fastfetch";

        speed = "speedtest-go";

        sops = "sudo SOPS_AGE_KEY_FILE=/etc/age/keys.txt sops";
      }
      // lib.optionalAttrs (pkgs.stdenv.hostPlatform.isLinux) {
        rb = "sudo nixos-rebuild switch";
        rbb = "sudo nixos-rebuild build";
      }
      // lib.optionalAttrs (pkgs.stdenv.hostPlatform.isDarwin) {
        rb = "sudo darwin-rebuild switch";
        rbb = "sudo darwin-rebuild build";
      };
      sessionVariables = { };
    };

    kitty = {
      enable = true;
      shellIntegration.enableZshIntegration = true;
      themeFile = "Catppuccin-Macchiato";
      enableGitIntegration = true;
      settings = {
        macos_option_as_alt = "left";
        font_size = if pkgs.stdenv.hostPlatform.isLinux then 11 else 13;
        window_padding_width = 4;
      };
    };

    gpg = {
      enable = true;
      # https://support.yubico.com/hc/en-us/articles/4819584884124-Resolving-GPG-s-CCID-conflicts
      scdaemonSettings = {
        disable-ccid = true;
      };
      # https://github.com/drduh/config/blob/master/gpg.conf
      settings = {
        personal-cipher-preferences = "AES256 AES192 AES";
        personal-digest-preferences = "SHA512 SHA384 SHA256";
        personal-compress-preferences = "ZLIB BZIP2 ZIP Uncompressed";
        default-preference-list = "SHA512 SHA384 SHA256 AES256 AES192 AES ZLIB BZIP2 ZIP Uncompressed";
        cert-digest-algo = "SHA512";
        s2k-digest-algo = "SHA512";
        charset = "utf-8";
        no-comments = true;
        no-emit-version = true;
        no-greeting = true;
        keyid-format = "0xlong";
        list-options = "show-uid-validity";
        verify-options = "show-uid-validity";
        with-fingerprint = true;
        require-cross-certification = true;
        require-secmem = true;
        no-symkey-cache = true;
        armor = true;
        use-agent = true;
        throw-keyids = true;
        default-key = gpgKeyID;
        trusted-key = gpgKeyID;
      };
    };

    fastfetch = {
      enable = true;
    };

    gh = {
      enable = true;
    };

    git = {
      enable = true;
      settings = {
        user = {
          name = "Sebastian Di Luzio";
          email = gitConfig.email or "sebastian@diluz.io";
        };
        init.defaultBranch = "main";
        pull.rebase = true;
        push.autoSetupRemote = true;
        signing.key = gpgKeyID;
        commit.gpgsign = gitConfig.sign or false;
      }
      // lib.optionalAttrs (!isWorkDevice) {
        # Tangled knot HTTP auth. The empty entry resets the helper list so
        # no other helper answers for this host.
        credential.${tangledKnotUrl}.helper = [
          ""
          "${lib.getExe git-credential-tangled} --handle ${tangledHandle}"
        ];
      };
    };

    lazygit = {
      enable = true;
      enableZshIntegration = true;
      settings = {
        git.diffRenderers = [
          {
            name = "delta";
            # stdinFilter (the default): git diff is piped through delta.
            # lazygit owns scrolling, so delta must not page itself.
            command = "${lib.getExe pkgs.delta} --dark --paging=never --line-numbers --syntax-theme='Catppuccin Macchiato'";
          }
          {
            # Toggle back to git's raw diff with the `|` key.
            type = "rawGit";
            name = "git";
          }
        ];
      };
    };

    zed-editor = {
      enable = true;
      extensions = [
        "catppuccin"
        "catppuccin-icons"
        "dockerfile"
        "git-firefly"
        "helm"
        "html"
        "likec4"
        "nix"
        "oxc"
        "prisma"
        "sql"
        "terraform"
        "vue"
      ];
      userSettings = {
        "disable_ai" = false;
        "theme" = {
          "mode" = "system";
          "light" = "Catppuccin Latte";
          "dark" = "Catppuccin Macchiato";
        };
        "icon_theme" = {
          "mode" = "system";
          "light" = "Catppuccin Latte";
          "dark" = "Catppuccin Macchiato";
        };
        "edit_predictions" = {
          "provider" = "none";
        };
        "git_panel" = {
          "dock" = "left";
        };
        "project_panel" = {
          "dock" = "left";
        };
        "terminal" = {
          "dock" = "bottom";
        };
        "debugger" = {
          "dock" = "bottom";
        };
        "agent" = {
          "dock" = "right";
          "sidebar_side" = "right";
          "show_turn_stats" = true;
          "expand_terminal_card" = false;
          "notify_when_agent_waiting" = "never";
        };
      };
    };
  };

  # Custom kitty app icon: https://github.com/sodapopcan/kitty-icon
  xdg.configFile."kitty/kitty.app.png".source = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/sodapopcan/kitty-icon/7496efa44f2f4615580471eebce7333459454731/kitty.app.png";
    hash = "sha256-5a56y8qzquZocPyWwadhkF+0fZ04Xaqr1z29QqE78LE=";
  };
}
