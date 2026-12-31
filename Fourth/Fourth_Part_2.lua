                local player = userId and Players:GetPlayerByUserId(userId)
                if player and player.Team then
                    return player.Team.TeamColor.Color
                end
                -- Stable Roblox-like name colors for players without a team.
                local palette = {
                    Color3.fromRGB(255, 105, 97),
                    Color3.fromRGB(255, 170, 64),
                    Color3.fromRGB(255, 218, 90),
                    Color3.fromRGB(105, 210, 125),
                    Color3.fromRGB(75, 190, 190),
                    Color3.fromRGB(100, 165, 255),
                    Color3.fromRGB(175, 130, 255),
                    Color3.fromRGB(255, 130, 205),
                }
                local index = (math.abs(tonumber(userId) or 0) % #palette) + 1
                return palette[index]
            end

            local function colorToHex(color)
                return string.format("#%02X%02X%02X",
                    math.floor(color.R * 255 + 0.5),
                    math.floor(color.G * 255 + 0.5),
                    math.floor(color.B * 255 + 0.5))
            end

            local function addMessage(name, message, isSystem, channelName, userId, timestamp)
                if type(message) ~= "string" or message == "" then return end
                history[#history + 1] = {
                    name = tostring(name or "System"):sub(1, 40),
                    text = message:sub(1, 400),
                    system = isSystem == true,
                    channel = tostring(channelName or "GLOBAL"):upper():sub(1, 14),
                    userId = tonumber(userId),
                    time = formatChatTime(timestamp),
                }
                if enabled then redraw() end
            end

            local function channelCategory(channelName)
                local value = string.upper(tostring(channelName or ""))
                if value:find("TEAM", 1, true) then return "Team" end
                if value:find("WHISPER", 1, true) or value:find("PRIVATE", 1, true) then return "Whisper" end
                return "Here"
            end

            redraw = function()
                local wasAtBottom = list.CanvasPosition.Y >= math.max(0, list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y - 24)
                for _, child in ipairs(list:GetChildren()) do
                    if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
                end
                local shown = 0
                for _, entry in ipairs(history) do
                    local category = channelCategory(entry.channel)
                    if selectedMode == "Here" or category == selectedMode then
                        shown = shown + 1
                        local row = Instance.new("Frame")
                        row.Name = "ChatMessageRow"
                        row.LayoutOrder = shown
                        row.BackgroundColor3 = Color3.fromRGB(17, 22, 29)
                        row.BackgroundTransparency = 0.18
                        row.BorderSizePixel = 0
                        row.Size = UDim2.new(1, -4, 0, 0)
                        row.AutomaticSize = Enum.AutomaticSize.Y
                        row.ZIndex = 802
                        row.Parent = list
                        local rowCorner = Instance.new("UICorner", row)
                        rowCorner.CornerRadius = UDim.new(0, 4)
                        local rowStroke = Instance.new("UIStroke", row)
                        rowStroke.Color = COLORS.accent
                        rowStroke.Thickness = 0.7
                        rowStroke.Transparency = 0.82

                        local copy = Instance.new("TextButton")
                        copy.Name = "CopyMessage"
                        copy.AnchorPoint = Vector2.new(1, 0)
                        copy.Position = UDim2.new(1, -4, 0, 4)
                        copy.Size = UDim2.fromOffset(42, 19)
                        copy.BackgroundColor3 = Color3.fromRGB(28, 38, 45)
                        copy.BorderSizePixel = 0
                        copy.Font = Enum.Font.GothamBold
                        copy.Text = "COPY"
                        copy.TextSize = 8
                        copy.TextColor3 = COLORS.accent
                        copy.ZIndex = 804
                        copy.Parent = row
                        local copyCorner = Instance.new("UICorner", copy)
                        copyCorner.CornerRadius = UDim.new(0, 3)

                        local more = Instance.new("TextButton")
                        more.Name = "MessageOptions"
                        more.AnchorPoint = Vector2.new(1, 0)
                        more.Position = UDim2.new(1, -49, 0, 4)
                        more.Size = UDim2.fromOffset(19, 19)
                        more.BackgroundColor3 = Color3.fromRGB(28, 38, 45)
                        more.BorderSizePixel = 0
                        more.Font = Enum.Font.GothamBold
                        more.Text = "..."
                        more.TextSize = 12
                        more.TextColor3 = COLORS.text
                        more.ZIndex = 804
                        more.Parent = row
                        local moreCorner = Instance.new("UICorner", more)
                        moreCorner.CornerRadius = UDim.new(0, 3)
                        more.MouseButton1Click:Connect(function()
                            local target = entry.userId and Players:GetPlayerByUserId(entry.userId)
                            if not target or target == Players.LocalPlayer then
                                addMessage("CHAT", "Reporting is available only for another player's message.", true, "INFO")
                                return
                            end
                            local GuiService = game:GetService("GuiService")
                            local opened = false
                            local ok = pcall(function()
                                GuiService:OpenReportAbuseMenu(target)
                                opened = true
                            end)
                            if not ok or not opened then
                                addMessage("CHAT", "Roblox report menu is unavailable in this experience/client.", true, "INFO")
                            end
                        end)

                        local line = Instance.new("TextLabel")
                        line.Name = "MessageText"
                        line.BackgroundTransparency = 1
                        line.Position = UDim2.fromOffset(6, 4)
                        line.Size = UDim2.new(1, -82, 0, 0)
                        line.AutomaticSize = Enum.AutomaticSize.Y
                        line.Font = Enum.Font.Gotham
                        line.TextSize = 10
                        line.TextWrapped = true
                        line.TextXAlignment = Enum.TextXAlignment.Left
                        line.TextYAlignment = Enum.TextYAlignment.Top
                        line.TextColor3 = entry.system and COLORS.muted or COLORS.text
                        line.RichText = true
                        local safeChannel = escapeRichText(entry.channel)
                        local safeName = escapeRichText(entry.name)
                        local safeText = escapeRichText(entry.text)
                        local safeTime = escapeRichText(entry.time or "--:--")
                        local nameColor = entry.system and COLORS.muted or getChatNameColor(entry.userId)
                        local nameHex = colorToHex(nameColor)
                        line.Text = '<font color="#82909B">[' .. safeTime .. '] [' .. safeChannel .. ']</font> '
                            .. '<font color="' .. nameHex .. '"><b>' .. safeName .. '</b></font>: ' .. safeText
                        line.ZIndex = 803
                        line.Parent = row
                        row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
                            if line.Parent then row.Size = UDim2.new(1, -4, 0, math.max(27, line.AbsoluteSize.Y + 8)) end
                        end)
                        task.defer(function()
                            if row.Parent and line.Parent then
                                row.Size = UDim2.new(1, -4, 0, math.max(27, line.AbsoluteSize.Y + 8))
                            end
                        end)
                        copy.MouseButton1Click:Connect(function()
                            local copyText = "[" .. (entry.time or "--:--") .. "] [" .. entry.channel .. "] " .. entry.name .. ": " .. entry.text
                            local copied = false
                            pcall(function()
                                if type(setclipboard) == "function" then setclipboard(copyText); copied = true end
                            end)
                            if copied then
                                copy.Text = "COPIED"
                                task.delay(1, function() if copy.Parent then copy.Text = "COPY" end end)
                            else
                                copy.Text = "N/A"
                                task.delay(1, function() if copy.Parent then copy.Text = "COPY" end end)
                            end
                        end)
                    end
                end
                task.defer(function()
                    if list.Parent and wasAtBottom then
                        list.CanvasPosition = Vector2.new(0, math.max(0, layout.AbsoluteContentSize.Y - list.AbsoluteWindowSize.Y))
                    end
                end)
            end

            local function setMode()
                for name, button in pairs(tabButtons) do
                    local active = name == selectedMode
                    button.BackgroundColor3 = active and COLORS.accent or Color3.fromRGB(22, 29, 36)
                    button.TextColor3 = active and Color3.fromRGB(8, 13, 10) or COLORS.muted
                end
                targetInput.Visible = selectedMode == "Whisper"
                header.Text = selectedMode == "Whisper" and "  DYSERREALM  /  WHISPER" or "  DYSERREALM  /  " .. string.upper(selectedMode) .. " CHAT"
                redraw()
            end
            for name, button in pairs(tabButtons) do
                button.MouseButton1Click:Connect(function() selectedMode = name; setMode() end)
            end

            setMode()

            local function getChannel()
                local channels = TextChatService:FindFirstChild("TextChannels")
                if not channels then return nil, "TextChannels is unavailable." end
                if selectedMode == "Here" then
                    return channels:FindFirstChild("RBXGeneral"), "Server chat is unavailable."
                elseif selectedMode == "Team" then
                    return channels:FindFirstChild("RBXTeam"), "Team chat is unavailable."
                else
                    local username = targetInput.Text:match("^%s*(.-)%s*$")
                    if username == "" then return nil, "Enter your friend's Roblox username first." end
                    local ok, userId = pcall(function() return Players:GetUserIdFromNameAsync(username) end)
                    if not ok or not userId then return nil, "Could not find that username." end
                    local whisper = channels:FindFirstChild("RBXWhisper:" .. tostring(userId))
                    if not whisper then return nil, "Whisper channel is not available in this experience." end
                    return whisper, nil
                end
            end

            local function sendMessage()
                if busy then return end
                local text = input.Text:match("^%s*(.-)%s*$")
                if text == "" then return end
                local channel, reason = getChannel()
                if not channel or not channel:IsA("TextChannel") then
                    addMessage("CHAT", reason or "Selected channel is unavailable.", true, selectedMode)
                    return
                end
                busy = true
                send.Text = "..."
                local ok, err = pcall(function() channel:SendAsync(text) end)
                busy = false
                send.Text = "SEND"
                if ok then
                    input.Text = ""
                else
                    addMessage("CHAT", "Message could not be sent: " .. tostring(err), true, selectedMode)
                end
            end
            send.MouseButton1Click:Connect(sendMessage)
            input.FocusLost:Connect(function(enterPressed)
                if enterPressed then sendMessage() end
            end)

            local messageConnection
            pcall(function()
                messageConnection = TextChatService.MessageReceived:Connect(function(message)
                    if not message then return end
                    local source = message.TextSource
                    local player = source and Players:GetPlayerByUserId(source.UserId)
                    local name = player and (player.DisplayName ~= player.Name and (player.DisplayName .. " ( @" .. player.Name .. " )") or player.Name) or "System"
                    local channelName = "GLOBAL"
                    pcall(function()
                        if message.TextChannel then
                            local raw = message.TextChannel.Name
                            if raw == "RBXGeneral" then channelName = "HERE"
                            elseif raw == "RBXTeam" then channelName = "TEAM"
                            elseif raw:find("Whisper", 1, true) then channelName = "WHISPER"
                            else channelName = raw:gsub("^RBX", "") end
                        end
                    end)
                    addMessage(name, message.Text, source == nil, channelName, source and source.UserId or nil, message.Timestamp)
                end)
            end)

            -- ── Window behaviour: menu colors and stretching the height ──
            -- Moving, stacking, the yellow preview and the small tile are done by the docking system further down,
            -- the same way as for the radar, stats and player windows.
            -- (in its own function so it does not use up the local registers of the block above)
            local positionPanel, placeInCorner, syncVisible, stopWindow
            ;(function()
                local RunService = game:GetService("RunService")
                local MARGIN, MIN_H, HEAD = 8, 220, 28
                local chatHeight = 260
                local resize, lastLook = nil, nil
                local connections = {}
                local function connect(signal, fn) table.insert(connections, signal:Connect(fn)) end

                local function viewport()
                    local v = chatGui.AbsoluteSize
                    return (v.X > 0 and v.Y > 0) and v or Vector2.new(1280, 720)
                end
                local function width() return math.min(350, viewport().X - 16) end
                local function height() return math.clamp(chatHeight, MIN_H, math.max(MIN_H, viewport().Y - 2 * MARGIN)) end
                positionPanel = function()   -- the size only: where the window stands is up to the docking system
                    if panel.Parent then panel.Size = UDim2.fromOffset(width(), minimized and HEAD or height()) end
                end
                placeInCorner = function()   -- Settings > Chat Panel Position; the docking system then stacks it there
                    positionPanel()
                    local i = ChatWindow.cornerIndex
                    local x, y = (i == 1 or i == 3) and 0 or 1, (i <= 2) and 0 or 1
                    panel.AnchorPoint = Vector2.new(x, y)
                    panel.Position = UDim2.new(x, x == 0 and MARGIN or -MARGIN, y, y == 0 and MARGIN or -MARGIN)
                end

                -- ── grips: the top edge stretches the window up, the bottom edge stretches it down ──
                local function makeGrip(name, atTop)
                    local grip = Instance.new("TextButton")
                    grip.Name = name
                    grip.Text = ""
                    grip.AutoButtonColor = false
                    grip.BackgroundTransparency = 1
                    grip.AnchorPoint = Vector2.new(0.5, 0.5)
                    grip.Position = UDim2.new(0.5, 0, atTop and 0 or 1, 0)
                    grip.Size = UDim2.new(1, -40, 0, 10)
                    grip.ZIndex = 830
                    grip.Parent = panel
                    local mark = Instance.new("Frame", grip)
                    mark.Name = "Mark"
                    mark.AnchorPoint = Vector2.new(0.5, 0.5)
                    mark.Position = UDim2.fromScale(0.5, 0.5)
                    mark.Size = UDim2.fromOffset(46, 4)
                    mark.BorderSizePixel = 0
                    mark.ZIndex = 831
                    Instance.new("UICorner", mark).CornerRadius = UDim.new(1, 0)
                    connect(grip.InputBegan, function(i)
                        if minimized or resize then return end
                        if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
                        local at = panel.AbsolutePosition - chatGui.AbsolutePosition
                        resize = { input = i, start = i.Position.Y, h = height(), top = at.Y, atTop = atTop }
                        ChatWindow.resizing = true   -- the docking system waits until the edge is released
                        panel.AnchorPoint = Vector2.new(0, 0)
                        panel.Position = UDim2.fromOffset(at.X, at.Y)
                    end)
                    return mark, grip
                end
                local topMark, topGrip = makeGrip("GripTop", true)
                local bottomMark, bottomGrip = makeGrip("GripBottom", false)
                ChatWindow.grips = { topGrip, bottomGrip }

                connect(UserInputService.InputChanged, function(i)
                    if not resize or (i.UserInputType ~= Enum.UserInputType.MouseMovement and i ~= resize.input) then return end
                    local dy, v = i.Position.Y - resize.start, viewport()
                    if resize.atTop then   -- the bottom edge stays where it is
                        local bottom = resize.top + resize.h
                        chatHeight = math.clamp(resize.h - dy, MIN_H, math.max(MIN_H, bottom - MARGIN))
                        panel.Position = UDim2.fromOffset(panel.Position.X.Offset, bottom - chatHeight)
                    else
                        chatHeight = math.clamp(resize.h + dy, MIN_H, math.max(MIN_H, v.Y - resize.top - MARGIN))
                    end
                    panel.Size = UDim2.fromOffset(width(), chatHeight)
                end)
                local function stopResize()
                    if not resize then return end
                    resize = nil
                    ChatWindow.resizing = false
                    if ChatWindow.onResized then ChatWindow.onResized() end
                end
                connect(UserInputService.InputEnded, function(i)
                    if resize and (i.UserInputType == Enum.UserInputType.MouseButton1 or i == resize.input) then stopResize() end
                end)
                connect(UserInputService.WindowFocusReleased, stopResize)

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
