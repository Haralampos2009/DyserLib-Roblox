                -- ── colors of the menu ──
                -- Every part of the chat takes the menu's colors, including new message rows; rainbow mode too.
                local function hex(c) return c:ToHex() end
                local function paint()
                    local accent, text, muted = COLORS.accent, COLORS.text, COLORS.muted
                    panel.BackgroundColor3 = COLORS.windowBg
                    panelStroke.Color, panelGlow.Color, composeStroke.Color, emojiPickerStroke.Color = accent, accent, accent, accent
                    header.BackgroundColor3, header.TextColor3, headerLine.BackgroundColor3 = COLORS.panel2, accent, accent
                    compose.BackgroundColor3, emojiPicker.BackgroundColor3 = COLORS.panel, COLORS.panel
                    list.ScrollBarImageColor3 = accent
                    input.TextColor3, targetInput.TextColor3 = text, text
                    targetInput.BackgroundColor3 = COLORS.panel2
                    send.BackgroundColor3 = accent
                    emojiButton.BackgroundColor3, emojiButton.TextColor3 = COLORS.panel2, accent
                    minimizeButton.BackgroundColor3, minimizeButton.TextColor3 = COLORS.panel, text
                    topMark.BackgroundColor3, bottomMark.BackgroundColor3 = accent, accent
                    for name, button in pairs(tabButtons) do
                        local active = name == selectedMode
                        button.BackgroundColor3 = active and accent or COLORS.panel2
                        button.TextColor3 = active and Color3.fromRGB(8, 13, 10) or muted
                    end
                    for _, choice in ipairs(emojiPicker:GetChildren()) do
                        if choice:IsA("TextButton") then choice.BackgroundColor3 = COLORS.panel2 end
                    end
                    for _, row in ipairs(list:GetChildren()) do
                        if row:IsA("Frame") then
                            row.BackgroundColor3 = COLORS.panel2
                            for _, part in ipairs(row:GetChildren()) do
                                if part:IsA("UIStroke") then part.Color = accent
                                elseif part.Name == "CopyMessage" then part.BackgroundColor3, part.TextColor3 = COLORS.panel, accent
                                elseif part.Name == "MessageOptions" then part.BackgroundColor3, part.TextColor3 = COLORS.panel, text
                                end
                            end
                        end
                    end
                end

                -- the chat stays on the screen when the menu is closed or minimized
                syncVisible = function()
                    panel.Visible = enabled and not panel:GetAttribute("Minimized")
                    if not panel.Visible then stopResize() end
                end
                connect(chatGui:GetPropertyChangedSignal("AbsoluteSize"), function() positionPanel() end)
                connect(list.ChildAdded, function() lastLook = nil end)   -- paint new rows

                connect(RunService.RenderStepped, function()
                    if not panel.Visible then return end
                    topGrip.Visible, bottomGrip.Visible = not minimized, not minimized
                    local look = hex(COLORS.accent) .. hex(COLORS.windowBg) .. hex(COLORS.panel) .. hex(COLORS.panel2)
                        .. hex(COLORS.text) .. selectedMode
                    if look ~= lastLook then lastLook = look; paint() end
                end)

                stopWindow = function()
                    for _, c in ipairs(connections) do c:Disconnect() end
                    table.clear(connections)
                end

                ChatWindow.frame, ChatWindow.gui = panel, chatGui
                ChatWindow.dragHandle, ChatWindow.button = header, minimizeButton
                ChatWindow.count = function() return #history end
                ChatWindow.setVisible = function(on)
                    enabled = on == true
                    panel:SetAttribute("Minimized", nil)
                    local wasVisible = panel.Visible
                    syncVisible()
                    if enabled then
                        if not wasVisible then placeInCorner() end
                        redraw()
                    end
                end
            end)()

            minimizeButton.MouseButton1Click:Connect(function()
                minimized = not minimized
                list.Visible = not minimized
                tabHolder.Visible = not minimized
                compose.Visible = not minimized
                targetInput.Visible = not minimized and selectedMode == "Whisper"
                if minimized then emojiPicker.Visible = false end
                minimizeButton.Text = minimized and "+" or "—"
                positionPanel()
            end)

            Settings:AddSection("Server Chat")
            Settings:AddToggle({ Text = "Show Server Chat Panel", Default = false, Callback = function(on)
                ChatWindow.setVisible(on)   -- looked up on every click: the docking system wraps it
                if enabled then
                    if #history == 0 then addMessage("DYSERREALM", "Use HERE for this server, or GLOBAL to open Roblox’s official cross-server chat (when available).", true, "INFO") end
                end
            end })
            Settings:AddDropdown({ Text = "Chat Panel Position", Default = 4,
                Options = { "Top Left", "Top Right", "Bottom Left", "Bottom Right" },
                Callback = function(i) ChatWindow.cornerIndex = math.clamp(tonumber(i) or 4, 1, 4); placeInCorner() end })

            local function cleanupChat()
                if messageConnection then messageConnection:Disconnect(); messageConnection = nil end
                stopWindow()
                if chatGui then chatGui:Destroy(); chatGui = nil end
            end
            screen.Destroying:Connect(cleanupChat)
            ctx.addCleanup(cleanupChat)
        end
    end

    -- ── Player window (bottom-left corner of the screen) ───────────────────
    -- A small window where you type a nickname and see information about that player. It is part of the menu: it is OFF until
    -- you switch it on in Settings > Player Window, and it closes together with the menu (and comes back when the menu opens
    -- again, if it is switched on).
    --   * type a name (or a part of it, a display name or a user ID): a player of this server is shown at once, with live
    --     health, speed, state, tools, distance, position and the values of the game's leaderboard (leaderstats)
    --   * press Enter to look up a player who is NOT in this server (names, ID and the Roblox profile)
    --   * the Roblox profile (created date, friends, followers, groups, past names, avatar, about text, banned, verified) is
    --     loaded in the background for everybody; it needs game:HttpGet from your executor
    --   * the list scrolls when it is long; drag the window by its title; click a value to copy it
    local PlayerWindow = {}
    local okPlayerWindow, errPlayerWindow = pcall(function()
        local UI = Second.UI
        local COLORS, FONTS, Track = UI.COLORS, UI.FONTS, UI.Track
        local corner, stroke, label = UI.corner, UI.stroke, UI.label
        local bindCursorHover, playsfx = UI.bindCursorHover, UI.playsfx
        local Players = game:GetService("Players")
        local HttpService = game:GetService("HttpService")
        local lp = Players.LocalPlayer
        local MAX_HEIGHT = 340   -- the information list never gets taller than this (it scrolls)

        -- the window lives in the menu's own screen gui: it disappears when the menu is closed
        local old = UI.screenGui:FindFirstChild("DyserPlayerInfo")
        if old then old:Destroy() end
        local frame = Instance.new("Frame")
        frame.Name = "DyserPlayerInfo"; frame.AnchorPoint = Vector2.new(0, 1); frame.Position = UDim2.new(0, 12, 1, -12)
        frame.Size = UDim2.fromOffset(270, 0); frame.AutomaticSize = Enum.AutomaticSize.Y
        frame.BorderSizePixel = 0; frame.BackgroundColor3 = Color3.fromRGB(13, 16, 22); frame.BackgroundTransparency = 0.04
        frame.ZIndex = 200; frame.Visible = false   -- off until it is switched on in Settings
        corner(frame, 8); Track.Stroke(stroke(frame, COLORS.accent, 1.5, 0.25))
        local layout = Instance.new("UIListLayout", frame); layout.SortOrder = Enum.SortOrder.LayoutOrder; layout.Padding = UDim.new(0, 4)
        local pad = Instance.new("UIPadding", frame)
        pad.PaddingLeft = UDim.new(0, 8); pad.PaddingRight = UDim.new(0, 8); pad.PaddingTop = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 8)
        local playerGui = Instance.new("ScreenGui")
        playerGui.Name = "DyserPlayer"; playerGui.ResetOnSpawn = false; playerGui.IgnoreGuiInset = true
        playerGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; playerGui.DisplayOrder = 2147483001
        pcall(function() playerGui.OnTopOfCoreBlur = true end)
        playerGui.Parent = OVERLAY
        frame.Parent = playerGui
        UI.screenGui.Destroying:Connect(function() playerGui:Destroy() end)
        PlayerWindow.gui = playerGui

        -- title (drag the window by it)
        local title = Instance.new("Frame", frame)
        title.LayoutOrder = 1; title.Size = UDim2.new(1, 0, 0, 22); title.BackgroundTransparency = 1; title.Active = true; title.Selectable = true; title.ZIndex = 50
        PlayerWindow.dragHandle = title
        Track.TextElement(label(title, "TextLabel", { Size = UDim2.new(1, 0, 1, 0), Text = "Player Lookup", TextSize = 12,
            Font = FONTS.bold, TextColor3 = COLORS.accent, TextXAlignment = Enum.TextXAlignment.Left, Category = "Labels" }))
        -- Position is managed together with Radar and Stats so overlay windows never overlap.

        -- the box for the nickname
        local inputRow = Instance.new("Frame", frame)
        inputRow.LayoutOrder = 2; inputRow.Size = UDim2.new(1, 0, 0, 24); inputRow.BorderSizePixel = 0
        inputRow.BackgroundColor3 = Color3.fromRGB(8, 8, 10); inputRow.BackgroundTransparency = 0.1
        corner(inputRow, 4); stroke(inputRow, COLORS.lineLight, 1, 0.15)
        local box = label(inputRow, "TextBox", { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), Text = "",
            TextSize = 12, Font = Enum.Font.Code, TextColor3 = COLORS.text, TextXAlignment = Enum.TextXAlignment.Left,
            ClearTextOnFocus = false, Category = "Inputs" })
        box.PlaceholderText = "Enter a nickname..."; box.PlaceholderColor3 = COLORS.muted
        bindCursorHover(box)

        -- what is shown: a message, or the information
        local message = Instance.new("TextLabel", frame)
        message.LayoutOrder = 3; message.Size = UDim2.new(1, 0, 0, 30); message.BackgroundTransparency = 1
        message.Font = Enum.Font.Code; message.TextSize = 11; message.TextColor3 = COLORS.muted; message.TextWrapped = true
        message.Text = "Type a nickname to see information about the player."

        local content = Instance.new("ScrollingFrame", frame)
        content.LayoutOrder = 4; content.Size = UDim2.new(1, 0, 0, 0); content.BackgroundTransparency = 1; content.BorderSizePixel = 0
        content.ScrollBarThickness = 3; content.ScrollBarImageColor3 = COLORS.accent; content.ScrollingDirection = Enum.ScrollingDirection.Y
        content.CanvasSize = UDim2.new(); content.Visible = false
        local contentLayout = Instance.new("UIListLayout", content)
        contentLayout.SortOrder = Enum.SortOrder.LayoutOrder; contentLayout.Padding = UDim.new(0, 2)
        contentLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()   -- as tall as the list, up to the maximum
            local h = contentLayout.AbsoluteContentSize.Y
            content.CanvasSize = UDim2.fromOffset(0, h)
            content.Size = UDim2.new(1, 0, 0, math.min(h, MAX_HEIGHT, math.max(120, UI.screenGui.AbsoluteSize.Y - 170)))
        end)

        -- the card: avatar, display name, username
        local card = Instance.new("Frame", content)
        card.LayoutOrder = 1; card.Size = UDim2.new(1, 0, 0, 52); card.BorderSizePixel = 0
        card.BackgroundColor3 = Color3.fromRGB(8, 8, 10); card.BackgroundTransparency = 0.1; corner(card, 4)
        local avatar = Instance.new("ImageLabel", card)
        avatar.AnchorPoint = Vector2.new(0, 0.5); avatar.Position = UDim2.new(0, 6, 0.5, 0); avatar.Size = UDim2.fromOffset(40, 40)
        avatar.BackgroundColor3 = Color3.fromRGB(16, 16, 18); avatar.BorderSizePixel = 0; avatar.ScaleType = Enum.ScaleType.Crop
        corner(avatar, 6); stroke(avatar, COLORS.lineLight, 1, 0.2)
        local displayName = label(card, "TextLabel", { Position = UDim2.fromOffset(54, 8), Size = UDim2.new(1, -60, 0, 18), Text = "",
            TextSize = 13, Font = FONTS.bold, TextColor3 = COLORS.text, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, Category = "Labels" })
        local userName = label(card, "TextLabel", { Position = UDim2.fromOffset(54, 27), Size = UDim2.new(1, -60, 0, 16), Text = "",
            TextSize = 11, Font = Enum.Font.Code, TextColor3 = COLORS.muted, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, Category = "Labels" })

        -- "key value" rows (a click on a value copies it) and small headers
        local function makeRow(key, order)
            local f = Instance.new("Frame", content)
            f.LayoutOrder = order; f.Size = UDim2.new(1, 0, 0, 22); f.BorderSizePixel = 0
            f.BackgroundColor3 = Color3.fromRGB(8, 8, 10); f.BackgroundTransparency = 0.1; corner(f, 3)
            label(f, "TextLabel", { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0.34, 0, 1, 0), Text = key, TextSize = 11,
                Font = FONTS.default, TextColor3 = COLORS.text, TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd, Category = "Labels" })
            local v = label(f, "TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0.64, -8, 1, 0),
                Text = "-", TextSize = 11, Font = Enum.Font.Code, TextColor3 = COLORS.accent, TextXAlignment = Enum.TextXAlignment.Right,
                TextTruncate = Enum.TextTruncate.AtEnd, AutoButtonColor = false, Category = "Labels" })
            Track.TextElement(v)
            bindCursorHover(v)
            v.MouseButton1Click:Connect(function()
                local copy = (typeof(setclipboard) == "function" and setclipboard) or (typeof(toclipboard) == "function" and toclipboard)
                local text = v:GetAttribute("Copy") or v.Text   -- long values keep their full text in the "Copy" attribute
                if copy and text ~= "-" and text ~= "..." then pcall(copy, text); playsfx("click") end
            end)
            return f, v
        end
        local function makeHeader(text, order)
            local f = Instance.new("Frame", content)
            f.LayoutOrder = order; f.Size = UDim2.new(1, 0, 0, 18); f.BackgroundTransparency = 1
            Track.TextElement(label(f, "TextLabel", { Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -8, 1, 0), Text = text,
                TextSize = 11, Font = FONTS.bold, TextColor3 = COLORS.accent, TextXAlignment = Enum.TextXAlignment.Left, Category = "Labels" }))
            return f
        end

        -- the list: headers start with "#"; server = only for a player who is in this server
        local SPEC = {
            { "#Account" },
            { "Status" }, { "User ID" }, { "Created" }, { "Account Age" }, { "Friend" }, { "Friends" }, { "Followers" }, { "Following" },
            { "Banned" }, { "Verified" }, { "Past Names" }, { "Groups" }, { "Avatar" }, { "About" },
            { "#In this server", server = true },
            { "Membership", server = true }, { "Language", server = true }, { "Team", server = true }, { "Equipped", server = true },
            { "Backpack", server = true }, { "Accessories", server = true },
            { "#Character (live)", server = true },
            { "Health", server = true }, { "Walk Speed", server = true }, { "Jump", server = true }, { "Rig Type", server = true },
            { "State", server = true }, { "Speed", server = true }, { "Floor", server = true }, { "Sitting", server = true },
            { "Distance", server = true }, { "Position", server = true },
        }
        local values, rowFrames, serverKeys = {}, {}, {}
        for i, entry in ipairs(SPEC) do
            local key = entry[1]
            if key:sub(1, 1) == "#" then rowFrames[key] = makeHeader(key:sub(2), i + 1)
            else rowFrames[key], values[key] = makeRow(key, i + 1) end
            if entry.server then serverKeys[#serverKeys + 1] = key end
        end
        local statsHeader = makeHeader("Game stats (leaderboard)", 500)
        local statRows = {}   -- the values of the player's leaderstats, one row per stat

        -- ---------- asking Roblox ----------
        local function getJson(url)
            local ok, body = pcall(function() return game:HttpGet(url) end)
            if not ok then return nil end
            local okJson, data = pcall(function() return HttpService:JSONDecode(body) end)
            return okJson and data or nil
        end

        -- user id from a username: Roblox's own function first, then the web API (needs request / http_request)
        local function userIdFromName(name)
            local ok, id = pcall(function() return Players:GetUserIdFromNameAsync(name) end)
            if ok and id then return id end
            local reason = tostring(id)
            local req = (typeof(request) == "function" and request) or (typeof(http_request) == "function" and http_request)
                or (typeof(syn) == "table" and syn.request) or nil
            if req then
                local ok2, res = pcall(req, { Url = "https://users.roblox.com/v1/usernames/users", Method = "POST",
                    Headers = { ["Content-Type"] = "application/json" },
                    Body = HttpService:JSONEncode({ usernames = { name }, excludeBannedUsers = false }) })
                if ok2 and type(res) == "table" and res.Body then
                    local okJson, data = pcall(function() return HttpService:JSONDecode(res.Body) end)
                    local u = okJson and data and data.data and data.data[1]
                    if u and u.id then return u.id, nil, u.name, u.displayName end
                    reason = "no such user"
                end
            end
            return nil, reason
        end

        -- ---------- the shown player ----------
        local target   -- { player = Player } for someone in this server, or { userId, name, display } for someone who is not
        local refresh

        local function showMessage(text)
            target = nil
            content.Visible = false
            message.Text = text; message.Visible = true
        end

        -- the Roblox profile of a player, loaded step by step in the background; every step updates the window
        local function loadProfile(t, id)
            local prof = { loaded = {} }
            t.profile = prof
            task.spawn(function()
                local function step(key, url, handler)
                    if target ~= t then return false end   -- another player was chosen: stop asking
                    local data = getJson(url)
                    pcall(handler, data)
                    prof.loaded[key] = true
                    if target == t then refresh() end
                    return true
                end
                local base = "https://users.roblox.com/v1/users/" .. id
                step("user", base, function(d)
                    if not d then return end
                    prof.created, prof.banned, prof.verified, prof.about = d.created, d.isBanned, d.hasVerifiedBadge, d.description
                    if not t.player then   -- the names of a player who is not in the server
                        t.name, t.display = d.name or t.name, d.displayName or t.display
                        if target == t then displayName.Text = t.display; userName.Text = "@" .. t.name end
                    end
                end)
                step("friends", "https://friends.roblox.com/v1/users/" .. id .. "/friends/count", function(d) prof.friends = d and d.count end)
                step("followers", "https://friends.roblox.com/v1/users/" .. id .. "/followers/count", function(d) prof.followers = d and d.count end)
                step("following", "https://friends.roblox.com/v1/users/" .. id .. "/followings/count", function(d) prof.following = d and d.count end)
                step("names", base .. "/username-history?limit=10&sortOrder=Desc", function(d)
                    if not (d and d.data) then return end
                    local names = {}
                    for _, n in ipairs(d.data) do names[#names + 1] = n.name end
                    prof.pastNames = #names > 0 and table.concat(names, ", ") or "none"
                end)
                step("groups", "https://groups.roblox.com/v2/users/" .. id .. "/groups/roles", function(d)
                    if not (d and d.data) then return end
                    local names = {}
                    for _, g in ipairs(d.data) do names[#names + 1] = g.group and g.group.name or "?" end
                    prof.groupCount = #d.data
                    prof.groupNames = table.concat(names, ", ")
                    prof.firstGroup = names[1]
                end)
                step("avatar", "https://avatar.roblox.com/v1/users/" .. id .. "/avatar", function(d)
                    if not d then return end
                    prof.avatar = (d.playerAvatarType or "?") .. " · " .. tostring(d.assets and #d.assets or 0) .. " items"
                end)
            end)
        end

        local function fill(t)
            target = t
            message.Visible = false; content.Visible = true
            local id = t.player and t.player.UserId or t.userId
            avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(id) .. "&w=150&h=150"
            displayName.Text = t.player and t.player.DisplayName or t.display
            userName.Text = "@" .. (t.player and t.player.Name or t.name)
            values["User ID"].Text = tostring(id)
            values["Friend"].Text = "..."
            task.spawn(function()
                if id == lp.UserId then values["Friend"].Text = "that is you"; return end
                local ok, isFriend = pcall(function() return lp:IsFriendsWith(id) end)
                if target == t then values["Friend"].Text = ok and (isFriend and "Yes" or "No") or "-" end
            end)
            loadProfile(t, id)
        end

        -- the date "2015-03-04T12:34:56Z" as a number of days ago
        local function daysSince(iso)
            local y, m, d = tostring(iso):match("(%d+)-(%d+)-(%d+)")
            if not y then return nil end
            local ok, stamp = pcall(os.time, { year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 })
            return ok and stamp and math.max(0, math.floor((os.time() - stamp) / 86400)) or nil
        end

        local function setLong(valueLabel, full, maxLen)   -- a long text is cut for the window; a click copies all of it
            full = tostring(full):gsub("%s+", " ")
            valueLabel.Text = #full > maxLen and (full:sub(1, maxLen - 3) .. "...") or full
            valueLabel:SetAttribute("Copy", full)
        end

        local function updateStats(p)   -- one row for every value in the player's "leaderstats" folder
            local seen, count = {}, 0
            local folder = p and p:FindFirstChild("leaderstats")
            for _, v in ipairs(folder and folder:GetChildren() or {}) do
                if v:IsA("ValueBase") then
                    seen[v.Name] = true; count = count + 1
                    local row = statRows[v.Name]
                    if not row then
                        local f, val = makeRow(v.Name, 500 + count)
                        row = { frame = f, value = val }; statRows[v.Name] = row
                    end
                    row.frame.Visible = true
                    row.value.Text = tostring(v.Value)
                end
            end
            for name, row in pairs(statRows) do if not seen[name] then row.frame.Visible = false end end
            statsHeader.Visible = count > 0
        end

        refresh = function()
            local t = target
            if not t then return end
            local p = t.player
            if p and not p.Parent then   -- the player left: keep what is known about them
                t.userId, t.name, t.display, t.player = p.UserId, p.Name, p.DisplayName, nil
                p = nil
            end
            values["Status"].Text = p and "in this server" or "not in this server"
            for _, key in ipairs(serverKeys) do rowFrames[key].Visible = p ~= nil end
            if not p then statsHeader.Visible = false; for _, row in pairs(statRows) do row.frame.Visible = false end end

            -- from the Roblox profile (everybody): "..." while it loads, "-" when Roblox has nothing
            local prof = t.profile
            local function loaded(step) return prof and prof.loaded[step] end
            local function shown(step, value, format)
                if not loaded(step) then return "..." end
                if value == nil then return "-" end
                return format and format(value) or tostring(value)
            end
            local yesNo = function(v) return v and "Yes" or "No" end
            values["Created"].Text = shown("user", prof and prof.created, function(v) return tostring(v):sub(1, 10) end)
            local createdDays = prof and prof.created and daysSince(prof.created)
            if p then
                values["Account Age"].Text = string.format("%d days (%.1f years)", p.AccountAge, p.AccountAge / 365.25)
            elseif createdDays then
                values["Account Age"].Text = string.format("%d days (%.1f years)", createdDays, createdDays / 365.25)
            else
                values["Account Age"].Text = loaded("user") and "-" or "..."
            end
            values["Friends"].Text = shown("friends", prof and prof.friends)
            values["Followers"].Text = shown("followers", prof and prof.followers)
            values["Following"].Text = shown("following", prof and prof.following)
            values["Banned"].Text = shown("user", prof and prof.banned, yesNo)
            values["Verified"].Text = shown("user", prof and prof.verified, yesNo)
            values["Avatar"].Text = shown("avatar", prof and prof.avatar)
            if loaded("names") then setLong(values["Past Names"], prof.pastNames or "-", 34) else values["Past Names"].Text = "..." end
            if loaded("groups") then
                if prof.groupCount then
                    setLong(values["Groups"], prof.groupCount .. (prof.firstGroup and (" · " .. prof.firstGroup) or ""), 34)
                    values["Groups"]:SetAttribute("Copy", prof.groupNames ~= "" and prof.groupNames or "none")
                else values["Groups"].Text = "-" end
            else values["Groups"].Text = "..." end
            if loaded("user") then
                local about = prof.about
                if about and about:gsub("%s", "") ~= "" then setLong(values["About"], about, 34) else values["About"].Text = "empty" end
            else values["About"].Text = "..." end

            -- live values (only for a player in this server)
            if p then
                values["Membership"].Text = p.MembershipType == Enum.MembershipType.Premium and "Premium" or "None"
                local okLocale, locale = pcall(function() return p.LocaleId end)
                values["Language"].Text = okLocale and tostring(locale) or "-"
                values["Team"].Text = (p.Team and p.Team.Name) or "none"
                local backpack = p:FindFirstChildOfClass("Backpack")
                values["Backpack"].Text = backpack and (#backpack:GetChildren() .. " tools") or "-"
                local character = p.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                local root = character and character:FindFirstChild("HumanoidRootPart")
                local tool = character and character:FindFirstChildOfClass("Tool")
                values["Equipped"].Text = tool and tool.Name or "nothing"
                values["Accessories"].Text = humanoid and tostring(#humanoid:GetAccessories()) or "-"
                values["Health"].Text = humanoid and string.format("%d / %d", math.floor(humanoid.Health + 0.5), math.floor(humanoid.MaxHealth + 0.5)) or "-"
                values["Walk Speed"].Text = humanoid and string.format("%.1f", humanoid.WalkSpeed) or "-"
                values["Jump"].Text = humanoid and (humanoid.UseJumpPower and string.format("%.1f (power)", humanoid.JumpPower)
                    or string.format("%.1f (height)", humanoid.JumpHeight)) or "-"
                values["Rig Type"].Text = humanoid and humanoid.RigType.Name or "-"
                local okState, state = pcall(function() return humanoid:GetState().Name end)
                values["State"].Text = (humanoid and okState) and state or "-"
                values["Speed"].Text = root and string.format("%.1f studs/s", root.AssemblyLinearVelocity.Magnitude) or "-"
                values["Floor"].Text = humanoid and humanoid.FloorMaterial.Name or "-"
                values["Sitting"].Text = humanoid and (humanoid.Sit and ("Yes" .. (humanoid.SeatPart and (" (" .. humanoid.SeatPart.Name .. ")") or "")) or "No") or "-"
                values["Position"].Text = root and string.format("%.0f, %.0f, %.0f", root.Position.X, root.Position.Y, root.Position.Z) or "-"
                local mine = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
                values["Distance"].Text = (root and mine) and string.format("%.0f studs", (root.Position - mine.Position).Magnitude) or "-"
                updateStats(p)
            end
        end
        task.spawn(function()
            while frame.Parent do
                if frame.Visible and target then pcall(refresh) end   -- nothing is updated while the window is hidden
                task.wait(0.3)
            end
        end)

        -- ---------- finding the player ----------
        local function findInServer(query)
            local q = query:lower()
            local byId = tonumber(q) and Players:GetPlayerByUserId(tonumber(q))
            if byId then return byId end
            local prefix, part
            for _, p in ipairs(Players:GetPlayers()) do
                local n, d = p.Name:lower(), p.DisplayName:lower()
                if n == q or d == q then return p end
                if not prefix and (n:sub(1, #q) == q or d:sub(1, #q) == q) then prefix = p end
                if not part and (n:find(q, 1, true) or d:find(q, 1, true)) then part = p end
            end
            return prefix or part
        end

        local function lookupOffline(name)   -- a player who is not in this server (asks Roblox, so it takes a moment)
            showMessage('Searching for "' .. name .. '"...')
            task.spawn(function()
                local id, reason, foundName, foundDisplay
                if tonumber(name) then id = tonumber(name) else id, reason, foundName, foundDisplay = userIdFromName(name) end
                if box.Text:match("^%s*(.-)%s*$") ~= name then return end   -- the box was changed meanwhile
                if not id then
                    showMessage('"' .. name .. '" was not found on Roblox' .. (reason and (" (" .. tostring(reason) .. ")") or "") .. ". Type the exact username.")
                    return
                end
                local okInfo, infos = pcall(function() return game:GetService("UserService"):GetUserInfosByUserIdsAsync({ id }) end)
                local info = okInfo and infos and infos[1]
                fill({ userId = id, name = (info and info.Username) or foundName or name, display = (info and info.DisplayName) or foundDisplay or name })
                refresh()
            end)
        end

        box:GetPropertyChangedSignal("Text"):Connect(function()
            local q = box.Text:match("^%s*(.-)%s*$")
            if q == "" then showMessage("Type a nickname to see information about the player."); return end
            local p = findInServer(q)
            if p then
                if not (target and target.player == p) then fill({ player = p }) end
                refresh()
            else
                showMessage('Nobody in this server matches "' .. q .. '". Press Enter to look the name up on Roblox.')
            end
        end)
        box.FocusLost:Connect(function(enter)
            if not enter then return end
            local q = box.Text:match("^%s*(.-)%s*$")
            if q ~= "" and not findInServer(q) then lookupOffline(q) end
        end)

        PlayerWindow.cornerIndex = 3 -- bottom-left by default
        PlayerWindow.setVisible = function(on)
            PlayerWindow.wanted = on and true or false
            frame:SetAttribute("Minimized", nil)
            frame.Visible = PlayerWindow.wanted
        end
        -- only the switch and the minimized tile may hide this window: undo anything else (hiding the menu)
        gconnect(game:GetService("RunService").RenderStepped, function()
            if not PlayerWindow.wanted or frame:GetAttribute("Minimized") or not playerGui.Parent then return end
            if not playerGui.Enabled then playerGui.Enabled = true end
            if not frame.Visible then frame.Visible = true end
        end)
        PlayerWindow.frame = frame
    end)
    if not okPlayerWindow then warn("[Dyser] The player window could not be built: " .. tostring(errPlayerWindow)) end
    ctx.addCleanup(function() if PlayerWindow.gui then PlayerWindow.gui:Destroy() end end)

    -- Settings > Player Window: an on / off switch, and a key that does the same (a "keybutton": click it, then press the key)
    do
        local Settings = Nav and Nav.settingsTab
        if Settings and PlayerWindow.setVisible then
            Settings:AddSection("Player Window")
            -- off until you switch it on; it stays on the screen when the menu is closed
            Settings:AddToggle({ Text = "Player Window", Default = false, Callback = function(on) PlayerWindow.setVisible(on) end })
            PlayerWindow.key = Enum.KeyCode.RightControl
            Settings:AddRebind({ Text = "Player Window Key", Default = PlayerWindow.key, Callback = function(keyCode) PlayerWindow.key = keyCode end })
            -- the key button gets the same "keycap" look as the other key buttons
            pcall(function()
                local rows = {}
                for _, c in ipairs(Settings:GetPage():GetChildren()) do if c:IsA("Frame") then rows[#rows + 1] = c end end
                local keyButton = rows[#rows] and rows[#rows]:FindFirstChildWhichIsA("TextButton")
                if keyButton and Nav.styleKeyButton then Nav.styleKeyButton(keyButton) end
            end)
            gconnect(UserInputService.InputBegan, function(input, processed)
                if processed or not PlayerWindow.key or input.KeyCode ~= PlayerWindow.key then return end
                Dyser:SetToggle("Player Window", not Dyser:GetToggleState("Player Window"))   -- flips the switch in Settings too
            end)
        end
    end

    -- ── Compact top stats bar (FPS / Ping / Players / Memory / Session / Clock) ──
    -- Replaces the old vertical stats card with a slim horizontal overlay.
    local StatsWindow = {}
    local okStats, errStats = pcall(function()
        local UI = Second.UI
        local StatsService = game:GetService("Stats")
        local RunService = game:GetService("RunService")
        local Players = game:GetService("Players")
        local LocalPlayer = Players.LocalPlayer
        local corner, stroke, label = UI.corner, UI.stroke, UI.label
        local GREEN = Color3.fromRGB(70,230,120)
        local YELLOW = Color3.fromRGB(255,200,60)
        local RED = Color3.fromRGB(255,90,90)

        local parent = UI.screenGui.Parent
        local oldGui = parent:FindFirstChild("DyserStats")
        if oldGui then oldGui:Destroy() end

        local gui = Instance.new("ScreenGui")
        gui.Name = "DyserStats"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        gui.DisplayOrder = 2147483646
        gui.Enabled = false
        pcall(function() gui.OnTopOfCoreBlur = true end)
        gui.Parent = OVERLAY

        local POSITIONS = {
            { Vector2.new(0,0), UDim2.fromOffset(12,12) },
            { Vector2.new(1,0), UDim2.new(1,-12,0,12) },
            { Vector2.new(0,1), UDim2.new(0,12,1,-12) },
            { Vector2.new(1,1), UDim2.new(1,-12,1,-12) },
        }

        local frame = Instance.new("Frame", gui)
        frame.Name = "StatsWindow"
        frame.AnchorPoint = POSITIONS[1][1]
        frame.Position = POSITIONS[1][2]
        frame.Size = UDim2.fromOffset(520,30)
        frame.BorderSizePixel = 0
        frame.Active = true
        frame.ClipsDescendants = false
        frame.BackgroundColor3 = Color3.fromRGB(13,16,22)
        frame.BackgroundTransparency = 0.13
        corner(frame, 7)
        -- Use the same UI stroke helper and line color as the main menu so the outline follows its theme.
        table.insert(UI.Acc.strokes, stroke(frame, UI.COLORS.line, 1.15, 0.08))

        local scale = Instance.new("UIScale", frame)
        local function rescale()
            local camera = workspace.CurrentCamera
            local viewport = camera and camera.ViewportSize or gui.AbsoluteSize
            if viewport.X <= 0 then return end
            scale.Scale = math.clamp(math.min(viewport.X / 1100, 1), 0.62, 1) * 0.8   -- 0.8 = size of the stats bar
        end
        gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
        rescale()

        local function makeText(parentObject, text, x, width, color, size, align)
            local obj = label(parentObject, "TextLabel", {
                Position = UDim2.fromOffset(x, 0),
                Size = UDim2.new(0, width, 1, 0),
                BackgroundTransparency = 1,
                Text = text,
                TextSize = size or 13,
                Font = Enum.Font.Code,
                TextColor3 = color or UI.COLORS.text,
                TextXAlignment = align or Enum.TextXAlignment.Center,
                TextYAlignment = Enum.TextYAlignment.Center,
            })
            obj.TextTruncate = Enum.TextTruncate.AtEnd
            return obj
        end

        local function separator(x)
            local line = Instance.new("Frame", frame)
            line.Position = UDim2.fromOffset(x, 6)
            line.Size = UDim2.fromOffset(1, 18)
            line.BackgroundColor3 = UI.COLORS.line
            line.BackgroundTransparency = 0.25
            line.BorderSizePixel = 0
        end

        -- Player identity block: avatar thumbnail + current username.
        local avatar = Instance.new("ImageLabel", frame)
        avatar.Name = "PlayerAvatar"
        avatar.Position = UDim2.fromOffset(5, 5)
        avatar.Size = UDim2.fromOffset(20, 20)
        avatar.BackgroundColor3 = Color3.fromRGB(35,40,48)
        avatar.BorderSizePixel = 0
        avatar.ScaleType = Enum.ScaleType.Crop
        corner(avatar, 16)

        local username = makeText(frame, LocalPlayer.Name, 30, 72, UI.COLORS.text, 10, Enum.TextXAlignment.Left)
        username.Font = Enum.Font.GothamMedium
        separator(106)

        -- Each metric is its own compact slot. Settings can hide any slot; the remaining ones are reflowed.
        local metrics = {
            { key="players", width=34, text="0 P" },
            { key="fps", width=46, text="-- FPS" },
            { key="ping", width=48, text="-- ms" },
            { key="memory", width=52, text="-- MB" },
            { key="session", width=64, text="00:00:00" },
            { key="clock", width=58, text=os.date("%H:%M:%S") },
        }
        local metricLabels = {}
        for _, item in ipairs(metrics) do
            item.label = makeText(frame, item.text, 0, item.width, UI.COLORS.text, 11)
            item.separator = Instance.new("Frame", frame)
            item.separator.Size = UDim2.fromOffset(1, 18)
            item.separator.BackgroundColor3 = UI.COLORS.line
            item.separator.BackgroundTransparency = 0.25
            item.separator.BorderSizePixel = 0
            metricLabels[item.key] = item.label
        end
        -- Expandable player list, matching the radar list's slide-out behavior.
        local TweenService = game:GetService("TweenService")
        local isExpanded, drawerHeight = false, 0
        local listButton = Instance.new("TextButton", frame)
        listButton.Name = "StatsPlayerListToggle"; listButton.Size = UDim2.fromOffset(22, 28)
        listButton.Position = UDim2.new(1, -25, 0, 0); listButton.BackgroundTransparency = 1
        listButton.Text = "▼"; listButton.TextColor3 = UI.COLORS.accent
        listButton.Font = Enum.Font.GothamBold; listButton.TextSize = 15; listButton.ZIndex = 5
        local drawer = Instance.new("ScrollingFrame", frame)
        drawer.Name = "StatsPlayerList"; drawer.Position = UDim2.fromOffset(4, 30)
        drawer.Size = UDim2.new(1, -8, 0, 0); drawer.BackgroundColor3 = Color3.fromRGB(8, 11, 16)
        drawer.BackgroundTransparency = 0.08; drawer.BorderSizePixel = 0; drawer.ScrollBarThickness = 3
        drawer.ScrollBarImageColor3 = UI.COLORS.accent; drawer.CanvasSize = UDim2.new()
        drawer.Visible = false; drawer.ZIndex = 4
        corner(drawer, 6)
        local drawerStroke = stroke(drawer, UI.COLORS.line, 1, 0.18)
        local playerRows = {}
        local function refreshPlayerList()
            local list = Players:GetPlayers()
            table.sort(list, function(a,b) return a.Name:lower() < b.Name:lower() end)
            for i, player in ipairs(list) do
                local row = playerRows[i]
                if not row then
                    row = Instance.new("TextLabel", drawer)
                    row.BackgroundTransparency = 1; row.Size = UDim2.new(1, -8, 0, 16)
                    row.Position = UDim2.fromOffset(4, (i-1)*16); row.Font = Enum.Font.Code
                    row.TextSize = 10; row.TextXAlignment = Enum.TextXAlignment.Left
                    row.TextColor3 = UI.COLORS.text; row.ZIndex = 5; playerRows[i] = row
                end
                local distanceText = ""
                local myChar, theirChar = LocalPlayer.Character, player.Character
                local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
                local theirRoot = theirChar and theirChar:FindFirstChild("HumanoidRootPart")
                if myRoot and theirRoot then distanceText = string.format("  %.0f studs", (myRoot.Position-theirRoot.Position).Magnitude) end
                row.Text = player.Name .. distanceText; row.Visible = true
            end
            for i=#list+1,#playerRows do playerRows[i].Visible=false end
            drawer.CanvasSize = UDim2.fromOffset(0, #list*16)
        end
        local function setExpanded(on)
            isExpanded = on and true or false
            listButton.Text = isExpanded and "▲" or "▼"
            if isExpanded then
                refreshPlayerList(); drawer.Visible = true
                drawerHeight = math.min(math.max(#Players:GetPlayers()*16 + 4, 36), 112)
            else
                drawerHeight = 0
            end
            local targetHeight = drawerHeight
            TweenService:Create(drawer, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                {Size=UDim2.new(1,-8,0,targetHeight)}):Play()
            TweenService:Create(frame, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                {Size=UDim2.fromOffset(frame.Size.X.Offset, 30+targetHeight)}):Play()
            if not isExpanded then task.delay(0.19, function() if not isExpanded then drawer.Visible=false end end) end
        end
        listButton.MouseButton1Click:Connect(function() setExpanded(not isExpanded) end)
        task.spawn(function()
            while gui.Parent do
                if isExpanded then refreshPlayerList() end
                task.wait(1)
            end
        end)

        local enabled = { players=true, fps=true, ping=true, memory=true, session=true, clock=true }
        local function layoutMetrics()
            local x = 112
            for _, item in ipairs(metrics) do
                item.label.Visible = enabled[item.key]
                item.separator.Visible = enabled[item.key]
                if enabled[item.key] then
                    item.separator.Position = UDim2.fromOffset(x, 6)
                    x = x + 7
                    item.label.Position = UDim2.fromOffset(x, 0)
                    item.label.Size = UDim2.new(0, item.width, 1, 0)
                    x = x + item.width + 7
                end
            end
            frame.Size = UDim2.fromOffset(math.max(178, x + 29), isExpanded and 30 + drawerHeight or 30)
            if listButton then listButton.Position = UDim2.new(1, -25, 0, 0) end
        end
        StatsWindow.setMetric = function(key, on)
            if enabled[key] == nil then return end
            enabled[key] = on and true or false
            layoutMetrics()
        end
        layoutMetrics()
        local playerCount = metricLabels.players
        local fpsValue = metricLabels.fps
        local pingValue = metricLabels.ping
        local memoryValue = metricLabels.memory
        local sessionValue = metricLabels.session
        local clockValue = metricLabels.clock

        local function getPing()
            local ok, value = pcall(function()
                return StatsService.Network.ServerStatsItem["Data Ping"]:GetValue()
            end)
            if ok and type(value) == "number" then return value end
            local ok2, fallback = pcall(function()
                return LocalPlayer:GetNetworkPing() * 1000
            end)
            if ok2 and type(fallback) == "number" then return fallback end
            return nil
        end

        local function fmtTime(seconds)
            seconds = math.max(0, math.floor(seconds))
            return string.format("%02d:%02d:%02d",
                math.floor(seconds/3600), math.floor((seconds%3600)/60), seconds%60)
        end

        local function colorFor(value, good, warnAt)
            if value <= good then return GREEN end
            if value <= warnAt then return YELLOW end
            return RED
        end

        local thumbnailOk, thumbnail = pcall(function()
            return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
        end)
        if thumbnailOk and thumbnail then avatar.Image = thumbnail end

        local function update(fps)
            fpsValue.Text = string.format("%d FPS", fps)
            fpsValue.TextColor3 = fps >= 50 and GREEN or (fps >= 30 and YELLOW or RED)

            local ping = getPing()
            if ping then
                pingValue.Text = string.format("%d ms", math.floor(ping + 0.5))
                pingValue.TextColor3 = colorFor(ping, 80, 150)
            else
                pingValue.Text = "-- ms"
                pingValue.TextColor3 = UI.COLORS.muted
            end

            playerCount.Text = string.format("%d P", #Players:GetPlayers())
            playerCount.TextColor3 = UI.COLORS.text

            local memoryOk, memory = pcall(function()
                return StatsService:GetTotalMemoryUsageMb()
            end)
            memoryValue.Text = memoryOk and string.format("%.0f MB", memory) or "-- MB"
            memoryValue.TextColor3 = UI.COLORS.text

            sessionValue.Text = fmtTime(time())
            sessionValue.TextColor3 = UI.COLORS.text
            clockValue.Text = os.date("%H:%M:%S")
            clockValue.TextColor3 = UI.COLORS.text
        end

        StatsWindow.cornerIndex = 1
        StatsWindow.frame = frame
        StatsWindow.dragHandle = frame
        StatsWindow.setPosition = function(i)
            if POSITIONS[i] then
                -- Keep the Stats bar in top-left coordinate space. Using a
                -- bottom AnchorPoint with a mixed ScreenGui can make the
                -- docking manager interpret its Position as an off-screen
                -- coordinate after the next layout pass.
                frame.AnchorPoint = Vector2.new(0, 0)
                local camera = workspace.CurrentCamera
                local viewportSize = camera and camera.ViewportSize or gui.AbsoluteSize
                local width, height = viewportSize.X, viewportSize.Y
                local size = frame.AbsoluteSize
                local x = (i == 2 or i == 4) and math.max(0, width - size.X - 12) or 12
                local y = (i == 3 or i == 4) and math.max(0, height - size.Y - 12) or 12
                frame.Position = UDim2.fromOffset(x, y)
                StatsWindow.cornerIndex = i
            end
        end

        local conn
        StatsWindow.setVisible = function(on)
            gui.Enabled = on and true or false
            if conn then conn:Disconnect(); conn = nil end
            if not on then return end
            local frames, elapsed, shown = 0, 0, 0
            update(0)
            conn = RunService.RenderStepped:Connect(function(dt)
                frames = frames + 1
                elapsed = elapsed + dt
                if elapsed >= 0.25 then
                    local instantaneous = frames / elapsed
                    shown = shown == 0 and instantaneous or (shown * 0.5 + instantaneous * 0.5)
                    frames, elapsed = 0, 0
                    update(math.floor(shown + 0.5))
                end
            end)
        end

        Second.UI.screenGui.Destroying:Connect(function()
            if conn then conn:Disconnect(); conn = nil end
            gui:Destroy()
        end)
        StatsWindow.gui = gui
    end)
    if not okStats then warn("[Dyser] The stats window could not be built: " .. tostring(errStats)) end
    ctx.addCleanup(function() if StatsWindow.gui then StatsWindow.gui:Destroy() end end)

    -- Settings > Overlay: Stats Window on/off, and which corner it sits in
    do
        local Settings = Nav and Nav.settingsTab
        if Settings and StatsWindow.setVisible then
            Settings:AddSection("Stats Window")
            Settings:AddToggle({ Text = "Stats Window", Callback = function(on) StatsWindow.setVisible(on) end })
            Settings:AddDropdown({ Text = "Stats Position", Default = 1, Options = { "Top Left", "Top Right", "Bottom Left", "Bottom Right" },
                Callback = function(i) if StatsWindow.setPosition then StatsWindow.setPosition(i) end end })
            Settings:AddSection("Stats Items")
            Settings:AddToggle({ Text = "Players", Default = true, Callback = function(on) StatsWindow.setMetric("players", on) end })
            Settings:AddToggle({ Text = "FPS", Default = true, Callback = function(on) StatsWindow.setMetric("fps", on) end })
            Settings:AddToggle({ Text = "Ping", Default = true, Callback = function(on) StatsWindow.setMetric("ping", on) end })
            Settings:AddToggle({ Text = "Memory", Default = true, Callback = function(on) StatsWindow.setMetric("memory", on) end })
            Settings:AddToggle({ Text = "Session Time", Default = true, Callback = function(on) StatsWindow.setMetric("session", on) end })
            Settings:AddToggle({ Text = "Clock", Default = true, Callback = function(on) StatsWindow.setMetric("clock", on) end })
        end
    end

    -- Four-corner docking with animated yellow preview and vertical panel stacks.
    do
        local UserInputService = game:GetService("UserInputService")
        local Players = game:GetService("Players")
        local RunService = game:GetService("RunService")
        local screen = Second.UI.screenGui
        local guiRoot = screen.Parent
        local activeDrag = nil
        local positions = {}
        -- Track dimensions as well as positions: Radar and PlayerWindow can
        -- grow/shrink when their contents change without moving their roots.
        local panelSizes = {}
        local panelCorners = {}
        -- Stable logical order prevents a running tween from changing the
        -- insertion order when the user starts another drag immediately.
        local panelOrder = {}
        local panelTweens = {}
        -- Minimized panels are represented by compact, clickable thumbnails.
        local minimizedPanels = {}
        local miniButtons = {}

        local GuiService = game:GetService("GuiService")
        local function screenGuiOf(frame)
            return frame and frame:FindFirstAncestorWhichIsA("ScreenGui") or nil
        end
        -- Every panel gui ignores the top-bar inset. AbsolutePosition and input.Position do not start at the
        -- corner of such a gui, so both are converted to real screen pixels (measured from PanelDockOverlay).
        local previewGui
        local function viewport()
            local v = previewGui.AbsoluteSize
            return (v.X > 0 and v.X or 800), (v.Y > 0 and v.Y or 600)
        end
        local function screenPos(object) return object.AbsolutePosition - previewGui.AbsolutePosition end
        local function inputPos(input) return Vector2.new(input.Position.X, input.Position.Y) - previewGui.AbsolutePosition end
        local function guiOrigin() return Vector2.new(0, 0) end

        -- Panels can belong to different ScreenGuis, some with IgnoreGuiInset
        -- enabled and some without it. Use one shared safe top edge for a whole
        -- stack so mixed panels never tuck underneath Roblox's top bar.
        local function stackTopInset(stack, extraFrame)
            local top = 0
            if extraFrame and extraFrame.Parent then
                top = math.max(top, guiOrigin(extraFrame).Y)
            end
            for _, panel in ipairs(stack) do
                if panel and panel.Parent then
                    top = math.max(top, guiOrigin(panel).Y)
                end
            end
            return top
        end

        local function getPanels()
            local panels = {
                { frame=Radar.holder, kind="radar", corner=Radar.cornerIndex, enabled=Radar.holder and Radar.holder.Visible and Radar.gui and Radar.gui.Enabled },
                { frame=StatsWindow.frame, kind="stats", corner=StatsWindow.cornerIndex, enabled=StatsWindow.frame and StatsWindow.frame.Visible and StatsWindow.gui and StatsWindow.gui.Enabled },
                { frame=PlayerWindow.frame, kind="player", corner=PlayerWindow.cornerIndex, enabled=PlayerWindow.frame and PlayerWindow.frame.Visible },
                { frame=ChatWindow.frame, kind="chat", corner=ChatWindow.cornerIndex, enabled=ChatWindow.frame and ChatWindow.frame.Visible },
                { frame=Compass.holder, kind="compass", corner=Compass.cornerIndex, enabled=Compass.holder and Compass.holder.Visible and Compass.gui and Compass.gui.Enabled },
            }
            local out = {}
            for _, item in ipairs(panels) do
                if item.enabled and item.frame and item.frame.Parent and not minimizedPanels[item.frame] then
                    out[#out+1] = item
                end
            end
            return out
        end

        -- x/y are absolute screen coordinates. Apply a delta to the frame's
        -- own ScreenGui coordinate space so IgnoreGuiInset differences cannot
        -- shift the preview or the committed panel away from the real slot.
        local function setPixelPosition(frame, x, y)
            frame.AnchorPoint = Vector2.new(0, 0)
            local current = screenPos(frame)
            local pos = frame.Position
            local dx, dy = x - current.X, y - current.Y
            frame.Position = UDim2.new(pos.X.Scale, pos.X.Offset + dx,
                pos.Y.Scale, pos.Y.Offset + dy)
            positions[frame] = Vector2.new(x, y)
        end

        local function clampPosition(frame, x, y)
            local width, height = viewport()
            local size = frame.AbsoluteSize
            return math.clamp(x, 0, math.max(0, width-size.X)),
                   math.clamp(y, 0, math.max(0, height-size.Y))
        end

        local function isInteractiveAt(frame, x, y, kind)
            if kind == "radar" then
                -- The radar itself is the click-to-minimize and drag surface.
                local handle = Radar.dragHandle
                if not handle or not handle.Parent then return true end
                local p, size = screenPos(handle), handle.AbsoluteSize
                return not (x >= p.X and x <= p.X + size.X and y >= p.Y and y <= p.Y + size.Y)
            elseif kind == "player" then
                -- Keep PlayerWindow fields usable; only its title bar starts a move.
                local handle = PlayerWindow.dragHandle
                if not handle or not handle.Parent then return true end
                local p, size = screenPos(handle), handle.AbsoluteSize
                return not (x >= p.X and x <= p.X + size.X and y >= p.Y and y <= p.Y + size.Y)
            elseif kind == "chat" then
                -- Only the title bar moves the chat; its minimize button and the stretch grips keep working.
                local function inside(object)
                    if not object or not object.Parent or not object.Visible then return false end
                    local p, size = screenPos(object), object.AbsoluteSize
                    return x >= p.X and x <= p.X + size.X and y >= p.Y and y <= p.Y + size.Y
                end
                if inside(ChatWindow.button) then return true end
                for _, grip in ipairs(ChatWindow.grips or {}) do
                    if inside(grip) then return true end
                end
                return not inside(ChatWindow.dragHandle)
            end
            for _, obj in ipairs(frame:GetDescendants()) do
                if (obj:IsA("GuiButton") or obj:IsA("TextBox") or obj:IsA("ScrollingFrame")) and obj.Visible then
                    local p, size = screenPos(obj), obj.AbsoluteSize
                    if x >= p.X and x <= p.X + size.X and y >= p.Y and y <= p.Y + size.Y then return true end
                end
            end
            return false
        end

        -- Four corner anchors, with vertical stacks growing inward from each corner.
        local STACK_GAP = 8
        local SIDE = 14   -- distance from the left / right edge, the same for every panel
        local PREVIEW_COLOR = Color3.fromRGB(255, 215, 0)
        -- A dedicated top-layer ScreenGui keeps the yellow preview visible
        -- above panels that live in separate ScreenGuis with higher DisplayOrder.
        previewGui = Instance.new("ScreenGui")
        previewGui.Name = "PanelDockOverlay"
        previewGui.ResetOnSpawn = false
        previewGui.IgnoreGuiInset = true
        previewGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        previewGui.DisplayOrder = 2147483647
        pcall(function() previewGui.OnTopOfCoreBlur = true end)
        previewGui.Parent = OVERLAY

        local preview = Instance.new("Frame")
        preview.Name = "PanelDockPreview"
        preview.BackgroundColor3 = PREVIEW_COLOR
        preview.BackgroundTransparency = 0.78
        preview.BorderSizePixel = 0
        preview.Visible = false
        preview.Active = false
        preview.Selectable = false
        preview.ZIndex = 9998
        preview.Parent = previewGui
        local previewCorner = Instance.new("UICorner")
        previewCorner.CornerRadius = UDim.new(0, 7)
        previewCorner.Parent = preview
        local previewStroke = Instance.new("UIStroke")
        previewStroke.Color = PREVIEW_COLOR
        previewStroke.Thickness = 3
        previewStroke.Transparency = 0.05
        previewStroke.Parent = preview
        local TweenService = game:GetService("TweenService")
        local previewTween = TweenService:Create(previewStroke,
            TweenInfo.new(0.42, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
            { Transparency = 0.72, Thickness = 5 })
        previewTween:Play()

        local cornerPanels, reflowCorner, rebalanceOverflow, setPanelCorner

        local function panelLabel(frame)
            if frame == Radar.holder then return "RADAR" end
            if frame == StatsWindow.frame then return "STATS" end
            if frame == PlayerWindow.frame then return "PLAYER" end
            if frame == Compass.holder then return "COMPASS" end
            if frame == ChatWindow.frame then return "CHAT" end
            return "PANEL"
        end

        local function panelGlyph(frame)
            if frame == Radar.holder then return "◉" end
            if frame == StatsWindow.frame then return "▥" end
            if frame == PlayerWindow.frame then return "♙" end
            if frame == Compass.holder then return "✥" end
            if frame == ChatWindow.frame then return "✉" end
            return "□"
        end

        local MINI_EDGE = 10
        local MINI_GAP = 8
        local miniDrag = nil   -- the minimized tile that is being dragged

        -- Minimized tiles reserve real space in the same corner stack as panels.
        -- The top-layer thumbnail GUI must never cover a live window.
        local function miniStackHeight(cornerIndex)
            local entries = {}
            for panel, mini in pairs(minimizedPanels) do
                if mini and mini.Parent and (panelCorners[panel] or 1) == cornerIndex then
                    entries[#entries + 1] = mini
                end
            end
            local total = 0
            for _, mini in ipairs(entries) do total = total + mini.AbsoluteSize.Y end
            if #entries > 1 then total = total + (#entries - 1) * MINI_GAP end
            return total, #entries
        end

        local function layoutMiniThumbnails()
            local screenWidth, screenHeight = viewport()
            local edge = MINI_EDGE
            local preferredGap = MINI_GAP
            local perCorner = { {}, {}, {}, {} }
            for panel, mini in pairs(minimizedPanels) do
                if mini and mini.Parent then
                    local corner = panelCorners[panel] or 1
                    table.insert(perCorner[corner], { panel=panel, mini=mini })
                end
            end

            for corner = 1, 4 do
                local entries = perCorner[corner]
                table.sort(entries, function(a, b)
                    return (panelOrder[a.panel] or 0) < (panelOrder[b.panel] or 0)
                end)

                local totalHeight = 0
                for _, entry in ipairs(entries) do
                    totalHeight = totalHeight + entry.mini.AbsoluteSize.Y
                end
                local availableHeight = math.max(0, screenHeight - edge * 2)
                local gap = preferredGap
                if #entries > 1 then
                    gap = math.min(preferredGap,
                        math.max(0, (availableHeight - totalHeight) / (#entries - 1)))
                end

                local tileWidth = (#entries > 0) and entries[1].mini.AbsoluteSize.X or 116
                local x = (corner == 1 or corner == 3)
                    and edge or math.max(edge, screenWidth - edge - tileWidth)
                x = math.clamp(x, edge, math.max(edge, screenWidth - edge - tileWidth))
                local cursor = (corner <= 2) and edge or (screenHeight - edge)

                for _, entry in ipairs(entries) do
                    local mini = entry.mini
                    local miniHeight = mini.AbsoluteSize.Y
                    local y
                    if corner <= 2 then
                        y = cursor
                        cursor = cursor + miniHeight + gap
                    else
                        y = cursor - miniHeight
                        cursor = y - gap
                    end
                    -- If the screen is shorter than the combined tiles, keep
                    -- each tile on-screen; the adaptive gap becomes zero.
                    y = math.clamp(y, edge, math.max(edge, screenHeight - edge - miniHeight))
                    if not (miniDrag and miniDrag.mini == mini) then mini.Position = UDim2.fromOffset(x, y) end
                end
            end
        end

        -- A thumbnail is a live shortcut, not a second on/off switch. Minimizing
        -- only hides the visual frame; it deliberately leaves its ScreenGui and
        -- the Settings toggle enabled so restoring it never requires reopening it.
        local function miniStatus(frame)
            if frame == Radar.holder then
                return tostring(math.max(0, #Players:GetPlayers() - 1)) .. " PLAYERS"
            elseif frame == PlayerWindow.frame then
                local character = Players.LocalPlayer and Players.LocalPlayer.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                return humanoid and ("HP " .. tostring(math.floor(humanoid.Health + 0.5))) or "PLAYER INFO"
            elseif frame == Compass.holder then
                local camera = workspace.CurrentCamera
                if camera then
                    local look = camera.CFrame.LookVector
                    local degrees = (math.deg(math.atan2(look.X, -look.Z)) + 360) % 360
                    local directions = {"N", "NE", "E", "SE", "S", "SW", "W", "NW"}
                    return directions[(math.floor((degrees + 22.5) / 45) % 8) + 1]
                end
                return "DIRECTION"
            elseif frame == StatsWindow.frame then
                -- Reuse the values already rendered by the real stats panel.
                for _, object in ipairs(frame:GetDescendants()) do
                    if object:IsA("TextLabel") and object.Visible then
                        local value = tostring(object.Text or "")
                        if value:find("FPS") or value:find("ms") or value:find("MB") then
                            return value:gsub("%s+", " "):sub(1, 24)
                        end
                    end
                end
                return "LIVE STATS"
            end
            if frame == ChatWindow.frame then return tostring(ChatWindow.count()) .. " MESSAGES" end
            return "TAP TO RESTORE"
        end

        local function minimizePanel(frame)
            if not frame or not frame.Parent or minimizedPanels[frame] then return end
            local corner = panelCorners[frame] or 1
            local mini = Instance.new("TextButton")
            mini.Name = "DyserMini_" .. panelLabel(frame)
            mini.Size = UDim2.fromOffset(116, 42)
            mini.BackgroundColor3 = Color3.fromRGB(35, 38, 46)
            mini.BackgroundTransparency = 0.08
            mini.BorderSizePixel = 0
            mini.Text = panelGlyph(frame) .. "  " .. panelLabel(frame)
            mini.TextColor3 = Color3.fromRGB(255, 225, 90)
            mini.TextSize = 12
            mini.Font = Enum.Font.GothamBold
            mini.TextYAlignment = Enum.TextYAlignment.Top
            mini.TextXAlignment = Enum.TextXAlignment.Center
            mini.AutoButtonColor = true
            mini.ZIndex = 10000
            mini.Parent = previewGui
            local round = Instance.new("UICorner")
            round.CornerRadius = UDim.new(0, 7)
            round.Parent = mini
            local stroke = Instance.new("UIStroke")
            stroke.Color = Color3.fromRGB(255, 215, 0)
            stroke.Thickness = 1.5
            stroke.Parent = mini
            local status = Instance.new("TextLabel")
            status.Name = "LiveStatus"
            status.BackgroundTransparency = 1
            status.Position = UDim2.fromOffset(4, 21)
            status.Size = UDim2.new(1, -8, 0, 15)
            status.Font = Enum.Font.Gotham
            status.TextSize = 10
            status.TextColor3 = Color3.fromRGB(205, 211, 222)
            status.Text = miniStatus(frame)
            status.TextTruncate = Enum.TextTruncate.AtEnd
            status.ZIndex = mini.ZIndex + 1
            status.Parent = mini
            minimizedPanels[frame] = mini
            miniButtons[frame] = nil
            frame:SetAttribute("Minimized", true)
            frame.Visible = false
            -- The tile now occupies the edge slot; live panels reflow inward.
            layoutMiniThumbnails()
            reflowCorner(corner)
            rebalanceOverflow()
            layoutMiniThumbnails()
            local function restore()
                if not frame or not frame.Parent then
                    mini:Destroy()
                    minimizedPanels[frame] = nil
                    return
                end
                minimizedPanels[frame] = nil
                mini:Destroy()
                frame:SetAttribute("Minimized", nil)
                frame.Visible = true
                layoutMiniThumbnails()
                local targetCorner = panelCorners[frame] or corner
                local nextOrder = 1
                for _, other in ipairs(cornerPanels(targetCorner, frame)) do
                    nextOrder = math.max(nextOrder, (panelOrder[other] or 0) + 1)
                end
                panelOrder[frame] = nextOrder
                reflowCorner(targetCorner)
                rebalanceOverflow()
                layoutMiniThumbnails()
            end
            -- drag = move the tile to another corner; a click without moving = open the panel
            mini.InputBegan:Connect(function(input)
                if miniDrag or (input.UserInputType ~= Enum.UserInputType.MouseButton1
                    and input.UserInputType ~= Enum.UserInputType.Touch) then return end
                miniDrag = { mini = mini, panel = frame, input = input, restore = restore,
                    start = inputPos(input), origin = screenPos(mini) }
            end)
        end

        local function cornerAnchor(frame, index)
            local width, height = viewport()
            local size = frame.AbsoluteSize
            local origin = guiOrigin(frame)
            local minY = origin.Y
            local minX = SIDE
            local maxX = math.max(0, width - size.X - SIDE)
            local maxY = math.max(minY, height - size.Y)
            if index == 1 then return Vector2.new(minX, minY) end       -- top-left
            if index == 2 then return Vector2.new(maxX, minY) end    -- top-right
            if index == 3 then return Vector2.new(minX, maxY) end       -- bottom-left
            return Vector2.new(maxX, maxY)                           -- bottom-right
        end

        local function nearestCornerIndex(frame, x, y)
            local current = Vector2.new(x, y)
            local bestIndex, bestDistance = 1, math.huge
            for i = 1, 4 do
                local corner = cornerAnchor(frame, i)
                local distance = (current-corner).Magnitude
                if distance < bestDistance then bestIndex, bestDistance = i, distance end
            end
            return bestIndex
        end

        local function rectOverlaps(x, y, size, other, gap)
            local p, z = screenPos(other), other.AbsoluteSize
            return x < p.X + z.X + gap and x + size.X + gap > p.X
                and y < p.Y + z.Y + gap and y + size.Y + gap > p.Y
        end

        -- Phone-style insertion: drop above/below a panel to insert it there;
        -- the rest of that corner stack shifts smoothly to make room.
        cornerPanels = function(cornerIndex, draggedFrame)
            local result = {}
            for _, item in ipairs(getPanels()) do
                local other = item.frame
                if other ~= Compass.holder and other ~= draggedFrame and other.Parent then
                    -- Corner membership is persistent. Re-inferring it from the
                    -- current position fails for long stacks that extend toward
                    -- the opposite edge of the screen.
                    local assignedCorner = panelCorners[other]
                    if not assignedCorner then
                        local pos = screenPos(other)
                        assignedCorner = nearestCornerIndex(other, pos.X, pos.Y)
                        panelCorners[other] = assignedCorner
                    end
                    if assignedCorner == cornerIndex then
                        result[#result+1] = other
                    end
                end
            end
            local fromTop = cornerIndex <= 2
            table.sort(result, function(a, b)
                local orderA, orderB = panelOrder[a], panelOrder[b]
                if orderA ~= nil and orderB ~= nil and orderA ~= orderB then
                    return orderA < orderB
                end
                if orderA ~= nil and orderB == nil then return true end
                if orderA == nil and orderB ~= nil then return false end
                if fromTop then return screenPos(a).Y < screenPos(b).Y end
                return screenPos(a).Y > screenPos(b).Y
            end)
            return result
        end

        local function statsFloor(panel, cornerIndex)
            local stats = StatsWindow.frame
            if cornerIndex > 2 or not stats or panel == stats or panelCorners[stats] ~= 3 - cornerIndex then return 0 end
            for _, item in ipairs(getPanels()) do
                if item.frame == stats then
                    local at = positions[stats] or screenPos(stats)
                    local x = cornerAnchor(panel, cornerIndex).X
                    if x < at.X + stats.AbsoluteSize.X and x + panel.AbsoluteSize.X > at.X then
                        return at.Y + stats.AbsoluteSize.Y + STACK_GAP
                    end
                end
            end
            return 0
        end

        local function insertionPlan(frame, cornerIndex, pointerY)
            local width, height = viewport()
            local stack = cornerPanels(cornerIndex, frame)
            local topInset = stackTopInset(stack, frame)
            local miniHeight, miniCount = miniStackHeight(cornerIndex)
            -- Match reflowCorner exactly: the insertion preview/commit must
            -- start inside the free area, never in the reserved thumbnail lane.
            local edgeY
            if cornerIndex <= 2 then
                -- Keep the same safe outer margin as reflowCorner, even when
                -- there are no minimized thumbnails in this corner.
                edgeY = math.max(topInset, MINI_EDGE) + miniHeight + STACK_GAP
            else
                -- Reserve a real bottom safe margin on every insertion.
                -- Without this, a newly dropped Stats bar could land exactly
                -- on the viewport edge and be clipped by the device safe area.
                edgeY = height - MINI_EDGE - miniHeight - STACK_GAP
            end
            local insertAt = #stack + 1
            for i, other in ipairs(stack) do
                local op = screenPos(other)
                local mid = op.Y + other.AbsoluteSize.Y/2
                if (cornerIndex <= 2 and pointerY < mid)
                    or (cornerIndex >= 3 and pointerY > mid) then
                    insertAt = i
                    break
                end
            end
            table.insert(stack, insertAt, frame)
            for _, panel in ipairs(stack) do edgeY = cornerIndex <= 2 and math.max(edgeY, statsFloor(panel, cornerIndex)) or edgeY end

            local x = cornerAnchor(frame, cornerIndex).X
            local cursor = edgeY
            local plan = {}
            for _, panel in ipairs(stack) do
                local panelSize = panel.AbsoluteSize
                local y
                if cornerIndex <= 2 then
                    y = cursor
                    cursor = cursor + panelSize.Y + STACK_GAP
                else
                    y = cursor - panelSize.Y
                    cursor = y - STACK_GAP
                end
                local safeTop = guiOrigin(panel).Y
                local safeY = math.clamp(y, safeTop, math.max(safeTop, height - panelSize.Y))
                plan[#plan+1] = { frame=panel, x=x, y=safeY }
            end
            local fits = (cornerIndex <= 2 and cursor - STACK_GAP <= height)
                or (cornerIndex >= 3 and cursor + STACK_GAP >= topInset)
            if not fits then return nil, nil end
            -- the corner is refused when the new stack would cover anything standing elsewhere
            -- (a tall window from the opposite corner, the compass, a minimized tile)
            local planned, obstacles = {}, {}
            for _, entry in ipairs(plan) do planned[entry.frame] = true end
            for _, item in ipairs(getPanels()) do
                -- a dropped stats bar does not collide with the other top column: that column moves down
                local pushedDown = frame == StatsWindow.frame and cornerIndex <= 2 and panelCorners[item.frame] == 3 - cornerIndex
                if not planned[item.frame] and not pushedDown then
                    obstacles[#obstacles + 1] = { at = positions[item.frame] or screenPos(item.frame), size = item.frame.AbsoluteSize }
                end
            end
            for panel, mini in pairs(minimizedPanels) do
                if panel ~= frame and mini.Visible and (panelCorners[panel] or 1) ~= cornerIndex then
                    obstacles[#obstacles + 1] = { at = screenPos(mini), size = mini.AbsoluteSize }
                end
            end
            for _, entry in ipairs(plan) do
                local size = entry.frame.AbsoluteSize
                for _, o in ipairs(obstacles) do
                    if entry.x < o.at.X + o.size.X and entry.x + size.X > o.at.X
                        and entry.y < o.at.Y + o.size.Y and entry.y + size.Y > o.at.Y then
                        return nil, nil
                    end
                end
            end
            local target
            for _, entry in ipairs(plan) do
                if entry.frame == frame then target = Vector2.new(entry.x, entry.y); break end
            end
            return target, plan
        end

        -- Compatibility helper used when normalizing windows at startup/resize:
        -- append the panel to the inward end of the selected corner stack.
        local function stackPosition(frame, cornerIndex, excluded)
            local _, height = viewport()
            local pointerY = (cornerIndex <= 2) and height or 0
            local target, plan = insertionPlan(frame, cornerIndex, pointerY)
            return target, cornerIndex, plan
        end

        local function findInsertion(frame, x, y)
            local preferred = nearestCornerIndex(frame, x, y)
            local order = { preferred }
            for i = 1, 4 do if i ~= preferred then order[#order+1] = i end end
            for _, cornerIndex in ipairs(order) do
                local target, plan = insertionPlan(frame, cornerIndex, y + frame.AbsoluteSize.Y/2)
                if target then return cornerIndex, target, plan end
            end
            return nil, nil, nil
        end

        local function compassDockTarget(y)
            local width, height = viewport()
            local size = Compass.holder.AbsoluteSize
            local top = (y + size.Y / 2) < (height / 2)
            local targetY = top and 10 or math.max(0, height - size.Y - 10)
            return top and 2 or 4, Vector2.new((width - size.X) / 2, targetY), top
        end

        local function updatePreview(frame, x, y)
            local cornerIndex, target
            if frame == Compass.holder then
                cornerIndex, target = compassDockTarget(y)
            else
                cornerIndex, target = findInsertion(frame, x, y)
            end
            if not target then preview.Visible = false; return nil, nil end
            local origin = guiOrigin(preview)
            preview.Position = UDim2.fromOffset(target.X-origin.X, target.Y-origin.Y)
            preview.Size = UDim2.fromOffset(frame.AbsoluteSize.X, frame.AbsoluteSize.Y)
            preview.Visible = true
            return cornerIndex, target
        end

        local function stopPanelTween(panel)
            local oldTween = panelTweens[panel]
            if oldTween then
                pcall(function() oldTween:Cancel() end)
                panelTweens[panel] = nil
            end
        end

        -- Reflow a whole corner in one pass. Moving panels one-by-one while
        -- recalculating the remaining stack can reverse their order or drift.
        reflowCorner = function(cornerIndex)
            local stack = cornerPanels(cornerIndex, nil)
            if #stack == 0 then return false end
            local _, height = viewport()
            local topInset = stackTopInset(stack, nil)
            local miniHeight = miniStackHeight(cornerIndex)
            -- Top tiles occupy the outer edge; live panels start beneath them.
            -- Bottom tiles occupy the bottom edge; live panels end above them.
            local cursor = (cornerIndex <= 2)
                and (math.max(topInset, MINI_EDGE) + miniHeight + STACK_GAP)
                or (height - MINI_EDGE - miniHeight - STACK_GAP)
            for _, panel in ipairs(stack) do cursor = cornerIndex <= 2 and math.max(cursor, statsFloor(panel, cornerIndex)) or cursor end
            local plan = {}
            for _, panel in ipairs(stack) do
                local size = panel.AbsoluteSize
                local y
                if cornerIndex <= 2 then
                    y = cursor
                    cursor = cursor + size.Y + STACK_GAP
                else
                    y = cursor - size.Y
                    cursor = y - STACK_GAP
                end
                local safeTop = guiOrigin(panel).Y
                local safeY = math.clamp(y, safeTop, math.max(safeTop, height - size.Y))
                plan[#plan+1] = { frame=panel, x=cornerAnchor(panel, cornerIndex).X, y=safeY }
            end
            local fits = (cornerIndex <= 2 and cursor - STACK_GAP <= height)
                or (cornerIndex >= 3 and cursor + STACK_GAP >= topInset)
            -- Even if the combined stack is temporarily too tall, apply the
            -- individually clamped positions first. This guarantees that a
            -- panel (especially the compass) is not left below the viewport;
            -- rebalanceOverflow will move panels to other corners next.
            for _, entry in ipairs(plan) do
                local panel = entry.frame
                stopPanelTween(panel)
                panel.AnchorPoint = Vector2.new(0, 0)
                local origin = guiOrigin(panel)
                local tween = TweenService:Create(panel,
                    TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                    { Position = UDim2.fromOffset(entry.x-origin.X, entry.y-origin.Y) })
                panelTweens[panel] = tween
                positions[panel] = Vector2.new(entry.x, entry.y)
                tween.Completed:Connect(function()
                    if panelTweens[panel] == tween then panelTweens[panel] = nil end
                end)
                tween:Play()
            end
            return fits
        end

        -- Automatically redistribute panels when a viewport change makes a
        -- corner stack too tall. Panels are moved from the inward end of an
        -- overflowing stack to the corner with the most remaining capacity.
        -- Existing order is preserved; no panel is freely positioned.
        setPanelCorner = function(panel, cornerIndex)
            panelCorners[panel] = cornerIndex
            if panel == Radar.holder then Radar.cornerIndex = cornerIndex end
            if panel == StatsWindow.frame then StatsWindow.cornerIndex = cornerIndex end
            if panel == PlayerWindow.frame then PlayerWindow.cornerIndex = cornerIndex end
            if panel == Compass.holder then Compass.cornerIndex = cornerIndex end
            if panel == ChatWindow.frame then ChatWindow.cornerIndex = cornerIndex end
        end

        local function stackMetrics(cornerIndex, extraPanel)
            local stack = cornerPanels(cornerIndex, nil)
            local _, height = viewport()
            local topInset = stackTopInset(stack, extraPanel)
            local used = 0
            for _, panel in ipairs(stack) do
                used = used + panel.AbsoluteSize.Y
            end
            if #stack > 1 then used = used + (#stack - 1) * STACK_GAP end
            local miniHeight, miniCount = miniStackHeight(cornerIndex)
            local outerBoundary
            if cornerIndex <= 2 then
                -- Capacity must use exactly the same reserved edge lane as
                -- reflowCorner and insertionPlan.
                outerBoundary = math.max(topInset, MINI_EDGE) + miniHeight + STACK_GAP
                return stack, used, math.max(0, height - outerBoundary - 2), topInset
            else
                outerBoundary = height - MINI_EDGE - miniHeight - STACK_GAP
                return stack, used, math.max(0, outerBoundary - topInset - 2), topInset
            end
        end

        rebalanceOverflow = function()
            local movedAny = false
            local maxPasses = math.max(1, #getPanels() * 4)

            for _ = 1, maxPasses do
                local movedThisPass = false

                for sourceCorner = 1, 4 do
                    local sourceStack, sourceUsed, sourceCapacity = stackMetrics(sourceCorner)
                    if sourceUsed > sourceCapacity and #sourceStack > 1 then
                        -- The last entry is the innermost panel in either a
                        -- top-anchored or bottom-anchored stack.
                        local panel = sourceStack[#sourceStack]
                        local bestCorner, bestRemaining = nil, -math.huge

                        for offset = 1, 3 do
                            local candidate = ((sourceCorner - 1 + offset) % 4) + 1
                            local destStack, destUsed, destCapacity = stackMetrics(candidate, panel)
                            local gap = (#destStack > 0) and STACK_GAP or 0
                            local required = panel.AbsoluteSize.Y + gap
                            local remaining = destCapacity - destUsed - required
                            if remaining >= 0 and remaining > bestRemaining and stackPosition(panel, candidate) then
                                bestCorner = candidate
                                bestRemaining = remaining
                            end
                        end

                        if bestCorner then
                            local destStack = cornerPanels(bestCorner, nil)
                            local nextOrder = 1
                            for _, other in ipairs(destStack) do
                                nextOrder = math.max(nextOrder, (panelOrder[other] or 0) + 1)
                            end
                            panelOrder[panel] = nextOrder
                            setPanelCorner(panel, bestCorner)
                            movedThisPass = true
                            movedAny = true
                            reflowCorner(sourceCorner)
                            reflowCorner(bestCorner)
                            break
                        end
                    elseif sourceUsed > sourceCapacity and #sourceStack == 1 then
                        -- A single panel taller than the usable screen cannot
                        -- be made to fit by moving it to another corner.
                    end
                end

                if not movedThisPass then break end
            end

            return movedAny
        end

        local function commitToStack(frame, x, y, dragOrigin)
            if frame == Compass.holder then
                local cornerIndex, target, top = compassDockTarget(y)
                stopPanelTween(frame)
                frame.AnchorPoint = Vector2.new(0.5, top and 0 or 1)
                frame.Position = top and UDim2.new(0.5, 0, 0, 10) or UDim2.new(0.5, 0, 1, -10)
                panelCorners[frame] = cornerIndex
                Compass.cornerIndex = cornerIndex
                positions[frame] = Vector2.new(target.X, target.Y)
                preview.Visible = false
                return true
            end
            local cornerIndex, _, plan = findInsertion(frame, x, y)
            if not plan then
                -- Never leave a panel at an arbitrary free-drag position.
                -- If no valid stack can fit, return it to its pre-drag slot.
                stopPanelTween(frame)
                if frame.Parent and dragOrigin then
                    setPixelPosition(frame, dragOrigin.X, dragOrigin.Y)
                end
                preview.Visible = false
                return false
            end

            for orderIndex, entry in ipairs(plan) do
                local panel = entry.frame
                panelCorners[panel] = cornerIndex
                panelOrder[panel] = orderIndex
                stopPanelTween(panel)
                if panel == frame then
                    setPixelPosition(panel, entry.x, entry.y)
                else
                    panel.AnchorPoint = Vector2.new(0, 0)
                    local origin = guiOrigin(panel)
                    local tween = TweenService:Create(panel,
                        TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                        { Position = UDim2.fromOffset(entry.x-origin.X, entry.y-origin.Y) })
                    panelTweens[panel] = tween
                    tween.Completed:Connect(function()
                        if panelTweens[panel] == tween then panelTweens[panel] = nil end
                    end)
                    tween:Play()
                    positions[panel] = Vector2.new(entry.x, entry.y)
                end
            end
            if frame == Radar.holder then Radar.cornerIndex = cornerIndex end
            if frame == StatsWindow.frame then StatsWindow.cornerIndex = cornerIndex end
            if frame == PlayerWindow.frame then PlayerWindow.cornerIndex = cornerIndex end
            if frame == Compass.holder then Compass.cornerIndex = cornerIndex end
            if frame == ChatWindow.frame then ChatWindow.cornerIndex = cornerIndex end
            if cornerIndex <= 2 then reflowCorner(3 - cornerIndex) end   -- same side, only lower
            preview.Visible = false
            return true
        end

        -- Assign each visible panel to a corner once before normalizing. Keep
        -- this identity stable even when a tall stack reaches the far edge.
        do
            local panels = getPanels()
            for _, item in ipairs(panels) do
                local f = item.frame
                panelCorners[f] = ((item.corner and item.corner >= 1 and item.corner <= 4)
                    and item.corner or nearestCornerIndex(f, screenPos(f).X, screenPos(f).Y))
            end
            for cornerIndex = 1, 4 do
                local stack = cornerPanels(cornerIndex, nil)
                for orderIndex, panel in ipairs(stack) do
                    panelOrder[panel] = orderIndex
                end
                reflowCorner(cornerIndex)
            end
            rebalanceOverflow()
        end

        -- A window can grow while it stands still (typing a nickname opens the player information).
        -- If two panels then cover each other, one moves to a free corner; the radar shrinks if there is none.
        local radarScale = Radar.holder and Instance.new("UIScale", Radar.holder)
        local shrunkFor = 0   -- height of the player window when the radar was made smaller
        local RANK = { radar = 1, stats = 2, player = 3, compass = 4, chat = 1.5 }   -- the lowest number gives way
        local function playerHeight()
            local f = PlayerWindow.frame
            return (f and f.Visible) and f.AbsoluteSize.Y or 0
        end
        local function resolveOverlaps()
            if activeDrag or miniDrag or next(panelTweens) then return end
            -- the player window became smaller or was closed: the radar gets its full size back
            if radarScale and radarScale.Scale < 1 and playerHeight() < shrunkFor - 20 then
                radarScale.Scale = 1
                return
            end
            local panels = getPanels()
            for i = 1, #panels do
                for j = i + 1, #panels do
                    local a, b = panels[i], panels[j]
                    local ap, as = screenPos(a.frame), a.frame.AbsoluteSize
                    local bp, bs = screenPos(b.frame), b.frame.AbsoluteSize
                    if ap.X + 2 < bp.X + bs.X and ap.X + as.X > bp.X + 2
                        and ap.Y + 2 < bp.Y + bs.Y and ap.Y + as.Y > bp.Y + 2 then
                        local item = RANK[a.kind] < RANK[b.kind] and a or b
                        local panel = item.frame
                        local oldCorner = panelCorners[panel] or 1
                        for offset = 0, 3 do
                            local candidate = (oldCorner - 1 + offset) % 4 + 1
                            if stackPosition(panel, candidate) then
                                local order = 0
                                for _, value in pairs(panelOrder) do order = math.max(order, value) end
                                panelOrder[panel] = order + 1
                                setPanelCorner(panel, candidate)
                                if candidate ~= oldCorner then reflowCorner(oldCorner) end
                                reflowCorner(candidate)
                                return
                            end
                        end
                        if item.kind == "radar" and radarScale and radarScale.Scale > 0.5 then
                            radarScale.Scale = radarScale.Scale - 0.1   -- one step per check until it fits
                            shrunkFor = playerHeight()
                            return
                        end
                    end
                end
            end
        end

        local activePanelSet = {}
        for _, item in ipairs(getPanels()) do activePanelSet[item.frame] = true end

        local miniMove = UserInputService.InputChanged:Connect(function(input)
            local d = miniDrag
            if not d then return end
            if d.input.UserInputType == Enum.UserInputType.Touch then
                if input ~= d.input then return end
            elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
            local delta = inputPos(input) - d.start
            if delta.Magnitude > 5 then d.moved = true end
            if d.moved and d.mini.Parent then
                local w, h = viewport()
                local size = d.mini.AbsoluteSize
                d.mini.Position = UDim2.fromOffset(math.clamp(d.origin.X + delta.X, 0, math.max(0, w - size.X)),
                    math.clamp(d.origin.Y + delta.Y, 0, math.max(0, h - size.Y)))
            end
        end)
        local miniEnd = UserInputService.InputEnded:Connect(function(input)
            local d = miniDrag
            if not d then return end
            if d.input.UserInputType == Enum.UserInputType.Touch then
                if input ~= d.input then return end
            elseif input.UserInputType ~= d.input.UserInputType then return end
            miniDrag = nil
            if not d.mini.Parent then return end
            if not d.moved then d.restore(); return end
            local w, h = viewport()
            local center = screenPos(d.mini) + d.mini.AbsoluteSize / 2
            local right, bottom = center.X > w / 2, center.Y > h / 2
            local newCorner = (bottom and 3 or 1) + (right and 1 or 0)
            local oldCorner = panelCorners[d.panel] or 1
            local order = 0
            for _, value in pairs(panelOrder) do order = math.max(order, value) end
            panelOrder[d.panel] = order + 1
            setPanelCorner(d.panel, newCorner)
            layoutMiniThumbnails()
            reflowCorner(oldCorner)
            reflowCorner(newCorner)
        end)

        local beginConnection = UserInputService.InputBegan:Connect(function(input)
            if activeDrag then return end -- ignore secondary touches/clicks while dragging
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
            local p = inputPos(input)
            for _, mini in pairs(minimizedPanels) do   -- a press on a tile must not grab the panel under it
                local a, z = screenPos(mini), mini.AbsoluteSize
                if mini.Visible and p.X >= a.X and p.X <= a.X + z.X and p.Y >= a.Y and p.Y <= a.Y + z.Y then return end
            end
            local panels = getPanels()
            -- Prefer the visually topmost panel when panels overlap.
            for i, item in ipairs(panels) do item._panelOrder = i end
            table.sort(panels, function(a, b)
                local aGui, bGui = screenGuiOf(a.frame), screenGuiOf(b.frame)
                local aOrder = aGui and aGui.DisplayOrder or 0
                local bOrder = bGui and bGui.DisplayOrder or 0
                if aOrder ~= bOrder then return aOrder < bOrder end
                if a.frame.ZIndex ~= b.frame.ZIndex then
                    return a.frame.ZIndex < b.frame.ZIndex
                end
                return a._panelOrder < b._panelOrder
            end)
            for i = #panels, 1, -1 do
                local item = panels[i]
                local frame = item.frame
                local a, z = screenPos(frame), frame.AbsoluteSize
                if p.X >= a.X and p.X <= a.X+z.X and p.Y >= a.Y and p.Y <= a.Y+z.Y
                    and not isInteractiveAt(frame, p.X, p.Y, item.kind) then
                    local x, y = a.X, a.Y
                    stopPanelTween(frame)
                    local ownerGui = screenGuiOf(frame)
                    activeDrag = { frame=frame, kind=item.kind, inputType=input.UserInputType, inputObject=input,
                        start=Vector2.new(p.X,p.Y), origin=Vector2.new(x,y),
                        originalCorner=panelCorners[frame],
                        originalZIndex=frame.ZIndex, ownerGui=ownerGui,
                        originalDisplayOrder=ownerGui and ownerGui.DisplayOrder or nil }
                    setPixelPosition(frame, x, y)
                    -- Lift the whole ScreenGui, not just its root Frame, so its
                    -- descendants remain visible while crossing other overlays.
                    if ownerGui then pcall(function() ownerGui.DisplayOrder = 2147483646 end) end
                    pcall(function() frame.ZIndex = 500 end)
                    break
                end
            end
        end)

        local moveConnection = UserInputService.InputChanged:Connect(function(input)
            if not activeDrag then return end
            local isMove = input.UserInputType == Enum.UserInputType.MouseMovement
            if activeDrag.inputType == Enum.UserInputType.Touch then
                isMove = input == activeDrag.inputObject
            end
            if not isMove then return end
            local delta = Vector2.new(inputPos(input).X, inputPos(input).Y) - activeDrag.start
            if delta.Magnitude > 5 then
                activeDrag.didMove = true
            end
            local f = activeDrag.frame
            local width, height = viewport()
            local origin = guiOrigin(f)
            local size = f.AbsoluteSize
            local x = math.clamp(activeDrag.origin.X+delta.X, 0, math.max(0, width-size.X))
            local safeTop = origin.Y
            local safeBottom = math.max(safeTop, height-size.Y)
            local y = math.clamp(activeDrag.origin.Y+delta.Y, safeTop, safeBottom)
            -- Yellow animated ghost shows the exact corner-stack slot before release.
            setPixelPosition(f, x, y)
            updatePreview(f, x, y)
        end)

        local endConnection = UserInputService.InputEnded:Connect(function(input)
            if not activeDrag then return end
            local matching
            if activeDrag.inputType == Enum.UserInputType.Touch then
                matching = input == activeDrag.inputObject
            else
                matching = input.UserInputType == activeDrag.inputType
            end
            if not matching then return end
            local drag = activeDrag
            activeDrag = nil
            if drag.kind == "radar" and drag.didMove then
                Radar.lastDragAt = os.clock()
            end
            local f = drag.frame
            if f and f.Parent then
                if not drag.didMove then
                    -- A tap/click on a panel replaces the old '-' button.
                    -- Suppress the radar's legacy range-cycle click for this gesture.
                    if drag.kind == "radar" then Radar.lastDragAt = os.clock() end
                    pcall(function() f.ZIndex = drag.originalZIndex end)
                    if drag.ownerGui and drag.originalDisplayOrder ~= nil then
                        pcall(function() drag.ownerGui.DisplayOrder = drag.originalDisplayOrder end)
                    end
                    preview.Visible = false
                    minimizePanel(f)
                    return
                end
                local committed = commitToStack(f, screenPos(f).X, screenPos(f).Y, drag.origin)
                if committed and drag.originalCorner and panelCorners[f] ~= drag.originalCorner then
                    reflowCorner(drag.originalCorner)
                end
                if committed then rebalanceOverflow() end
                pcall(function() f.ZIndex = drag.originalZIndex end)
                if drag.ownerGui and drag.originalDisplayOrder ~= nil then
                    pcall(function() drag.ownerGui.DisplayOrder = drag.originalDisplayOrder end)
                end
            else
                preview.Visible = false
            end
        end)

        -- If Roblox releases focus while dragging, restore the panel instead of
        -- leaving it detached from the four-corner docking system.
        local focusConnection = UserInputService.WindowFocusReleased:Connect(function()
            local drag = activeDrag
            if not drag then return end
            activeDrag = nil
            local f = drag.frame
            if f and f.Parent then
                stopPanelTween(f)
                setPixelPosition(f, drag.origin.X, drag.origin.Y)
                pcall(function() f.ZIndex = drag.originalZIndex end)
                if drag.ownerGui and drag.originalDisplayOrder ~= nil then
                    pcall(function() drag.ownerGui.DisplayOrder = drag.originalDisplayOrder end)
                end
            end
            preview.Visible = false
        end)

        -- Keep stacked panels inside the screen when the viewport changes.
        local miniStatusElapsed = 0
        local miniStatusConnection = RunService.RenderStepped:Connect(function(dt)
            -- Hard safety clamp for the separate Stats ScreenGui. Its size can
            -- change after expanding the player drawer or changing visible
            -- metrics, and its own IgnoreGuiInset coordinate space differs
            -- from the main menu's. Reflow alone may therefore leave its
            -- bottom edge outside the actual viewport.
            local statsFrame = StatsWindow.frame
            if statsFrame and statsFrame.Parent and StatsWindow.gui
                and StatsWindow.gui.Enabled and not activeDrag
                and not panelTweens[statsFrame] then
                local view = Vector2.new(viewport())
                local size = statsFrame.AbsoluteSize
                local pos = screenPos(statsFrame)
                local safeX = math.clamp(pos.X, 0, math.max(0, view.X - size.X))
                local safeY = math.clamp(pos.Y, 0, math.max(0, view.Y - size.Y))
                if math.abs(safeX - pos.X) > 1 or math.abs(safeY - pos.Y) > 1 then
                    setPixelPosition(statsFrame, safeX, safeY)
                end
            end

            miniStatusElapsed = miniStatusElapsed + dt
            if miniStatusElapsed < 0.5 then return end
            miniStatusElapsed = 0
            for frame, mini in pairs(minimizedPanels) do
                if not frame or not frame.Parent or not mini or not mini.Parent then
                    if mini and mini.Parent then mini:Destroy() end
                    minimizedPanels[frame] = nil
                else
                    local label = mini:FindFirstChild("LiveStatus")
                    if label then label.Text = miniStatus(frame) end
                end
            end
        end)

        local lastW,lastH = viewport()
        local resizeElapsed = 0
        local sizeConnection = RunService.RenderStepped:Connect(function(dt)
            resizeElapsed = resizeElapsed + dt
            if resizeElapsed < 0.25 then return end
            resizeElapsed = 0
            if ChatWindow.resizing then return end
            local w,h = viewport()
            local viewportChanged = w ~= lastW or h ~= lastH
            if viewportChanged then lastW,lastH = w,h end
            -- Settings presets can move a panel without going through the drag
            -- manager. Detect that external move and re-dock it into the chosen
            -- corner instead of leaving it outside the four-stack layout.
            local changedCorners = {}
            local currentPanelSet = {}
            for _, item in ipairs(getPanels()) do
                local f = item.frame
                local pos = screenPos(f)
                currentPanelSet[f] = true
                if f == Compass.holder then
                    panelCorners[f] = Compass.cornerIndex or 2
                elseif not panelCorners[f] then
                    panelCorners[f] = (item.corner and item.corner >= 1 and item.corner <= 4)
                        and item.corner or nearestCornerIndex(f, pos.X, pos.Y)
                end

                -- Register a panel every time it becomes visible. A stale
                -- cached position from before it was hidden must not suppress
                -- insertion into the active stack.
                if not activePanelSet[f] then
                    local newCorner = (f == Compass.holder) and (Compass.cornerIndex or 2)
                        or ((item.corner and item.corner >= 1 and item.corner <= 4) and item.corner or panelCorners[f])
                    panelCorners[f] = newCorner
                    if f ~= Compass.holder then
                        local appendOrder = 1
                        for _, other in ipairs(cornerPanels(newCorner, f)) do
                            appendOrder = math.max(appendOrder, (panelOrder[other] or 0) + 1)
                        end
                        panelOrder[f] = appendOrder
                        changedCorners[newCorner] = true
                    end
                    positions[f] = Vector2.new(pos.X, pos.Y)
                    local size = f.AbsoluteSize
                    panelSizes[f] = Vector2.new(size.X, size.Y)
                elseif not activeDrag and not panelTweens[f] then
                    local size = f.AbsoluteSize
                    local cachedSize = panelSizes[f]
                    if not cachedSize or math.abs(size.X-cachedSize.X) > 1 or math.abs(size.Y-cachedSize.Y) > 1 then
                        panelSizes[f] = Vector2.new(size.X, size.Y)
                        local sizeCorner = panelCorners[f]
                        if sizeCorner then changedCorners[sizeCorner] = true end
                    end
                    local cached = positions[f]
                    if f == Compass.holder then
                        -- Compass stays centered; its two allowed dock positions are handled above.
                        positions[f] = Vector2.new(pos.X, pos.Y)
                    elseif cached and (math.abs(pos.X-cached.X) > 4 or math.abs(pos.Y-cached.Y) > 4) then
                        local oldCorner = panelCorners[f]
                        local newCorner = (item.corner and item.corner >= 1 and item.corner <= 4)
                            and item.corner or nearestCornerIndex(f, pos.X, pos.Y)
                        panelCorners[f] = newCorner
                        local appendOrder = 1
                        for _, other in ipairs(cornerPanels(newCorner, f)) do
                            appendOrder = math.max(appendOrder, (panelOrder[other] or 0) + 1)
                        end
                        panelOrder[f] = appendOrder
                        positions[f] = Vector2.new(pos.X, pos.Y)
                        if oldCorner then changedCorners[oldCorner] = true end
                        changedCorners[newCorner] = true
                    end
                end
            end
            -- When a panel is hidden/disabled, remove it from the active
            -- layout and close the gap it left in its former corner.
            for f in pairs(activePanelSet) do
                if not currentPanelSet[f] then
                    local oldCorner = panelCorners[f]
                    if oldCorner then changedCorners[oldCorner] = true end
                    stopPanelTween(f)
                    positions[f] = nil
                    panelSizes[f] = nil
                    -- Keep the last logical order while minimized so multiple
                    -- thumbnails remain in a deterministic stack order.
                    if not minimizedPanels[f] then panelOrder[f] = nil end
                end
            end
            activePanelSet = currentPanelSet
            if viewportChanged then
                for cornerIndex = 1, 4 do changedCorners[cornerIndex] = true end
            end
            layoutMiniThumbnails()
            if changedCorners[1] or changedCorners[2] then   -- the corner with the stats bar goes first
                local first = (StatsWindow.frame and panelCorners[StatsWindow.frame] == 2) and 2 or 1
                reflowCorner(first)
                reflowCorner(3 - first)
                changedCorners[1], changedCorners[2] = nil, nil
            end
            for cornerIndex = 1, 4 do
                if changedCorners[cornerIndex] then reflowCorner(cornerIndex) end
            end
            rebalanceOverflow()
            layoutMiniThumbnails()
            resolveOverlaps()
        end)

        -- after the chat was stretched: keep its place in the stack and move the neighbours
        ChatWindow.onResized = function()
            local f = ChatWindow.frame
            if not f or not panelCorners[f] then return end
            positions[f] = screenPos(f)
            reflowCorner(panelCorners[f])
            rebalanceOverflow()
        end
        -- Seed the position cache from the current stacked positions.
        for _, item in ipairs(getPanels()) do
            local f = item.frame
            positions[f] = Vector2.new(screenPos(f).X,screenPos(f).Y)
            local size = f.AbsoluteSize
            panelSizes[f] = Vector2.new(size.X, size.Y)
            if not panelCorners[f] then
                panelCorners[f] = nearestCornerIndex(f, screenPos(f).X, screenPos(f).Y)
            end
        end
        -- switching a panel on or off in Settings removes its minimized tile
        for _, panel in ipairs({ Radar, Compass, StatsWindow, PlayerWindow, ChatWindow }) do
            local original = panel.setVisible
            if original then
                panel.setVisible = function(on)
                    local f = panel.holder or panel.frame
                    local mini = f and minimizedPanels[f]
                    if mini then
                        mini:Destroy()
                        minimizedPanels[f] = nil
                        f.Visible = true
                        layoutMiniThumbnails()
                    end
                    original(on)
                end
            end
        end
        local cleaned = false
        local function cleanupDock()
            if cleaned then return end
            cleaned = true
            miniMove:Disconnect()
            miniEnd:Disconnect()
            miniDrag = nil
            if radarScale then radarScale:Destroy() end
            beginConnection:Disconnect()
            moveConnection:Disconnect()
            endConnection:Disconnect()
            focusConnection:Disconnect()
            sizeConnection:Disconnect()
            miniStatusConnection:Disconnect()
            if activeDrag and activeDrag.frame and activeDrag.frame.Parent then
                pcall(function() activeDrag.frame.ZIndex = activeDrag.originalZIndex end)
                if activeDrag.ownerGui and activeDrag.originalDisplayOrder ~= nil then
                    pcall(function() activeDrag.ownerGui.DisplayOrder = activeDrag.originalDisplayOrder end)
                end
            end
            activeDrag = nil
            for panel, tween in pairs(panelTweens) do
                pcall(function() tween:Cancel() end)
                panelTweens[panel] = nil
            end
            table.clear(panelOrder)
            table.clear(panelCorners)
            table.clear(positions)
            table.clear(panelSizes)
            for _, mini in pairs(minimizedPanels) do if mini and mini.Parent then mini:Destroy() end end
            table.clear(minimizedPanels)
            for _, button in pairs(miniButtons) do if button and button.Parent then button:Destroy() end end
            table.clear(miniButtons)
            previewTween:Cancel()
            previewGui:Destroy()
        end
        ctx.addCleanup(cleanupDock)
        screen.Destroying:Connect(cleanupDock)   -- "x" / Delete: the tiles and connections go with the menu
    end


    -- ── What the fifth module gets (together with everything the third module put into ctx) ──
    ctx.Radar, ctx.Compass = Radar, Compass
    ctx.StatsWindow, ctx.PlayerWindow = StatsWindow, PlayerWindow
    ctx.Overlay = OVERLAY                        -- parent for your own ScreenGuis (above the game)
    ctx.Tabs = { Main = Main, Misc = Misc }      -- ctx.Tabs.Main:AddSideTab("...")
end

-- ── Entry point for the fifth module ───────────────────────────────────
local Fourth = {}
function Fourth.start(buildFifth)
    Third.start(function(ctx)   -- runs now and again after every factory reset
        buildFourth(ctx)
        if buildFifth then
            local ok, problem = pcall(buildFifth, ctx)
            if not ok then warn("[Dyser] The fifth module could not be built: " .. tostring(problem)) end
        end
    end)
end
return Fourth
