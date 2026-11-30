-----------------------------------------------------
---- SHELL THEME COLORS ----
-----------------------------------------------------
-- Mirrors quickshell/themes/Material3.qml and hyprlock.conf exactly, so the
-- compositor, the shell and the lock screen share one palette. Role names
-- stay M3-shaped (primary / surface / outline) even though the hues now come
-- from gruvbox-material rather than a generated tonal palette.

local M = {}

M.primary = "e78a4e"              -- orange
M.on_primary = "1d2021"
M.primary_container = "6b3d18"
M.on_primary_container = "f5cba0"

M.secondary = "89b482"            -- aqua
M.on_secondary = "1d2021"
M.secondary_container = "33422f"
M.on_secondary_container = "d3e0c4"

M.tertiary = "d8a657"             -- yellow
M.on_tertiary = "1d2021"
M.tertiary_container = "5c4720"
M.on_tertiary_container = "f2dcb0"

M.error = "ea6962"                -- red
M.on_error = "1d2021"
M.error_container = "5f2320"
M.on_error_container = "f7d2ce"

M.background = "1d2021"
M.on_background = "d4be98"
M.surface = "1d2021"
M.on_surface = "d4be98"
M.surface_variant = "45403d"
M.on_surface_variant = "a89984"

M.outline = "7c6f64"
M.outline_variant = "3c3836"

M.surface_container_lowest = "171a1a"
M.surface_container_low = "232626"
M.surface_container = "282828"
M.surface_container_high = "32302f"
M.surface_container_highest = "45403d"

-- Extra status hues, matching Material3.qml's `success` / `info` roles.
M.success = "a9b665"              -- green
M.info    = "7daea3"              -- blue

-- The values above are only a fallback. The active quickshell theme writes
-- modules/theme_colors.lua (scripts/apply-theme.py); when it exists its roles
-- replace these, plus `rounding` (the theme's large corner radius).
local ok, theme = pcall(require, "modules.theme_colors")
if ok and type(theme) == "table" then
	for k, v in pairs(theme) do M[k] = v end
end

-- Helper: build an rgba(...) string from a hex color + alpha (0-255 hex)
function M.rgba(hex, alpha)
	alpha = alpha or "ff"
	return "rgba(" .. hex .. alpha .. ")"
end

return M
