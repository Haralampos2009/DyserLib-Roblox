-- ===================== DYSER FIFTH MODULE =====================
-- Run THIS file. It loads the modular fourth module and adds your own functions on top of it.

local FOURTH_URL = "https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/refs/heads/main/Dyser_Modular_Package/Fourth/Fourth.lua"

if type(loadstring) ~= "function" then warn("[Dyser] loadstring is unavailable."); return end
local okGet, body = pcall(function() return game:HttpGet(FOURTH_URL) end)
if not okGet or type(body) ~= "string" or #body < 200 then warn("[Dyser] Download of the fourth module failed: " .. tostring(body)); return end
local chunk, compileError = loadstring(body)
if not chunk then warn("[Dyser] The fourth module has an error: " .. tostring(compileError)); return end
local okRun, Fourth = pcall(chunk)
if not okRun or type(Fourth) ~= "table" or type(Fourth.start) ~= "function" then
    warn("[Dyser] The fourth module did not start: " .. tostring(Fourth)); return
end

Fourth.start(function(ctx)
    -- ctx.Dyser, ctx.Window, ctx.Nav, ctx.gconnect, ctx.addCleanup,
    -- ctx.Radar, ctx.Compass, ctx.StatsWindow, ctx.PlayerWindow, ctx.Overlay, ctx.Tabs
    local Tab = ctx.Window:AddTopTab("Five")
    local Page = Tab:AddSideTab("General")
    Page:AddToggle({ Text = "Fifth Toggle", Default = false, Callback = function(on)
        -- your code here
    end })
end)
