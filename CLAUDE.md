# Multi-Biome Car Game (Roblox + Rojo)

Biomes: Mountain, Forest, Urban, Rural. Code lives on disk; Rojo syncs it into Studio.

## Toolchain
- `rokit.toml` pins Rojo. Run `rokit install` after cloning, then `rojo serve`.
- Never edit synced scripts inside Studio: changes are overwritten by the files here.
- Build/maps/meshes made in Studio stay in the place file (not tracked in git; `*.rbxl` is ignored).

## Folder → Studio mapping (`default.project.json`)
| Folder        | Studio location                                   | Runs on |
|---------------|---------------------------------------------------|---------|
| `src/server`  | `ServerScriptService.Server`                      | server  |
| `src/client`  | `StarterPlayer.StarterPlayerScripts.Client`       | client  |
| `src/shared`  | `ReplicatedStorage.Shared`                        | both (required) |

File suffixes:
- `Name.server.luau` → Script, `Name.client.luau` → LocalScript, `Name.luau` → ModuleScript.
- A folder containing `init.luau` becomes that ModuleScript (children nest under it).
- Require shared modules with `require(game:GetService("ReplicatedStorage").Shared.Config)`.

## Luau rules
- Start every new file with `--!strict`; add type annotations and `export type` for shared shapes.
- Use `task.wait`, `task.spawn`, `task.delay`, `task.defer`. Never `wait`, `spawn`, `delay`.
- Always use `game:GetService(...)`, never `game.Workspace`-style lookups.
- Use `.luau` extension for new files.
- Prefer `Instance.new(class)` then set `.Parent` last (no `Instance.new(class, parent)`).
- Use `+=` etc. compound ops, `//` floor division, string interpolation `` `{x}` ``.
- Disconnect connections / `Destroy()` instances you create when they're no longer needed.

## Server-authoritative design
- The server owns game state: laps, positions, race state, currency, spawning, biome loading.
- Clients send *intent only* via RemoteEvents (e.g. "boost on"); the server validates and applies.
- Never trust client values (speed, position, lap counts, damage). Rate-limit and sanity-check remotes.
- Clients handle input, camera, UI and cosmetic effects only.
- Remotes are created by the server (or declared in `src/shared`); clients `WaitForChild` them.

## Biomes
- One module per biome under `src/server/Biomes/` (e.g. `Mountain.luau`) exposing `build(parent: Folder)`.
- Shared biome names/settings go in `src/shared/Config.luau`.
