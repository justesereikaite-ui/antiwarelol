# antiwarelol

RIVALS menu for Roblox executors, built on a pinned LinoriaLib. `main.lua` is the script, `loader.lua` always runs the newest commit.

## Every reply after a change

- Give the loadstring:
  ```lua
  loadstring(game:HttpGet("https://raw.githubusercontent.com/justesereikaite-ui/antiwarelol/chatclaude/adoring-noether-kbeoou/loader.lua"))()
  ```
  Once the branch is merged and deleted, use `main` in place of the branch name. `Config.ScriptUrl` in `main.lua` needs the same change.
- Attach the code: `main.lua` and `loader.lua`.
- Name the version, which is the first 7 characters of the pushed commit.
- When the menu changes, show pictures at phone size (844 x 390). Say that they are renders if they are not from the game.

## Checks before pushing

- Compile `main.lua` and `loader.lua` with `luau-compile --null` at `-O0`, `-O1` and `-O2`. Luau allows at most 200 locals per function, and only `-O0` shows when `main.lua` goes over that.
- Keep each section of `main.lua` in its own `do ... end` block, and only declare shared names outside of it.
- Names taken from the game are checked at runtime. Do not call one confirmed unless it was seen in the game.
