-- Underlay host integration overrides for Omarchy (Hyprland Lua config).
-- Loaded from ~/.local/state/omarchy/toggles/hypr/zz-underlay.lua after user
-- configs, leaving ~/.config/hypr untouched.

hl.config({
  input = {
    touchpad = {
      tap_to_click = true,
      clickfinger_behavior = true,
      disable_while_typing = true,
    },
  },
})
