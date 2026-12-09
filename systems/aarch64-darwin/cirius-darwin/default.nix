{
  config,
  inputs,
  pkgs,
  namespace,
  host,
  ...
}:
{
  imports = [ inputs.cirius-networking.darwinModules.default ];

  nixpkgs.overlays = [ inputs.cirius-dev.overlays.default ];
  nixpkgs.hostPlatform = "aarch64-darwin";

  networking = {
    hostName = host;
    computerName = host;
    localHostName = host;
  };

  system = {
    primaryUser = "cirius-darwin";
    stateVersion = 6;
  };

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [
      "root"
      "cirius-darwin"
    ];
  };

  environment.systemPackages = with pkgs; [
    git
    jq
    neovim
    ripgrep
    wget
  ];

  cnix-net = {
    enable = true;
    routes = {
      "doop.home.arpa" =
        config.home-manager.users.cirius-darwin.cnix-virt.container.containers.doop.address;
      "penpot.home.arpa" =
        config.home-manager.users.cirius-darwin.cnix-virt.container.containers.penpot.address;
      "container.home.arpa" =
        config.home-manager.users.cirius-darwin.cnix-virt.container.containers.dockhand.address;
    };
  };

  ${namespace}.infra = {
    shell.fish.enable = true;
    iam.users.cirius-darwin = {
      enableHomeManager = true;
      userSettings = {
        home = "/Users/cirius-darwin";
        shell = config.programs.fish.package;
      };
    };
  };
}
