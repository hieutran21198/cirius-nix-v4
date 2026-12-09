{
  config,
  pkgs,
  namespace,
  lib,
  host,
  ...
}:
let
  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  stateVersion = "25.11";

  inherit (lib.${namespace}) supportedDesktopManagers;
  inherit (config.cnix-sec) secret-mgt;
in
{
  imports = [
    ./hardware-configuration.nix
    ./secrets.nix
    ./storage.nix
    ./family-media.nix
    ./networking.nix
    ./github-runners.nix
    ./mothership-dev.nix
  ];

  # core packages need to be installed.
  environment.systemPackages =
    with pkgs;
    [
      wget
      neovim
      git
      github-cli
      jq
      ripgrep
    ]
    ++ (lib.optionals config.${namespace}.infra.nvidia.enable [
      pkgs.nvidia-container-toolkit
    ]);

  # Bootloader.
  boot.loader = {
    systemd-boot.enable = true;
    efi.canTouchEfiVariables = true;
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  cnix-vn = {
    enable = true;
    inputMethod.users = [ "cirius" ];
  };

  programs.mothershipDev.enable = true;

  cnix-visual.desktop-environment = {
    use = "cosmic";
    niri.enable = false;
  };

  cnix-utils.unlockKDEWalletByLUKS =
    config.cnix-sec.secure-store.enable && config.cnix-visual.desktop-environment.use == "kde";

  cnix-gaming = {
    useRecommendedPackages = true;
    usePlatforms = [
      "lutris"
      "steam"
    ];
    emulator.useClients = [
      "eden"
      "retroarch"
    ];
    gamescope = {
      enable = true;
      hdr = true;
    };
    wolf = {
      enable = true;
      nvidia.enable = true;
      renderNode = "/dev/dri/renderD128";
    };
    stream = {
      enable = true;
      settings = {
        port = 47990;
        users = [ "cirius" ];
        displayID = "DP-2";
        origins = [ "https://stream.home.arpa" ];
      };
    };
  };

  cnix-virt = {
    useRecommendedPackages = true;

    container = {
      enable = true;
      containers = {
        doop = {
          enable = false;
          publicUri = "https://doop.home.arpa";
        };
        penpot = {
          enable = false;
          version = "2.18.6";
          address = "127.0.0.1:9001";
          publicUri = "https://penpot.home.arpa";
          flags = [
            "disable-email-verification"
            "enable-smtp"
            "enable-prepl-server"
            "enable-mcp"
            "enable-admin-console"
          ];
        };
        dockhand = {
          enable = false;
          image = "fnsys/dockhand:8d7ce9eb-baseline";
          address = "127.0.0.1:2000";
          dependsOn = [ "postgres-dockhand" ];
          environmentFiles = [ secret-mgt.secrets."personal/dockhand/env".path ];
        };
        postgres = {
          enable = true;
          instances.dockhand = {
            enable = true;
            image = "postgres:18-alpine";
            address = "127.0.0.1:5401";
            environmentFiles = [ secret-mgt.secrets."personal/postgres/dockhand/env".path ];
          };
        };
      };
    };

    virt-desktop = {
      enable = true;
      settings = {
        dir = ./edid;
        edids."mi15tp60.bin" = {
          name = "DP-2";
          mode = "e";
        };
      };
    };
  };

  # sudo cp /var/lib/caddy/.local/share/caddy/pki/authorities/local/root.crt ./assets/caddy-root.crt
  cnix-sec = {
    pki.certificateFiles = [ ../../../assets/caddy-root.crt ];
    secret-mgt = {
      enable = true;
      settings = {
        ageKeyFile = "/mnt/secure-store/host/sops-age/key.txt";
        defaultSecretFile = ../../../secrets/${host}/default.yaml;
      };
    };
    secure-store = {
      enable = true;
      settings = {
        name = "secure-store";
        luksDevicePath = "/dev/disk/by-uuid/a0b01d1b-4e4a-43b8-af99-888be9694e1d";
        mountPoint = {
          fsType = "btrfs";
          options = [
            "ro"
            "nodev"
            "nosuid"
            "noexec"
            "compress=zstd"
            "noatime"
          ];
        };
      };
    };
  };

  cnix-net = {
    enable = true;
    settings = {
      hostName = "mht-home-pc";
      hosts = {
        "127.0.0.1" = [
          {
            localDomain = "doop.home.arpa";
            extraConfig = "tls internal";
            upstream = config.cnix-virt.container.containers.doop.address;
          }
          {
            localDomain = "penpot.home.arpa";
            extraConfig = "tls internal";
            upstream = config.cnix-virt.container.containers.penpot.address;
          }
          {
            localDomain = "container.home.arpa";
            extraConfig = "tls internal";
            upstream = config.cnix-virt.container.containers.dockhand.address;
          }
          {
            localDomain = "sync.home.arpa";
            extraConfig = "tls internal";
            upstream = "localhost:2002";
          }
          {
            localDomain = "stream.home.arpa";
            extraConfig = "tls internal";
            proxyExtraConfig = ''
              transport http {
                tls_insecure_skip_verify
              }
            '';
            upstream = "https://localhost:${toString (config.cnix-gaming.stream.settings.port + 1)}";
          }
        ];
      };
      vpn.enable = true; # Tailscale
    };
  };

  # namespace config.
  ${namespace} = {
    services = {
      music-server = {
        enable = true;
        envFile = secret-mgt.templates."personal/music-server/env-file".path;
        musicDir = "/mnt/main-data/Music";
      };
      cloudflare-warp.enable = false;
    };

    infra = {
      persistenceDirs = [
        "/var/lib/docker"
        "/var/lib/containers"
        "/var/lib/libvirt"
      ];
      nix = {
        # package = pkgs.lixPackageSets.stable.lix;
        extraOptions = ''
          !include ${secret-mgt.secrets."personal/nix/extra-options".path}
        '';
        settings = {
          allowed-users = [ "cirius" ];
          auto-optimise-store = true;
          cores = 8;
          trusted-users = [
            "root"
            "@wheel"
            "cirius"
          ];
          substituters = [
            "https://cache.nixos.org"
            "https://cache.nixos-cuda.org"
            "https://nix-community.cachix.org"
            "https://cache.numtide.com"
            "https://deepseek-harness-nix.cachix.org"
          ];
          trusted-public-keys = [
            "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
            "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
            "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
            "deepseek-harness-nix.cachix.org-1:5NrkwLN9veNMhiINtU5ZeV4isXFhFsOwn6Ms7J1M+TA="
          ];
        };
      };
      nvidia.enable = true;
      shell = {
        fish = {
          enable = true;
        };
      };
      iam = {
        users =
          let
            inherit (config.${namespace}.infra) shell;
            inherit (shell) fish;
          in
          {
            # Define a user account. Don't forget to set a password with ‘passwd’.
            cirius = {
              enableHomeManager = true;
              userSettings = {
                isNormalUser = true;
                extraGroups =
                  let
                    inherit (config.${namespace}) services;

                    groupEnabledPattern = x: lib.optional x.enable x.iam.group;

                    serviceGroups = with services; [
                      music-server
                    ];
                  in
                  (lib.concatMap groupEnabledPattern serviceGroups)
                  ++ [
                    "networkmanager"
                    "github-runners"
                    "wheel"
                    "libvirtd"
                  ];
                shell = if fish.enable then fish.package else pkgs.bash;
              };
              homeSettings = {
                home = {
                  inherit stateVersion;
                };
              };
            };
          };
      };
    };
  };

  security.rtkit.enable = true;

  system = {
    inherit stateVersion;
  };

  systemd.tmpfiles.rules = [
    "z /var/lib/penpot/assets 0755 1001 1001"
    # The facade creates this directory as root; postgres:15 runs as 999:999.
    "z /var/lib/penpot/postgres 0700 999 999"
  ];
}
