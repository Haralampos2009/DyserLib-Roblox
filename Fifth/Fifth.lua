
-- ===================== DYSER FIFTH MODULE =====================
-- Main entry point for the fifth module.

local FOURTH_URL = "https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/main/Fourth/Fourth.lua"

if type(loadstring) ~= "function" then
    error("[Dyser] loadstring is not available.")
end

local okGet, body = pcall(function()
    return game:HttpGet(FOURTH_URL)
end)

if not okGet or type(body) ~= "string" or #body == 0 then
    error("[Dyser] Download of Fourth failed: " .. tostring(body))
end

local chunk, compileError = loadstring(body)

if not chunk then
    error("[Dyser] Fourth compilation failed: " .. tostring(compileError))
end

local okRun, Fourth = pcall(chunk)

if not okRun or type(Fourth) ~= "table" or type(Fourth.start) ~= "function" then
    error("[Dyser] Fourth did not return a valid module: " .. tostring(Fourth))
end

Fourth.start(function(ctx)
    if not ctx or not ctx.Window then
        warn("[Dyser] Window context is unavailable.")
        return
    end

    local Tab = ctx.Window:AddTopTab("Five")
    local Page = Tab:AddSideTab("General")

    Page:AddToggle({
        Text = "Fifth Toggle",
        Default = false,
        Callback = function(on)
            print("[Dyser] Fifth Toggle:", on)
        end
    })
end)
