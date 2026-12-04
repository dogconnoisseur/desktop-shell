-- Desktop shell integration for Hyprland (Lua config).
-- Loaded from ~/.config/hypr/hyprland.lua with:
--   dofile(os.getenv("HOME") .. "/Documents/Projects/desktop_shell/hypr/shell.lua")

local shellDir = os.getenv("HOME") .. "/Documents/Projects/desktop_shell"
local launch = "qs -p " .. shellDir

-- Start once per session (not on every config reload).
hl.on("hyprland.start", function()
	hl.exec_cmd(launch)
end)

-- Frosted bar: blur behind the shell's layer surface, skipping transparent pixels.
-- Wrapped in pcall so a wrong field name can't break the rest of the config.
local ok, err = pcall(function()
	hl.layer_rule({
		name = "deskshell-blur",
		match = { namespace = "^deskshell$" },
		blur = true,
		ignore_alpha = 0.01,
	})
end)
if not ok then
	print("deskshell: layer rule failed: " .. tostring(err))
end

-- Restart the shell.
hl.bind("SUPER + SHIFT + B", hl.dsp.exec_cmd("pkill -x qs; " .. launch))
