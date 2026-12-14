# Roblox Car Racing Game

## Setup (Roblox Studio)
1. New place → **Baseplate**; delete the default `Baseplate` and `SpawnLocation`.
2. ServerScriptService → Insert **Script** → paste `CarGame.server.lua`.
3. StarterPlayer → StarterPlayerScripts → Insert **LocalScript** → paste `HUD.client.lua`.
4. Press **Play**.

## How to play
- 4 glowing pads near spawn = 4 car types: **Sport** (fast), **Muscle** (grippy/torquey), **Truck** (heavy), **Kart** (nimble).
- **W/S** gas/brake-reverse, **A/D** steer, **Shift** nitro (bar refills), **Space** jump out.
- Races: step on the green **START RACE** pad while in a car, or it auto-starts 20s after anyone gets in a car.
  3-2-1-GO countdown, 3 laps vs 4 AI opponents. HUD shows your position + lap.
- Free drive between races: lap times still count (Laps / Best Lap / Wins on leaderboard).
- Winding 13-turn circuit with a jump ramp on the right straight.

## Tweak
Top of `CarGame.server.lua`: `TOTAL_LAPS`, `NUM_BOTS`, `AUTO_START`, nitro values, `CAR_TYPES` stats, `WP` (track waypoints — edit to reshape the track; AI + checkpoints follow it).
