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

The default theme is Red: solid dark with a red outline, like the two screen buttons. Red Glass and other glass themes are in the list. In the Settings tab you can change each colour, set the glass strength (0 is solid), pick a built-in theme and save your own. Real background blur uses Roblox's `UIBlur` where the client has it; elsewhere the glass is plain transparency.

## Rivals

`Example.lua` is the menu for RIVALS, with the tabs Main, HvH, Visuals and Settings. HvH and Visuals are empty for now. `Rivals.lua` holds the silent aim and the FOV circle.

- Silent aim gets the local fighter from `FighterController` and overrides its `GetCameraData` with `rawset`. Turning it off or unloading the menu puts the original back.
- It picks the enemy closest to the crosshair inside the circle. Options: hit part (Head, Body, Closest) and visible only. Throwables are left alone.
- FOV circle: radius 10 to 1000, thickness, outline and fill colour with transparency.
- The status line in Main says what is wrong if a game module is missing.

All names taken from the game are at the top of `Rivals.lua` with their source. They have not been checked in a live client.
