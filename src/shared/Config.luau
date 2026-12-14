--!strict
-- Shared constants (ReplicatedStorage.Shared.Config). Safe to require from server and client.
export type Biome = "Mountain" | "Forest" | "Urban" | "Rural"

local Config = {
	Biomes = { "Mountain", "Forest", "Urban", "Rural" } :: { Biome },
	DefaultBiome = "Rural" :: Biome,
}

return Config
