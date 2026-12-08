-- Written by desktop_shell/scripts/theme from themes/templates/nvim-theme.lua (the Settings app's
-- Appearance page): change the template, not this file, or the next theme change undoes it.
-- AstroNvim's own astrodark, on the shell's colours (desktop_shell/config/Theme.qml) so it
-- matches Alacritty, Zellij and the rest: astrodark's hues and contrast, each colour nudged to
-- the shell's palette, on the matte violet-grey background with darker bars, violet borders
-- and selection, and the shell's lavender as the accent.

---@type LazySpec
return {
  "AstroNvim/astrotheme",
  opts = {
    palettes = {
      astrodark = {
        ui = {
          accent = "{{accentLight}}",
          -- diagnostics, git signs and the mode colours in the status line
          red = "#ff6b80",
          orange = "#f0a45a",
          yellow = "#e8b85a",
          green = "#8ab891",
          cyan = "#7aa8d8",
          blue = "#7898f5",
          purple = "{{accentLight}}",

          base = "{{bg}}",
          inactive_base = "{{bgDarker}}",
          tabline = "{{bgDarkest}}",
          statusline = "{{bgDarkest}}",
          tool = "{{bgDarker}}",
          float = "{{bgFloat}}",
          prompt = "{{bgRaised}}",
          split = "{{bgDarkest}}",

          title = "{{accentLight}}",
          border = "{{accentDeep}}",
          scrollbar = "{{accentLight}}",
          current_line = "{{bgRaised}}",
          selection = "{{accentDeep}}",
          menu_selection = "{{accentDeep}}",
          highlight = "{{bgHigh}}",
          none_text = "{{grey2}}",
          winbar = "{{grey6}}",

          text = "{{grey8}}",
          text_active = "{{textActive}}",
          text_inactive = "{{grey3}}",
          text_match = "{{accentPalest}}",
        },
        -- astrodark's hues, each nudged to the shell's palette at the same strength
        syntax = {
          red = "#ff7f9a",
          orange = "#f0a45a",
          yellow = "#f2c46b",
          green = "#9cc5a1",
          cyan = "#6cb6e6",   -- built-ins: a sky blue, lighter than the function blue
          blue = "#73a0ff",   -- functions, types: a true blue
          purple = "#d79ef0", -- keywords: purple-pink, apart from the blues
          text = "{{text}}",
          comment = "{{grey5}}",
          mute = "{{grey4}}",
        },
      },
    },
  },
}
