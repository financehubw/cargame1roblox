# Roblox Car Racing Game

## Setup (Roblox Studio)
1. New place → **Baseplate**; delete the default `Baseplate` and `SpawnLocation`.
2. ServerScriptService → Insert **Script** → paste `CarGame.server.lua`.
3. StarterPlayer → StarterPlayerScripts → Insert **LocalScript** → paste `HUD.client.lua`.
4. Press **Play**.

## How to play
- Step on a glowing pad → a car spawns and you're seated.
- **W/S** gas/brake-reverse, **A/D** steer, **Space** to jump out.
- Pass the white gate to start a lap; hit all yellow gates in order; back through white = lap done.
- Leaderboard shows Laps + Best Lap. Ramp on the right straight.

## Tweak
Top of `CarGame.server.lua`: `MAX_SPEED`, `TORQUE`, `STEER_ANGLE`, track size.
