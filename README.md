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
- A `Menu` button (draggable) opens and closes the window.
- The window is drawn at `Library.MobileScale` (0.85) and made shorter if it does not fit the screen. Set `Library.MobileScale` before `CreateWindow` to change it.
- Tapping a keybind in `Toggle` mode triggers it. `Hold` keybinds need a keyboard.

PC behaviour and window size are unchanged.
