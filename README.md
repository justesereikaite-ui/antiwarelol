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
- Everything is 15% bigger than on PC (`Library.MobileScale`). The window fills the space right of the two buttons and the screen height; the columns scroll.
- Tapping a keybind in `Toggle` mode triggers it. `Hold` keybinds need a keyboard.

PC input and window size are unchanged.

## Themes

The settings tab also has configs (create, load, overwrite, autoload) and switches for the watermark and keybind list.

The default theme is Red: solid dark with a red outline, like the two screen buttons. Red Glass and other glass themes are in the list. `Example.lua` is an empty menu with a settings tab where you can change each colour, set the glass strength (0 is solid), pick a built-in theme and save your own. Real background blur uses Roblox's `UIBlur` where the client has it; elsewhere the glass is plain transparency.
