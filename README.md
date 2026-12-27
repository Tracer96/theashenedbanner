# The Ashened Banner

Guild addon for **World of Warcraft: Forever** (interface 16001).

- Embers for playing with the guild, with weekly and lifetime leaderboards
- 100 achievements, 38 badges and titles worn in guild chat
- Shoutouts, work orders, damage records and a monthly guild goal (the Pyre)
- Raise the Banner, a guild ceremony with music

## Install

1. Put this folder in `World of Warcraft\_forever_\Interface\AddOns`. It must be named `AshenBanner`.
2. Restart the game fully. `/reload` is only enough when nothing but existing `.lua` files changed.
3. Type `/ashen`.

## Commands

| Command | What it does |
|---|---|
| `/ashen` | Opens the window |
| `/ashen so <name>` | Gives a shoutout |
| `/ashen raise` | Raises the banner |
| `/ashen orders` | Opens work orders |
| `/ashen delay` | Shows how long your chat takes to arrive |
| `/ashen check` | Status report, for reporting a problem |

## Layout

- `Core/` points, achievements, syncing between members
- `UI/` the window and popups
- `Art/`, `Fonts/`, `Sound/` media. Fonts are under the SIL Open Font License, see `Fonts/OFL.txt`

The version is set in both `AshenBanner.toc` and `Core/Main.lua`.
