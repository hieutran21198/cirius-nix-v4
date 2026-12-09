{
  config,
  pkgs,
  lib,
  ...
}:
let
  inherit (config.cnix-sec) secret-mgt;
  # Keep this version in sync with cirius-go-platform/infra/terraform/versions.env.
  terraformVersion = "1.16.6";
  runnerTerraform =
    pkgs.runCommand "terraform-${terraformVersion}"
      {
        nativeBuildInputs = [ pkgs.unzip ];
        src = pkgs.fetchurl {
          url = "https://releases.hashicorp.com/terraform/${terraformVersion}/terraform_${terraformVersion}_linux_amd64.zip";
          hash = "sha256-OANLONAwljmaehJkoUVhqAKbK0lv0fFpRSZW5Tlo8bc=";
        };
      }
      ''
        mkdir -p "$out/bin"
        unzip -p "$src" terraform > "$out/bin/terraform"
        chmod 0755 "$out/bin/terraform"
      '';
in
{
  users.groups.github-runners = { };

  services.github-runners =
    lib.genAttrs
      [
        "cirius-go-platform-1"
        "cirius-go-platform-2"
      ]
      (
        name:
        let
          cache = "github-runner/${name}";
          base = "/var/cache/${cache}";
          runnerPodman = pkgs.writeShellScriptBin "podman" ''
            export PATH=/run/wrappers/bin:$PATH
            export XDG_RUNTIME_DIR="''${RUNTIME_DIRECTORY:?}"
            exec ${lib.getExe pkgs.podman} --cgroup-manager=cgroupfs \
              --root ${base}/podman --runroot "$XDG_RUNTIME_DIR/podman" "$@"
          '';
        in
        {
          enable = true;
          count = 1;
          inherit name;
          url = "https://github.com/hieutran21198/cirius-go-platform";
          tokenFile = secret-mgt.secrets."personal/github-runners/cirius-go-platform".path;
          extraLabels = [
            "nixos"
            "x86_64-linux"
          ];

          workDir = "${base}/work";
          user = "cirius";
          group = config.users.users.cirius.group;
          nodeRuntimes = [ "node24" ];

          extraPackages = with pkgs; [
            python314
            atmos
            runnerTerraform
            awscli2
            curl
            unzip
            which
            jq
            gawk
            gcc
            lychee
            runnerPodman
          ];

          extraEnvironment = {
            RUNNER_TOOL_CACHE = "${base}/toolcache";
            TF_PLUGIN_CACHE_DIR = "${base}/terraform-plugin-cache";
            GOMODCACHE = "${base}/go-mod-cache";
            GOCACHE = "${base}/go-build-cache";
            NPM_CONFIG_CACHE = "${base}/npm-cache";
            CHECKPOINT_DISABLE = "1";
          };

          serviceOverrides = {
            CacheDirectory = [
              "${cache}/work"
              "${cache}/toolcache"
              "${cache}/terraform-plugin-cache"
              "${cache}/go-mod-cache"
              "${cache}/go-build-cache"
              "${cache}/npm-cache"
              "${cache}/podman"
            ];
            CacheDirectoryMode = "0700";

            # Rootless Podman needs the host UID/GID mapping helpers and must
            # create and rejoin its own namespaces under this service.
            CapabilityBoundingSet = lib.mkForce [
              "CAP_SETUID"
              "CAP_SETGID"
              "CAP_SETPCAP"
            ];
            BindPaths = [ "/dev/net/tun" ];
            DeviceAllow = [ "/dev/net/tun rw" ];
            Delegate = true;
            NoNewPrivileges = false;
            PrivateUsers = false;
            ProtectControlGroups = false;
            ProtectHostname = false;
            # A masked /proc/kmsg prevents crun from mounting its own procfs.
            ProtectKernelLogs = false;
            # crun writes the ping group setting inside the build's network namespace.
            ProtectKernelTunables = false;
            ProtectProc = "default";
            RestrictNamespaces = false;
            RestrictSUIDSGID = false;
            SystemCallFilter = lib.mkForce [
              "~@clock"
              "~@cpu-emulation"
              "~@module"
              "~@obsolete"
              "~@raw-io"
              "~@reboot"
              "~setdomainname"
            ];
          };
        }
      );
}
