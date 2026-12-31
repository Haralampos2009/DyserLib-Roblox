-- Second module: modular source loader. Keep part order unchanged.
if type(loadstring) ~= "function" then warn("[Dyser] loadstring is unavailable."); return end
local BASE_PARTS = {
    'https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/refs/heads/main/Dyser_Modular_Package/Second/Second_Part_1.lua',
    'https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/refs/heads/main/Dyser_Modular_Package/Second/Second_Part_2.lua',
    'https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/refs/heads/main/Dyser_Modular_Package/Second/Second_Part_3.lua',
}
local sourceParts = {}
for i, url in ipairs(BASE_PARTS) do
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if not ok or type(body) ~= "string" or #body == 0 then
        warn("[Dyser] Failed to load Second module part " .. tostring(i) .. ": " .. tostring(body))
        return
    end
    sourceParts[i] = body
end
local combined = table.concat(sourceParts, "\n")
local chunk, compileError = loadstring(combined)
if not chunk then warn("[Dyser] Second module compile error: " .. tostring(compileError)); return end
return chunk()
