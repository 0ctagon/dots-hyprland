hl.bind("CTRL+SUPER+ALT+Slash", hl.dsp.exec_cmd("xdg-open ~/.config/hypr/custom/keybinds.lua"), {description = "Edit user keybinds"} )

-- Copilot key (Surface Pro 9 JP keyboard): sends Shift+Super+F23 (keycode 201)
hl.bind("SUPER + SHIFT + code:201", hl.dsp.global("quickshell:sidebarRightToggle"), { description = "Shell: Toggle right sidebar" })
