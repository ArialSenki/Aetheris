-- Load the user's unmodified Hyprland profile before Aetheris extensions.
dofile(os.getenv("HOME") .. "/.config/aetheris/hypr/hyprland.lua")
local prefix = os.getenv("AETHERIS_SESSION")
if prefix and not aetheris_windows then
    dofile(prefix .. "/lib/mantenimiento/ventanas.lua")
end
