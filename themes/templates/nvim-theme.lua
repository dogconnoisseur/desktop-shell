-- Written by islet/scripts/theme from themes/templates/nvim-theme.lua (the Settings app's
-- Appearance page): change the template, not this file, or the next theme change undoes it.
-- AstroNvim's own astrodark, on the shell's colours (islet/config/Theme.qml) so it
-- matches Alacritty, Zellij and the rest: astrodark's hues and contrast, each colour nudged to
-- the shell's palette, on a neutral grey background with darker bars and grey borders,
-- a selection tinted with the theme's accent (as astrodark tints its own), and the accent.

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
          border = "{{grey2}}",
          scrollbar = "{{accentLight}}",
          current_line = "{{bgRaised}}",
          selection = "{{selection}}",
          menu_selection = "{{selection}}",
          highlight = "{{bgHigh}}",
          none_text = "{{grey2}}",
          winbar = "{{grey6}}",

          text = "{{grey8}}",
          text_active = "{{textActive}}",
          text_inactive = "{{grey3}}",
          text_match = "{{accentPalest}}",
        },
        -- The theme's code colours (themes/<id>.json, code*): keywords in the theme's own colour,
        -- the rest astrodark's hues leaning toward it, errors always red
        syntax = {
          red = "{{codeRed}}", -- errors
          orange = "{{codeOrange}}", -- numbers, booleans
          yellow = "{{codeYellow}}", -- constants
          green = "{{codeGreen}}", -- strings
          cyan = "{{codeCyan}}", -- built-ins
          blue = "{{codeBlue}}", -- functions, types
          purple = "{{codePurple}}", -- keywords
          text = "{{text}}",
          comment = "{{codeComment}}",
          mute = "{{grey4}}",
        },
      },
    },
  },
}
