                    end
                end
                -- sections that are folded: "page|section" = 1
                for _, p in ipairs(menuPages()) do
                    for _, item in ipairs(p.page:GetChildren()) do
                        if item:IsA("Frame") and item:GetAttribute("DyserSection") and Nav.sectionCollapsed and Nav.sectionCollapsed(item) then
                            local name = rowName(item)
                            if name then config.f[p.key .. "|" .. name] = 1 end
                        end
                    end
                end
                -- the two big panels (folded with the arrows next to General and Preview)
                if Nav.panelsFolded then
                    local st = Nav.panelsFolded()
                    config.u = { st.left and 1 or 0, st.right and 1 or 0 }
                end
                -- which tabs are open
                local sel = {}
                for _, e in ipairs(Nav.topTabBtns) do if e.button == Nav.selectedTop then sel.top = e.name end end
                if sel.top then
                    local pane = window:FindFirstChild(sel.top .. "_LeftPane", true)
                    for _, c in ipairs(pane and pane:GetChildren() or {}) do
                        if c:IsA("ScrollingFrame") and c.Name:sub(-4) == "Page" and c.Visible then sel.side = c.Name:sub(1, -5) end
                    end
                end
                for _, e in ipairs(Nav.rightTabBtns) do if e.button == Nav.selectedRight then sel.right = e.name end end
                config.sel = sel
                -- where the windows stand
                local pos = window.Position
                config.w = { pos.X.Scale, pos.X.Offset, pos.Y.Scale, pos.Y.Offset }
                local playerWindow = Second.UI.screenGui:FindFirstChild("DyserPlayerInfo")
                if playerWindow then
                    local q = playerWindow.Position
                    config.pw = { q.X.Scale, q.X.Offset, q.Y.Scale, q.Y.Offset }
                end
                return config
            end
            local function makeLink(config) return PREFIX .. b64encode(HttpService:JSONEncode(config)) end

            -- text -> settings (nil and a reason when it is not a link)
            local function readLink(text)
                text = tostring(text or ""):match("^%s*(.-)%s*$")
                if text:sub(1, 4):lower() == "http" then   -- a web address: the text of that page is the link
                    local ok, page = pcall(function() return game:HttpGet(text) end)
                    if not ok then return nil, "the web address could not be downloaded" end
                    text = tostring(page):match("^%s*(.-)%s*$")
                end
                if text:sub(1, #PREFIX) == PREFIX then text = text:sub(#PREFIX + 1) end
                local okText, json = pcall(b64decode, text)
                if not okText or json == "" then return nil, "this is not a preset link" end
                local okJson, data = pcall(function() return HttpService:JSONDecode(json) end)
                if not okJson or type(data) ~= "table" or type(data.v) ~= "number" or data.v < 1 or data.v > 3 then return nil, "this is not a preset link" end
                return data
            end

            -- ---------- putting a setup on the menu ----------
            -- a color picker has no function to set it, so its own "#RRGGBB" box is typed into: the box gets the focus for
            -- two frames (it has to be shown for that), and the picker reads the text exactly as if you had typed it
            local function setPickerColor(name, hex)
                local row = rowByName(name)
                local box = row and hexBoxOf(row)
                if not box then return false end
                local revealed, o = {}, box
                while o and o ~= window do
                    if o:IsA("GuiObject") and not o.Visible then o.Visible = true; revealed[#revealed + 1] = o end
                    o = o.Parent
                end
                pcall(function() box:CaptureFocus() end)
                local focused = box:IsFocused()
                if focused then box.Text = hex end
                task.wait(); task.wait()
                pcall(function() box:ReleaseFocus() end)
                for _, g in ipairs(revealed) do g.Visible = false end
                if focused then return true end
                -- the box could not be focused: the two main colors have a function of their own
                local r, g, b = tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
                if name == "Accent Color (Buttons, etc.)" then Dyser:SetAccent(Color3.fromRGB(r, g, b)); return true end
                if name == "Window Background" then Dyser:SetWindowBG(Color3.fromRGB(r, g, b)); return true end
                return false
            end

            -- the key of a "key + switch" row: the library takes a new key from the next key press after a click on the key
            -- button, so the click and the key press are both sent to its own handlers (this needs firesignal)
            local function setKeybindKey(name, keyName)
                local row = rowByName(name)
                if not row or typeof(firesignal) ~= "function" then return false end
                local keyButton
                for _, b in ipairs(buttonsOf(row)) do
                    if b.Text ~= "x" and b.Text ~= "✓" then keyButton = b end
                end
                if not keyButton then return false end
                if keyButton.Text == keyName then return true end
                local okKey, keyCode = pcall(function() return Enum.KeyCode[keyName] end)
                if not okKey or not keyCode then return false end
                local fake = { KeyCode = keyCode, UserInputType = Enum.UserInputType.Keyboard, UserInputState = Enum.UserInputState.Begin }
                pcall(firesignal, keyButton.MouseButton1Click)
                task.wait()
                pcall(firesignal, UserInputService.InputBegan, fake, false)
                task.wait()
                return keyButton.Text == keyName
            end

            local function placeFrame(frame, values)   -- puts a window at a saved place, but keeps it on the screen
                if not frame or type(values) ~= "table" or #values < 4 then return end
                local screen = Second.UI.screenGui.AbsoluteSize
                local x = math.clamp((values[1] or 0) * screen.X + (values[2] or 0), 0, screen.X)
                local y = math.clamp((values[3] or 0) * screen.Y + (values[4] or 0), 0, screen.Y)
                frame.Position = UDim2.fromOffset(x, y)
            end

            local function showDropdownChoice(row, options, index)   -- the row shows the new choice (the library cannot be told)
                local buttons = buttonsOf(row)
                local shown = buttons[1] and buttons[1]:FindFirstChildWhichIsA("TextLabel")
                if shown then shown.Text = options[index] end
                for k = 2, #buttons do
                    local n = k - 1
                    if options[n] then
                        buttons[k].Text = (n == index and "✓ " or "   ") .. options[n]
                        buttons[k].BackgroundColor3 = n == index and Color3.fromRGB(28, 28, 34) or Color3.fromRGB(12, 12, 14)
                        buttons[k].Font = n == index and FONT_BOLD or Enum.Font.Code
                    end
                end
            end

            local function applyLayout(data)   -- where the functions are, and in which order the things on a page and the tabs are
                local pages, functions = {}, {}
                for _, p in ipairs(menuPages()) do
                    pages[p.key] = p.page
                    for _, row in ipairs(p.page:GetChildren()) do
                        if row:IsA("Frame") and row.Active then
                            local name = rowName(row)
                            if name then functions[name] = functions[name] == nil and row or false end   -- a name used twice is left alone
                        end
                    end
                end
                local moved = 0
                for key, names in pairs(type(data.p) == "table" and data.p or {}) do   -- 1. the functions go to their pages
                    local page = pages[key]
                    if page and type(names) == "table" then
                        for _, name in ipairs(names) do
                            local row = functions[name]
                            if row and row.Parent ~= page then
                                row.Parent = page; moved = moved + 1
                                if Nav.setRowPage then Nav.setRowPage(row, page) end
                            end
                        end
                    end
                end
                for key, names in pairs(type(data.p) == "table" and data.p or {}) do   -- 2. every page gets the recorded order
                    local page = pages[key]
                    if page and type(names) == "table" then
                        local taken, order = {}, 0
                        for _, name in ipairs(names) do
                            for _, item in ipairs(page:GetChildren()) do
                                if item:IsA("GuiObject") and not taken[item] and rowName(item) == name then
                                    taken[item] = true; order = order + 1; item.LayoutOrder = order
                                    break
                                end
                            end
                        end
                        for _, item in ipairs(page:GetChildren()) do   -- what the link does not know goes to the end
                            if item:IsA("GuiObject") and not taken[item] then order = order + 1; item.LayoutOrder = order end
                        end
                    end
                end
                local function reorderTabs(buttons, names)   -- buttons: { name, button }
                    local order, taken = 0, {}
                    for _, name in ipairs(names) do
                        for _, e in ipairs(buttons) do
                            if e.name == name and not taken[e] then taken[e] = true; order = order + 1; e.button.LayoutOrder = order; break end
                        end
                    end
                    for _, e in ipairs(buttons) do if not taken[e] then order = order + 1; e.button.LayoutOrder = order end end
                end
                for key, names in pairs(type(data.o) == "table" and data.o or {}) do   -- 3. the tabs
                    if type(names) == "table" then
                        if key == "T" then
                            reorderTabs(Nav.topTabBtns, names)
                        elseif key:sub(1, 2) == "S|" then
                            local panel = window:FindFirstChild(key:sub(3) .. "_SidePanel", true)
                            local buttons = {}
                            for _, b in ipairs(panel and panel:GetChildren() or {}) do
                                local label = b:IsA("TextButton") and b:FindFirstChildWhichIsA("TextLabel")
                                if label then buttons[#buttons + 1] = { name = Nav.textOf(label), button = b } end
                            end
                            reorderTabs(buttons, names)
                        end
                    end
                end
                return moved
            end

            local function applyConfig(data)
                task.spawn(function()
                    local known = {}
                    for _, e in ipairs(menuRows()) do known[e.name] = true end
                    local n = { t = 0, s = 0, c = 0, d = 0, i = 0, k = 0, b = 0, bFailed = 0 }
                    -- first the places: everything after it finds its row where it belongs. Tabs that are in the Trash come
                    -- back, every function goes to its page, then the tabs of the link that were in the Trash go there again
                    if Nav.restoreAllTrash then pcall(Nav.restoreAllTrash) end
                    local moved = applyLayout(data)
                    for _, entry in ipairs(type(data.x) == "table" and data.x or {}) do
                        local kind, tabName, topName = entry[1], entry[2], entry[3]
                        local button
                        if kind == "top" then
                            for _, e in ipairs(Nav.topTabBtns) do if e.name == tabName then button = e.button end end
                        elseif kind == "side" then
                            local panel = window:FindFirstChild(tostring(topName) .. "_SidePanel", true)
                            for _, b in ipairs(panel and panel:GetChildren() or {}) do
                                local l = b:IsA("TextButton") and b:FindFirstChildWhichIsA("TextLabel")
                                if l and Nav.textOf(l) == tabName then button = b end
                            end
                        end
                        if button and Nav.putTabInTrash then pcall(Nav.putTabInTrash, button, kind) end
                    end
                    if type(data.f) == "table" and Nav.collapseSection and Nav.expandSection then   -- folded sections
                        for _, p in ipairs(menuPages()) do
                            for _, item in ipairs(p.page:GetChildren()) do
                                if item:IsA("Frame") and item:GetAttribute("DyserSection") then
                                    local name = rowName(item)
                                    if name and data.f[p.key .. "|" .. name] == 1 then Nav.collapseSection(item, true)
                                    else Nav.expandSection(item, true) end
                                end
                            end
                        end
                    end

                    local byName = {}   -- the registry of dropdowns, text boxes and key rebinds, by kind and name
                    for _, control in ipairs(Nav.controls or {}) do
                        if control.name then byName[control.kind .. "|" .. control.name] = control end
                    end
                    for name, index in pairs(type(data.d) == "table" and data.d or {}) do   -- dropdown choices
                        local control, row = byName["AddDropdown|" .. tostring(name)], rowByName(tostring(name))
                        if control and row and control.options and control.options[index] and not SKIP[name] then
                            pcall(control.apply, index, control.options[index])
                            showDropdownChoice(row, control.options, index); n.d = n.d + 1
                        end
                    end
                    for name, text in pairs(type(data.i) == "table" and data.i or {}) do   -- text boxes
                        local control, row = byName["AddInput|" .. tostring(name)], rowByName(tostring(name))
                        if control and row and type(text) == "string" and not SKIP[name] then
                            for _, d in ipairs(row:GetDescendants()) do
                                if d:IsA("TextBox") then d.Text = text; break end
                            end
                            pcall(control.apply, text); n.i = n.i + 1
                        end
                    end
                    for name, keyName in pairs(type(data.k) == "table" and data.k or {}) do   -- keys of the key rebinds
                        local control, row = byName["AddRebind|" .. tostring(name)], rowByName(tostring(name))
                        local okKey, keyCode = pcall(function() return Enum.KeyCode[tostring(keyName)] end)
                        if control and row and okKey and keyCode and not SKIP[name] then
                            local keyButton = buttonsOf(row)[1]
                            if keyButton then keyButton.Text = keyName end
                            pcall(control.apply, keyCode); n.k = n.k + 1
                        end
                    end
                    -- colors, then sliders, then the switches (a switch like Rainbow may override a color)
                    for name, hex in pairs(type(data.c) == "table" and data.c or {}) do
                        if known[name] and not SKIP[name] and type(hex) == "string" and hex:match("^#%x%x%x%x%x%x$") then
                            if setPickerColor(name, hex) then n.c = n.c + 1 end
                        end
                    end
                    for name, a in pairs(type(data.s) == "table" and data.s or {}) do
                        if known[name] and not SKIP[name] and type(a) == "number" then
                            Dyser:SetSlider(name, math.clamp(a, 0, 1)); n.s = n.s + 1
                        end
                    end
                    for name, v in pairs(type(data.t) == "table" and data.t or {}) do
                        if known[name] and not SKIP[name] then
                            Dyser:SetToggle(name, v == 1 or v == true); n.t = n.t + 1
                        end
                    end
                    for name, keyName in pairs(type(data.b) == "table" and data.b or {}) do   -- keys of "key + switch" rows
                        if known[name] and not SKIP[name] and type(keyName) == "string" then
                            if setKeybindKey(name, keyName) then n.b = n.b + 1 else n.bFailed = n.bFailed + 1 end
                        end
                    end
                    if type(data.u) == "table" and Nav.foldPanel then   -- the two big panels
                        pcall(Nav.foldPanel, "left", data.u[1] == 1)
                        pcall(Nav.foldPanel, "right", data.u[2] == 1)
                    end
                    local sel = type(data.sel) == "table" and data.sel   -- which tabs are open
                    if sel then
                        if sel.top and Nav.selectTopTab then pcall(Nav.selectTopTab, sel.top) end
                        if sel.top and sel.side and Nav.selectSideTab then pcall(Nav.selectSideTab, sel.top, sel.side) end
                        if sel.right and Nav.selectRightTab then pcall(Nav.selectRightTab, sel.right) end
                    end
                    placeFrame(window, data.w)   -- where the windows stand
                    placeFrame(Second.UI.screenGui:FindFirstChild("DyserPlayerInfo"), data.pw)
                    local keysText = tostring(n.k + n.b) .. " keys"
                    if n.bFailed > 0 then keysText = keysText .. " (" .. n.bFailed .. " could not be set)" end
                    Dyser:AddLog(string.format("Preset applied: %d switches, %d sliders, %d colors, %d choices, %d texts, %s, %d functions moved.",
                        n.t, n.s, n.c, n.d, n.i, keysText, moved), ACCENT)
                end)
            end

            local function pasteBox()   -- the text box of the "Paste Link" row
                local row = rowByName("Paste Link")
                for _, d in ipairs(row and row:GetDescendants() or {}) do if d:IsA("TextBox") then return d end end
            end

            Settings:AddSection("Config Link")
            local pasted = ""
            Settings:AddInput({ Text = "Paste Link", Default = "", Callback = function(text) pasted = text or "" end })
            Settings:AddButton({ Text = "Copy Preset Link", Callback = function()
                local link = makeLink(collect())
                local copy = (typeof(setclipboard) == "function" and setclipboard) or (typeof(toclipboard) == "function" and toclipboard)
                if copy and pcall(copy, link) then
                    Dyser:AddLog("Preset link copied (" .. #link .. " characters). Send it to a friend.", ACCENT)
                else
                    local box = pasteBox()
                    if box then box.Text = link end
                    Dyser:AddLog("No clipboard here: the link is in the Paste Link box, copy it from there.", ACCENT)
                end
            end })
            Settings:AddButton({ Text = "Load From Link", Callback = function()
                local box = pasteBox()
                local text = (box and box.Text ~= "") and box.Text or pasted
                if text == "" and typeof(getclipboard) == "function" then
                    local ok, clip = pcall(getclipboard)
                    if ok then text = clip end
                end
                local data, reason = readLink(text)
                if not data then
                    Dyser:AddLog("Load failed: " .. tostring(reason) .. ".", PINK)
                    return
                end
                applyConfig(data)
            end })
        end
    end

    -- ── Factory reset (Settings > Factory Reset) ───────────────────────────
    -- The button starts the whole menu again from nothing: the menu and all its windows are removed, everything that was changed
    -- in the game (colors, light, FPS booster, radar) is undone, then the library, the second module, this one and the fourth
    -- module (tabs, radar) are built
    -- again. So every setting, the size and place of the window, the hotkeys, the moved functions and tabs (also those in the
    -- Trash), the language and the console switch are back as they were at the very first start. Press it twice (within 5
    -- seconds) to confirm.
    do
        local Settings = Nav and Nav.settingsTab
        if Settings then
            Settings:AddSection("Factory Reset")
            local armedAt = 0
            Settings:AddButton({ Text = "Reset to Factory Settings", Callback = function()
                if os.clock() - armedAt < 5 then
                    armedAt = 0
                    factoryReset()
                else
                    armedAt = os.clock()
                    Dyser:AddLog("Press Reset to Factory Settings once more within 5 seconds to confirm.", Second.UI.COLORS.accent)
                end
            end })
        end
    end

    -- ── 3. Finish ──────────────────────────────────────────────────────────
    -- What the modules on top of this one need. The fourth module builds the left / top tabs and the radar with it: it gives its
    -- build function to Third.start (see the end of this file), and after a factory reset that function runs again.
    local context = {
        Second = Second, Dyser = Dyser, Window = Window, Nav = Nav, UI = Second.UI,
        gconnect = gconnect,                  -- listener on a game service that stops by itself after a restart of the menu
        addActionKey = addActionKey,          -- a row with a key for a function (see "Keys for functions")
        UserInputService = UserInputService,
        addCleanup = function(undo) table.insert(cleanups, undo) end,   -- something the factory reset has to undo
        refresh = Second.refresh,             -- call it after creating tabs: they become draggable / movable and get hints
    }
    currentContext = context
    for _, builder in ipairs(builders) do   -- after a factory reset the modules on top build themselves again
        local ok, err = pcall(builder, context)
        if not ok then warn("[Dyser] A module on top of this one failed: " .. tostring(err)) end
    end
    -- the tabs created after the second module had started are made draggable / movable and get hints
    if Second.refresh then Second.refresh() end
end

local firstSecond = startSecond()
if not firstSecond then return end
currentSecond = firstSecond
build(firstSecond)

-- What the fourth module uses: Third.start(function(context) ... end) runs the function now (with the library, the window and
-- the helpers in "context") and again after every factory reset.
local Third = {}
function Third.start(builder)
    builders[#builders + 1] = builder
    if currentContext then
        local ok, err = pcall(builder, currentContext)
        if not ok then warn("[Dyser] The fourth module failed: " .. tostring(err)) end
        if currentContext.refresh then currentContext.refresh() end
    else
        warn("[Dyser] The menu is not built: the fourth module cannot start.")
    end
end
return Third
