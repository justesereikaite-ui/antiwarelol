# antiwarelol
claude dont use shit


## LinoriaLib with touch support

A copy of [LinoriaLib](https://github.com/violin-suzutsuki/LinoriaLib) (commit `1be38aa`, MIT licence, see `LICENSE`) with touch input added to `Library.lua`.

```lua
loadstring(game:HttpGet('https://raw.githubusercontent.com/justesereikaite-ui/antiwarelol/chatclaude/nice-faraday-s6oq4y/Example.lua'))()
```

To use only the library in your own script:

```lua
local repo = 'https://raw.githubusercontent.com/justesereikaite-ui/antiwarelol/chatclaude/nice-faraday-s6oq4y/'
local Library = loadstring(game:HttpGet(repo .. 'Library.lua'))()
```

After merging into `main`, replace `chatclaude/nice-faraday-s6oq4y` with `main` here and in `Example.lua`.

On a touch device without a mouse:

- Tap to click, swipe to scroll, hold for half a second for the right-click action.
- `Toggle UI` opens and closes the window. `Lock UI` stops the window from being dragged. The two buttons look like the ones in [mstudio45/LinoriaLib](https://github.com/mstudio45/LinoriaLib) (MIT) and can be dragged.
- The window is the PC one with the same layout, drawn 2% smaller (`Library.MobileScale`, 0.98). On a screen lower than the window, the bottom runs off the screen. To see all of the default 550x600 window on a sideways phone, set `Library.MobileScale = 0.55` before `CreateWindow`.
- Tapping a keybind in `Toggle` mode triggers it. `Hold` keybinds need a keyboard.

PC behaviour and window size are unchanged.
