{ inputs, ... }:
{
  imports = [
    inputs.cirius-dev.homeModules.darwin
    inputs.cirius-security.homeModules.default
    inputs.cirius-utils.homeModules.darwin
    inputs.cirius-virt.homeModules.darwin
  ];

  home = {
    username = "cirius-darwin";
    homeDirectory = "/Users/cirius-darwin";
    stateVersion = "25.11";
    sessionVariables.EDITOR = "nvim";
  };

  programs = {
    home-manager.enable = true;
    fish.enable = true;
  };

  cnix-dev = {
    shell = "fish";
    useRecommendedPackages = true;
    git.enable = true;
    editor.nvim.enable = true;
    editor.code.enable = true;
    toolchain = {
      nix.enable = true;
      go.enable = true;
      nodejs.enable = true;
      markdown.enable = true;
    };
    ai.useClients = [
      "claude"
      "codex"
      "opencode"
      "kimi"
    ];
  };

  cnix-sec.ssh.enable = true;
  cnix-utils.connectivity.enable = false;
  cnix-virt.container = {
    enable = true;
    containers = {
      doop = {
        enable = true;
        publicUri = "https://doop.home.arpa";
      };
      penpot = {
        enable = false;
        version = "2.18.6";
        publicUri = "https://penpot.home.arpa";
      };
      dockhand = {
        enable = true;
        image = "docker.io/fnsys/dockhand:5a3b1e8d";
      };
    };
  };

  xdg.enable = true;
}
