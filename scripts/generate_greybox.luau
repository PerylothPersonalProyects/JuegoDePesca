--!strict
-- CLI del mundo greybox: regenera `src/Workspace/GreyboxWorld.rbxmx` desde FishingConfig.
-- Uso: `lune run scripts/generate_greybox.luau`. No editar el .rbxmx a mano: cambiar números
-- en `Shared/FishingConfig.luau` y volver a correr este script.

local fs = require("@lune/fs")
local greybox = require("./greybox_model")

local OUTPUT_PATH = "src/Workspace/GreyboxWorld.rbxmx"

local xml = greybox.build()
if not fs.isDir("src/Workspace") then
	fs.writeDir("src/Workspace")
end
fs.writeFile(OUTPUT_PATH, xml)

print(string.format("[greybox] escribí %s (%d bytes)", OUTPUT_PATH, #xml))
