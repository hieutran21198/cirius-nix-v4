{
  namespace,
  lib,
  pkgs,
  system,
  osConfig ? { },
  ...
}:
let
  isLinux = lib.hasSuffix "-linux" system;
in
{
  imports = lib.optionals isLinux [
    (lib.mkAliasOptionModule
      [ namespace "infra" "persistenceDirs" ]
      [ "home" "persistence" "persist" "directories" ]
    )
    (lib.mkAliasOptionModule
      [ namespace "infra" "persistenceFiles" ]
      [ "home" "persistence" "persist" "files" ]
    )
  ];
  options.${namespace}.infra = {
    theme = { };
  };
  config = {
    home = {
      packages = with pkgs; [
        base16-schemes
        tree
      ];
    }
    // lib.optionalAttrs isLinux {
      persistence = lib.mkIf osConfig.${namespace}.infra.enablePersistence {
        "/persist" = {
          directories = [ ];
          files = [ ];
        };
      };
    };
  };
}
