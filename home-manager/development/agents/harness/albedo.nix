{
  albedo,
  config,
  lib,
  pkgs,
  isWorkDevice,
  ...
}:
{
  imports = [ albedo.homeModules.default ];

  config = lib.mkIf (!isWorkDevice) {
    programs.albedo.enable = true;
    services.albedo.enable = true;

    services.albedo.settings = {
      config = {
        active = "opencode-go";
        providers.opencode-go = {
          extension = "opencode-go";
          model = "deepseek-v4.1-flash";
        };
      };
    };
  };
}
