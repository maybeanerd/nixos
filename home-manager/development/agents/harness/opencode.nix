{
  config,
  lib,
  pkgs,
  isWorkDevice,
  ...
}:
let
  # Drop the Claude output-style frontmatter; OpenCode does not parse it.
  personalityBody = lib.last (lib.splitString "---\n" (lib.readFile ../personality.md));
in
{
  config = lib.mkIf (!isWorkDevice) {
    programs.opencode = {
      enable = true;
      # OpenCode reads AGENTS.md, not agent.md. The personality is inlined because
      # it only reaches Claude Code through its output-style file.
      context = ''
        ${lib.readFile ../agent.md}

        ${personalityBody}
      '';
      settings = {
        "$schema" = "https://opencode.ai/config.json";
        # Skill modules (skills/*.nix) contribute their own plugin entries;
        # Home Manager merges those lists into this settings object.
      };
    };
  };
}
