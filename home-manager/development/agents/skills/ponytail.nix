{
  lib,
  ponytail,
  isWorkDevice,
  ...
}:
{
  config = lib.mkMerge [
    (lib.mkIf isWorkDevice {
      # Custom plugins: link the whole dir via home.file, not programs.claude-code.plugins.
      # That option symlinks each entry, and Claude Code rejects contained hooks as escaping the plugin dir.
      home.file.".claude/skills/ponytail".source = ponytail;
    })
    (lib.mkIf (!isWorkDevice) {
      programs.opencode.settings.plugins = [ "@dietrichgebert/ponytail" ];
    })
  ];
}
