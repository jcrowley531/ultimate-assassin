# Ultimate Assassin (Godot 4.8)

Open `project.godot` in Godot 4.8 or newer and press F5 to play.

## Playing with friends on Steam
1. Everyone starts Steam and signs in, then opens the game.
2. One person picks **Host a game on Steam** and presses **Invite** next to a friend's name.
3. The friend accepts the invite in Steam chat, or picks **Join a friend**. You need to be Steam friends.

The game uses Valve's shared test ID (480), so Steam shows it as "Spacewar". To publish it, sign up at
partner.steamgames.com, get your own App ID, and change `STEAM_APP_ID` at the top of `scripts/net.gd`.

## Where things are
| File | What it does |
|---|---|
| `scripts/sim.gd` | The rules: blasters, rounds, darts, computer players. Speeds and ranges are at the top. |
| `scripts/game_map.gd` | Walls, windows and routes |
| `scripts/match_view.gd` | Camera, controls, sounds and effects |
| `scripts/net.gd` | Steam and network play |
| `scripts/menu.gd`, `scripts/hud.gd` | Menus and what's on screen during a match |
| `scenes/world.tscn` | The house and yard. Open it to change the lighting or add things. |

To add cover: put your model in `world.tscn`, then add a `CollisionShape3D` with a box under `Solids`.
It blocks players, darts and sight, and computer players avoid it. Move and resize boxes freely, but don't rotate them.

## Making the Windows game again
Project > Export > Windows > Export Project. Godot offers to download the export templates the first time.
Send friends the `.exe` together with the two `.dll` files next to it. They must stay in the same folder.
