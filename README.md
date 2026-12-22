# Float Clock

A resizable clock for the Omarchy desktop. Click the clock to switch between 24-hour time with seconds, 24-hour time without seconds, 12-hour time and an analog face. The clock follows your Omarchy theme and remembers the last style, date visibility and whether it was open.

![Float Clock in digital and analog modes](preview.png)

## Install

Requires Omarchy Shell with Quickshell and Hyprland. Developed on Omarchy 4.6.1. No extra packages, background services or network access are needed by the clock.

```sh
omarchy plugin add https://github.com/MisterHutch/float-clock.git --enable
omarchy-shell shell toggle io.github.misterhutch.float-clock '{}'
```

The second command opens or hides the clock. The plugin leaves your shortcuts and window rules alone.

## Make it float across workspaces

If Hyprland tiles the clock, add this rule to `~/.config/hypr/looknfeel.lua` to float and pin it. The rule matches only the Float Clock window.

```lua
o.window({ class = "^org.quickshell$", title = "^Float Clock$" }, {
  float = true, pin = true, size = { 340, 150 },
  tag = "-default-opacity", opacity = "1 1"
})
```

For a keyboard shortcut, add this line to `~/.config/hypr/bindings.lua` if **Super + Alt + C** is free.

```lua
o.bind("SUPER + ALT + C", "Toggle floating clock", "omarchy-shell shell toggle io.github.misterhutch.float-clock '{}'")
```

After editing either Lua file, run `hyprctl reload` and check `hyprctl configerrors`.

## Controls

| Action | Mouse | Keyboard with clock focused |
| --- | --- | --- |
| Cycle clock styles | Left click | Space |
| Show or hide the date | Right click | D |
| Hide the clock | | Esc |

Settings are stored locally in `~/.local/state/float-clock.json`. The clock stops ticking while hidden.

## Remove

```sh
omarchy plugin remove io.github.misterhutch.float-clock
```

Remove any shortcut and window rule you added above. The saved preferences can be kept for a future install or deleted separately.

## License

[MIT](LICENSE) © 2026 MisterHutch
