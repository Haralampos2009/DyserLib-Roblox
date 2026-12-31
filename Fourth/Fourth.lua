-- DyserLib Fourth Module Loader
-- Keep this file and all three Fourth_Part files in the same GitHub folder: Fourth/

local BASE_URL = "https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/main/Fourth/"

local PARTS = {
    "Fourth_Part_1.lua",
    "Fourth_Part_2.lua",
    "Fourth_Part_3.lua",
}

if type(loadstring) ~= "function" then
    error("[DyserLib] loadstring is not available.")
end

local chunks = {}

for index, fileName in ipairs(PARTS) do
    local url = BASE_URL .. fileName
    local ok, source = pcall(function()
        return game:HttpGet(url)
    end)

    if not ok or type(source) ~= "string" or #source == 0 then
        error("[DyserLib] Failed to load " .. fileName .. ": " .. tostring(source))
    end

    chunks[index] = source
end

local combinedSource = table.concat(chunks, "\n")
local compiled, compileError = loadstring(combinedSource)

if not compiled then
    error("[DyserLib] Compilation failed: " .. tostring(compileError))
end

local ok, result = pcall(compiled)
if not ok then
    error("[DyserLib] Runtime error: " .. tostring(result))
end

return result
