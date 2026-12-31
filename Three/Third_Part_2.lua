            effect.Enabled = look.on
        end

        Tab:AddSection("Game colors (in the game)")
        Tab:AddToggle({ Text = "Color Correction", Default = false, Callback = function(on) look.on = on; applyLook() end })
        Tab:AddColorPicker({ Text = "Game Tint", Default = WHITE, Callback = function(c) look.tint = c; applyLook() end })
        -- the sliders show 0..100, 50 is "normal"
        Tab:AddSlider({ Text = "Game Brightness", Min = 0, Max = 100, Default = 50, Callback = function(a) look.brightness = (a - 0.5) * 1.2; applyLook() end })
        Tab:AddSlider({ Text = "Game Contrast", Min = 0, Max = 100, Default = 50, Callback = function(a) look.contrast = (a - 0.5) * 1.6; applyLook() end })
        Tab:AddSlider({ Text = "Game Saturation", Min = 0, Max = 100, Default = 50, Callback = function(a) look.saturation = (a - 0.5) * 2; applyLook() end })

        -- Fullbright and the ambient color change the game's lighting; the old values are kept and put back when switched off
        local lightingSaved = {}
        local function saveLighting(prop)
            if lightingSaved[prop] == nil then lightingSaved[prop] = { Lighting[prop] } end
        end
        local function restoreLighting(prop)
            local box = lightingSaved[prop]
            if box then pcall(function() Lighting[prop] = box[1] end); lightingSaved[prop] = nil end
        end
        local fullbrightOn, ambientOn, ambientColor = false, false, Color3.fromRGB(150, 150, 170)
        local function applyLighting()
            if fullbrightOn then
                for _, prop in ipairs({ "Brightness", "Ambient", "OutdoorAmbient", "GlobalShadows", "FogEnd" }) do saveLighting(prop) end
                Lighting.Brightness = 3; Lighting.GlobalShadows = false; Lighting.FogEnd = 1e6
                Lighting.Ambient = Color3.fromRGB(190, 190, 190); Lighting.OutdoorAmbient = Color3.fromRGB(190, 190, 190)
            elseif ambientOn then
                saveLighting("Ambient"); saveLighting("OutdoorAmbient")
                Lighting.Ambient = ambientColor; Lighting.OutdoorAmbient = ambientColor
                for _, prop in ipairs({ "Brightness", "GlobalShadows", "FogEnd" }) do restoreLighting(prop) end
            else
                for _, prop in ipairs({ "Brightness", "Ambient", "OutdoorAmbient", "GlobalShadows", "FogEnd" }) do restoreLighting(prop) end
            end
        end
        task.spawn(function()   -- a game may set its light again: keep ours while it is switched on
            while rawget(_G, "DyserGeneration") == generation do   -- (stops when the menu is started again)
                task.wait(0.5)
                if fullbrightOn or ambientOn then pcall(applyLighting) end
            end
        end)
        Tab:AddToggle({ Text = "Fullbright", Default = false, Callback = function(on) fullbrightOn = on; applyLighting() end })
        Tab:AddToggle({ Text = "Ambient Color", Default = false, Callback = function(on) ambientOn = on; applyLighting() end })
        Tab:AddColorPicker({ Text = "Ambient", Default = ambientColor, Callback = function(c) ambientColor = c; if ambientOn then applyLighting() end end })

        Tab:AddButton({ Text = "Reset Calibration", Callback = function()
            for _, name in ipairs({ "Screen Overlay", "Color Correction", "Fullbright", "Ambient Color" }) do Dyser:SetToggle(name, false) end
            Dyser:SetSlider("Overlay Strength", 0.2); Dyser:SetSlider("Overlay Lighten", 0.01)
            for _, name in ipairs({ "Game Brightness", "Game Contrast", "Game Saturation" }) do Dyser:SetSlider(name, 0.5) end
        end })

        -- ---------- FPS booster ----------
        local booster = { light = false, hard = false, lightApplied = false, session = 0 }
        local capChanged = false
        local lightStore = setmetatable({}, { __mode = "k" })   -- thing -> { property -> { old value } }
        local hardStore = setmetatable({}, { __mode = "k" })
        local function put(store, thing, prop, value)   -- sets a property and remembers the old value
            pcall(function()
                local saved = store[thing]
                if not saved then saved = {}; store[thing] = saved end
                if saved[prop] == nil then saved[prop] = { thing[prop] } end
                thing[prop] = value
            end)
        end
        local function restore(store)
            for thing, props in pairs(store) do
                for prop, box in pairs(props) do pcall(function() thing[prop] = box[1] end) end
            end
            for thing in pairs(store) do store[thing] = nil end
        end

        -- Light: lowest quality, no shadows, no post effects, no grass
        local function applyLight()
            booster.lightApplied = true
            pcall(function()
                local rendering = settings().Rendering
                booster.oldQuality = rendering.QualityLevel
                rendering.QualityLevel = Enum.QualityLevel.Level01
            end)
            put(lightStore, Lighting, "GlobalShadows", false)
            local function effects(container)
                for _, e in ipairs(container:GetChildren()) do
                    if e.Name ~= "DyserColor" and (e:IsA("BloomEffect") or e:IsA("BlurEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect")) then
                        put(lightStore, e, "Enabled", false)
                    end
                end
            end
            effects(Lighting)
            if workspace.CurrentCamera then effects(workspace.CurrentCamera) end
            put(lightStore, workspace.Terrain, "Decoration", false)
        end
        local function restoreLight()
            booster.lightApplied = false
            restore(lightStore)
            pcall(function() if booster.oldQuality then settings().Rendering.QualityLevel = booster.oldQuality end end)
        end
        local function updateLight()   -- the light level is on when either of the two switches is on
            local want = booster.light or booster.hard
            if want and not booster.lightApplied then applyLight() elseif not want and booster.lightApplied then restoreLight() end
        end

        -- Hard: plain materials, no textures, no particles, flat water, simple meshes (also for things that appear later)
        local function hardThing(inst)
            if inst:IsA("BasePart") then
                if not inst:IsA("Terrain") then
                    put(hardStore, inst, "Material", Enum.Material.SmoothPlastic)
                    put(hardStore, inst, "Reflectance", 0)
                    put(hardStore, inst, "CastShadow", false)
                end
            elseif inst:IsA("Decal") or inst:IsA("Texture") then
                put(hardStore, inst, "Transparency", 1)
            elseif inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam") or inst:IsA("Fire") or inst:IsA("Smoke") or inst:IsA("Sparkles") then
                put(hardStore, inst, "Enabled", false)
            end
        end
        local function applyHard()
            booster.session = booster.session + 1
            local mine = booster.session
            pcall(function()
                local rendering = settings().Rendering
                booster.oldMesh = rendering.MeshPartDetailLevel
                rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level04
            end)
            local terrain = workspace.Terrain
            put(hardStore, terrain, "WaterWaveSize", 0); put(hardStore, terrain, "WaterWaveSpeed", 0)
            put(hardStore, terrain, "WaterReflectance", 0); put(hardStore, terrain, "WaterTransparency", 0)
            booster.hardConn = workspace.DescendantAdded:Connect(function(inst) if booster.hard then hardThing(inst) end end)
            task.spawn(function()   -- the big job runs in small pieces so the game does not freeze
                local count = 0
                for _, inst in ipairs(workspace:GetDescendants()) do
                    if booster.session ~= mine or not booster.hard then return end
                    hardThing(inst)
                    count = count + 1
                    if count % 400 == 0 then task.wait() end
                end
                Dyser:AddLog("FPS Booster (Hard) is on: " .. count .. " things simplified", COLORS.accent)
            end)
        end
        local function restoreHard()
            booster.session = booster.session + 1   -- stops a job that is still running
            if booster.hardConn then booster.hardConn:Disconnect(); booster.hardConn = nil end
            restore(hardStore)
            pcall(function() if booster.oldMesh then settings().Rendering.MeshPartDetailLevel = booster.oldMesh end end)
        end

        Tab:AddSection("FPS Booster (can be detected)")
        Tab:AddToggle({ Text = "FPS Booster (Light)", Default = false, Callback = function(on)
            booster.light = on; updateLight()
            if on then Dyser:AddLog("FPS Booster (Light) is on", COLORS.accent) end
        end })
        Tab:AddToggle({ Text = "FPS Booster (Hard)", Default = false, Callback = function(on)
            booster.hard = on
            if on then applyHard() else restoreHard() end
            updateLight()
        end })
        if typeof(setfpscap) == "function" then
            local caps = { 60, 120, 240, 9999 }
            local armed = false   -- the list may report its starting choice while it is being built: that must not change your cap
            Tab:AddDropdown({ Text = "FPS Cap", Default = 1, Options = { "60 (normal)", "120", "240", "Unlimited" },
                Callback = function(i) if armed then capChanged = true; pcall(setfpscap, caps[i] or 60) end end })
            armed = true
        end

        -- the factory reset undoes everything this tab changed in the game
        table.insert(cleanups, function()
            booster.hard = false; booster.light = false
            restoreHard(); updateLight()
            fullbrightOn = false; ambientOn = false
            pcall(applyLighting)
            pcall(function() effect:Destroy() end)
            pcall(function() overlayGui:Destroy() end)
            if capChanged and typeof(setfpscap) == "function" then pcall(setfpscap, 60) end
        end)
    end)
    if not okScreen then warn("[Dyser] The Screen tab could not be built: " .. tostring(errScreen)) end

    -- ── Config link (Settings > Config Link) ───────────────────────────────
    -- Share your whole setup in one piece of text:
    --   * Copy Preset Link : reads EVERYTHING that is set in the menu and copies it as one link
    --   * Paste Link + Load From Link : applies a link (yours or from a friend): the whole menu takes the setup at once.
    --                        Without a pasted link the clipboard is used.
    -- What is in a link: EVERYTHING the menu has: every toggle (function on / off), every slider, every color (the color
    -- scheme, the styling, the colors of the Screen tab, the cursor, ...), every dropdown choice (language, menu size, radar
    -- range, ...), every text box, every key (the keys of the rebinds, also the menu hotkey, and the keys of the "key + switch"
    -- rows), the place of every function and the order of the tabs, the tabs that are in the Trash, which sections are folded,
    -- the two folded panels, which tabs are open, and where the menu window and the player window stand on the screen.
    -- A link looks like  dyserlib://preset/...  and contains the settings themselves, so it needs no server. It can also be
    -- shared as a web address: put the link into any text file on the web (Pastebin, a GitHub raw file) and paste that
    -- address; Load From Link downloads the text and applies it.
    -- A link only holds names and values (true / false, numbers, colors, texts, key names). Nothing in it is ever run as code,
    -- and a name the menu does not have is ignored. Applying a link really does switch the functions in it on or off (also
    -- Fullbright, the FPS boosters, ... if they were on for the sender).
    -- Two things depend on your executor: the key of a "key + switch" row can only be put on a row with firesignal (the library
    -- gives no other way), and a color is typed into the picker's own box, which needs the box to take the keyboard focus.
    -- The log tells how many of each were put on the menu.
    do
        local Settings = Nav and Nav.settingsTab
        if Settings then
            local HttpService = game:GetService("HttpService")
            local window = Second.UI.screenGui:FindFirstChild("MenuWindow")
            local ACCENT, PINK = Second.UI.COLORS.accent, Second.UI.COLORS.pink
            local FONT_BOLD = Second.UI.FONTS.bold
            local PREFIX = "dyserlib://preset/"
            local SKIP = { ["Paste Link"] = true }   -- the box the link is pasted in is not part of the setup

            -- base64: the link is the settings as text (JSON) written in letters and digits
            local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
            local function b64encode(data)
                return ((data:gsub(".", function(x)
                    local r, b = "", x:byte()
                    for i = 8, 1, -1 do r = r .. (b % 2 ^ i - b % 2 ^ (i - 1) > 0 and "1" or "0") end
                    return r
                end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
                    if #x < 6 then return "" end
                    local c = 0
                    for i = 1, 6 do c = c + (x:sub(i, i) == "1" and 2 ^ (6 - i) or 0) end
                    return B64:sub(c + 1, c + 1)
                end) .. ({ "", "==", "=" })[#data % 3 + 1])
            end
            local function b64decode(data)
                data = data:gsub("[^" .. B64 .. "=]", "")
                return ((data:gsub(".", function(x)
                    if x == "=" then return "" end
                    local r, f = "", (B64:find(x, 1, true) - 1)
                    for i = 6, 1, -1 do r = r .. (f % 2 ^ i - f % 2 ^ (i - 1) > 0 and "1" or "0") end
                    return r
                end)):gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
                    if #x ~= 8 then return "" end
                    local c = 0
                    for i = 1, 8 do c = c + (x:sub(i, i) == "1" and 2 ^ (8 - i) or 0) end
                    return string.char(c)
                end))
            end

            -- ---------- reading the menu ----------
            local function rowName(row)   -- the English name of a row, header or note
                local label = row:FindFirstChild("Label")
                if label and label:IsA("TextLabel") and label.Text ~= "" then return Nav.textOf(label) end
                for _, d in ipairs(row:GetDescendants()) do
                    if d:IsA("TextLabel") and d.Text ~= "" then return Nav.textOf(d) end
                end
            end
            local function pageKey(page)   -- "L|Main|Visuals" for a page of a left tab, "R|Settings" for a right-hand one
                local pane = page.Parent
                if pane and pane.Name:sub(-9) == "_LeftPane" then return "L|" .. pane.Name:sub(1, -10) .. "|" .. page.Name:sub(1, -5) end
                if pane and pane.Name == "RightPane" then return "R|" .. page.Name:sub(1, -5) end
            end
            local function menuPages()
                local list = {}
                for _, page in ipairs(window:GetDescendants()) do
                    if page:IsA("ScrollingFrame") and page.Name:sub(-4) == "Page" and page.Name ~= "InfoPage" and page.Name ~= "HistoryPage" then
                        local key = pageKey(page)
                        if key then list[#list + 1] = { page = page, key = key } end
                    end
                end
                return list
            end
            local function sortedItems(page)   -- the things on a page in the order they are shown
                local list = {}
                for i, c in ipairs(page:GetChildren()) do
                    if c:IsA("GuiObject") then list[#list + 1] = { obj = c, idx = i } end
                end
                table.sort(list, function(x, y)
                    if x.obj.LayoutOrder ~= y.obj.LayoutOrder then return x.obj.LayoutOrder < y.obj.LayoutOrder end
                    return x.idx < y.idx
                end)
                local out = {}
                for _, e in ipairs(list) do out[#out + 1] = e.obj end
                return out
            end
            local function menuRows()   -- every function row (a row with a "Label"): its English name and the row
                local list = {}
                for _, p in ipairs(menuPages()) do
                    for _, row in ipairs(p.page:GetChildren()) do
                        local label = row:IsA("Frame") and row:FindFirstChild("Label")
                        if label and label:IsA("TextLabel") then list[#list + 1] = { row = row, name = Nav.textOf(label) } end
                    end
                end
                return list
            end
            local function hexBoxOf(row)   -- the "#RRGGBB" box of a color picker
                for _, d in ipairs(row:GetDescendants()) do
                    if d:IsA("TextBox") and d.Text:match("^#%x%x%x%x%x%x$") then return d end
                end
            end
            local function sliderFillOf(row)   -- the bar of a slider (it has a number on its right)
                local fill, hasNumber
                for _, c in ipairs(row:GetChildren()) do
                    if c:IsA("Frame") and c:FindFirstChildOfClass("UIGradient") then fill = c end
                    if c:IsA("TextLabel") and c.Name ~= "Label" and c.AnchorPoint.X == 1 and tonumber(c.Text) then hasNumber = true end
                end
                return hasNumber and fill or nil
            end
            local function buttonsOf(row)
                local list = {}
                for _, c in ipairs(row:GetChildren()) do if c:IsA("TextButton") then list[#list + 1] = c end end
                return list
            end
            local function rowByName(name)
                for _, e in ipairs(menuRows()) do if e.name == name then return e.row end end
            end

            -- the state of the whole menu
            local function collect()
                local config = { v = 3, t = {}, s = {}, c = {}, d = {}, i = {}, k = {}, b = {}, p = {}, o = {}, x = {}, f = {} }
                for _, e in ipairs(menuRows()) do   -- switches, sliders, colors
                    if not SKIP[e.name] then
                        local hexBox = hexBoxOf(e.row)
                        if hexBox then
                            config.c[e.name] = hexBox.Text
                        else
                            local state = Dyser:GetToggleState(e.name)
                            if state ~= nil then
                                config.t[e.name] = state and 1 or 0
                            else
                                local fill = sliderFillOf(e.row)
                                if fill then config.s[e.name] = math.floor(fill.Size.X.Scale * 1000 + 0.5) / 1000 end
                            end
                        end
                    end
                end
                for _, control in ipairs(Nav.controls or {}) do   -- dropdown choices, texts, keys
                    local row = control.name and not SKIP[control.name] and rowByName(control.name)
                    if row then
                        if control.kind == "AddDropdown" and control.options then
                            local header = buttonsOf(row)[1]
                            local shown = header and header:FindFirstChildWhichIsA("TextLabel")
                            for index, option in ipairs(control.options) do
                                if shown and Nav.textOf(shown) == option then config.d[control.name] = index end
                            end
                        elseif control.kind == "AddInput" then
                            for _, d in ipairs(row:GetDescendants()) do
                                if d:IsA("TextBox") then config.i[control.name] = d.Text; break end
                            end
                        elseif control.kind == "AddRebind" then
                            local keyButton = buttonsOf(row)[1]
                            if keyButton and pcall(function() return Enum.KeyCode[keyButton.Text] end) and Enum.KeyCode[keyButton.Text] then
                                config.k[control.name] = keyButton.Text
                            end
                        end
                    end
                end
                -- the pages as they would be with NOTHING in the Trash as a tab: the functions of a tab that was put away are written
                -- under their own pages (in their old order), and the tab itself is written in "x"
                local packed, extra = {}, {}
                for _, package in ipairs(Nav.trashPackages or {}) do
                    packed[package.banner] = true
                    local perPage = {}
                    for _, it in ipairs(package.items) do
                        packed[it.obj] = true
                        perPage[it.page] = perPage[it.page] or {}
                        table.insert(perPage[it.page], it)
                    end
                    for pg, list in pairs(perPage) do
                        table.sort(list, function(x, y) return x.order < y.order end)
                        local key = pageKey(pg)
                        if key then
                            extra[key] = extra[key] or {}
                            for _, it in ipairs(list) do
                                local name = rowName(it.obj)
                                if name then table.insert(extra[key], name) end
                            end
                        end
                    end
                    config.x[#config.x + 1] = { package.kind, package.name, package.top }
                end
                for _, p in ipairs(menuPages()) do   -- where every function is, in the order shown
                    local names = {}
                    for _, name in ipairs(extra[p.key] or {}) do names[#names + 1] = name end
                    for _, item in ipairs(sortedItems(p.page)) do
                        if not packed[item] then
                            local name = rowName(item)
                            if name then names[#names + 1] = name end
                        end
                    end
                    config.p[p.key] = names
                end
                for _, d in ipairs(window:GetDescendants()) do   -- the order of the side tabs
                    if d:IsA("ScrollingFrame") and d.Name:sub(-10) == "_SidePanel" then
                        local names = {}
                        for _, item in ipairs(sortedItems(d)) do
                            local label = item:IsA("TextButton") and item:FindFirstChildWhichIsA("TextLabel")
                            if label then names[#names + 1] = Nav.textOf(label) end
                        end
                        config.o["S|" .. d.Name:sub(1, -11)] = names
                    end
                end
                local top = {}   -- the order of the top tabs
                for _, e in ipairs(Nav.topTabBtns) do top[#top + 1] = e end
                table.sort(top, function(x, y) return x.button.LayoutOrder < y.button.LayoutOrder end)
                local topNames = {}
                for _, e in ipairs(top) do topNames[#topNames + 1] = e.name end
                config.o["T"] = topNames

                -- the keys of the "key + switch" rows (a key button and the small x / check box)
                for _, e in ipairs(menuRows()) do
                    local list = buttonsOf(e.row)
                    if #list == 2 and not SKIP[e.name] then
                        local keyButton, hasBox
                        for _, b in ipairs(list) do
                            if b.Text == "x" or b.Text == "✓" then hasBox = true else keyButton = b end
                        end
                        if hasBox and keyButton and keyButton.Text ~= "None" and keyButton.Text ~= "..." then config.b[e.name] = keyButton.Text end
