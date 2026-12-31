-- ===================== RIGHT PANEL =====================
local rightPane=Instance.new("Frame",contentZone)
rightPane.Name="RightPane"; rightPane.Position=UDim2.fromOffset(Nav.leftW+1,0)
rightPane.Size=UDim2.new(1,-(Nav.leftW+1),1,0); rightPane.BorderSizePixel=0; rightPane.ClipsDescendants=true
Track.WindowBG(rightPane)
RS.pane = rightPane

local rightTop=Instance.new("Frame",rightPane)
rightTop.Size=UDim2.new(1,0,0,54); rightTop.BorderSizePixel=0
Track.WindowBG(rightTop)

local rTabCont=Instance.new("ScrollingFrame",rightTop)
rTabCont.Position=UDim2.fromOffset(5,3); rTabCont.Size=UDim2.new(1,-35,0,24); rTabCont.BackgroundTransparency=1
rTabCont.BorderSizePixel=0
rTabCont.ScrollingDirection=Enum.ScrollingDirection.X
rTabCont.ScrollBarThickness=3
Track.Scrollbar(rTabCont)
rTabCont.CanvasSize=UDim2.new(0,0,0,0)
rTabCont.AutomaticCanvasSize=Enum.AutomaticSize.X
local rTabLL=Instance.new("UIListLayout",rTabCont)
rTabLL.FillDirection=Enum.FillDirection.Horizontal; rTabLL.Padding=UDim.new(0,4); rTabLL.SortOrder=Enum.SortOrder.LayoutOrder


-- Creates one right-hand tab: its button in the tab bar and its page. Used for the built-in tabs below and by
-- Window:AddRightTab() for tabs added from the second module.
--   order  = position in the tab bar (Info 10, Settings 20, History 30, Themes 40, Cursor 50)
--   select = open the tab right away (the very first tab that is created is always opened)
-- Returns the page (a ScrollingFrame).
Nav.createRightTab = function(name, order, select)
    local btn=label(rTabCont,"TextButton",{Size=UDim2.fromOffset(50,24),BackgroundTransparency=0,
        BackgroundColor3=Color3.fromRGB(8,8,9),Text="",
        TextSize=10,Font=FONTS.bold,AutoButtonColor=false})
    btn.LayoutOrder = order or ((#Nav.rightTabBtns + 1) * 10)
    corner(btn,3); stroke(btn,COLORS.lineLight,1,.25); bubble(btn,6,true)
    local lbl4=label(btn,"TextLabel",{Size=UDim2.new(1,0,1,0),Text=name,TextSize=10,Font=FONTS.bold,
        TextXAlignment=Enum.TextXAlignment.Center,TextColor3=COLORS.text,
        Category="TopTabs"})
    lbl4.ZIndex=10

    bindCursorHover(btn)
    btn.MouseEnter:Connect(function()
        if btn ~= Nav.selectedRight then
            TweenService:Create(btn,TweenInfo.new(.15),{BackgroundColor3=Color3.fromRGB(22,22,24)}):Play()
            TweenService:Create(lbl4,TweenInfo.new(.15),{TextColor3=COLORS.white}):Play()
        end
    end)
    btn.MouseLeave:Connect(function()
        if btn ~= Nav.selectedRight then
            TweenService:Create(btn,TweenInfo.new(.15),{BackgroundColor3=Color3.fromRGB(8,8,9)}):Play()
            TweenService:Create(lbl4,TweenInfo.new(.15),{TextColor3=COLORS.text}):Play()
        end
    end)

    table.insert(Nav.rightTabBtns,{button=btn,label=lbl4,name=name})

    local pg=Instance.new("ScrollingFrame",rightPane)
    pg.Name=name.."Page"; pg.Position=UDim2.fromOffset(0,54); pg.Size=UDim2.new(1,0,1,-54)
    pg.BorderSizePixel=0
    Track.WindowBG(pg)
    pg.ScrollBarThickness=3; Track.Scrollbar(pg)
    pg.CanvasSize=UDim2.fromOffset(0,0); pg.AutomaticCanvasSize=Enum.AutomaticSize.Y; pg.Visible=false
    pad(pg,8,8,8)
    local pgLL=Instance.new("UIListLayout",pg); pgLL.SortOrder=Enum.SortOrder.LayoutOrder; pgLL.Padding=UDim.new(0,RS.f(4))
    Nav.rightTabPgs[name]=pg

    btn.MouseButton1Click:Connect(function() playsfx("click"); selectRight(btn,name,pg) end)
    if select or not Nav.selectedRight then selectRight(btn,name,pg) end
    return pg
end
for _,name in ipairs(RIGHT_TABS) do Nav.createRightTab(name, ({ Themes = 40 })[name]) end   -- position in the tab bar

-- ===================== TOOLTIP + SETTINGS =====================
local tt = {frame = Instance.new("Frame", screenGui)}
tt.frame.Size = UDim2.fromOffset(10,22); tt.frame.BackgroundColor3 = Color3.fromRGB(10,10,14)
tt.frame.BackgroundTransparency = 0; tt.frame.BorderSizePixel = 0
tt.frame.ZIndex = 8888; tt.frame.Visible = false; tt.frame.Active = false
corner(tt.frame, 4)
tt.str = Instance.new("UIStroke", tt.frame)
tt.str.Color = COLORS.accent; tt.str.Thickness = 1; tt.str.Transparency = .35
table.insert(Acc.strokes, tt.str)
tt.lbl = Instance.new("TextLabel", tt.frame)
tt.lbl.Size = UDim2.new(1,-8,1,0); tt.lbl.Position = UDim2.fromOffset(4,0)
tt.lbl.BackgroundTransparency = 1; tt.lbl.TextSize = 10; tt.lbl.Font = Enum.Font.Code
tt.lbl.TextColor3 = COLORS.text; tt.lbl.TextXAlignment = Enum.TextXAlignment.Center
tt.lbl.ZIndex = 8889

tt.delay = nil
local function hideTT()
    if tt.delay then task.cancel(tt.delay); tt.delay = nil end
    tt.frame.Visible = false
end
local function addTT(inst, txt)
    if not inst or not txt or txt == "" then return end
    inst.MouseEnter:Connect(function()
        hideTT()
        tt.delay = task.delay(0.6, function()
            local ok,mp = pcall(function() return UserInputService:GetMouseLocation() end)
            if not ok or not inst.Parent then return end
            tt.lbl.Text = txt
            local w = math.clamp(#txt * 6 + 20, 60, 200)
            tt.frame.Size = UDim2.fromOffset(w, 22)
            tt.frame.Position = UDim2.fromOffset(mp.X - w/2, mp.Y - 34)
            tt.frame.Visible = true
            tt.delay = nil
        end)
    end)
    inst.MouseLeave:Connect(hideTT)
    pcall(function() inst.MouseButton1Down:Connect(hideTT) end)
end

-- ===================== ACTION HISTORY (data only) =====================
-- Every recorded action goes into Nav.historyLog. The History TAB itself is built by the second module
-- (Window:AddRightTab) and draws the entries through Nav.historySink; the log is replayed to it when it connects,
-- so nothing is lost if that module loads a moment later.
Nav.historyLog = {}    -- oldest first: { text = string, color = Color3, revert = function or nil, time = "HH:MM:SS" }
Nav.historySink = nil  -- set with Dyser:SetHistorySink(fn)
addHistoryEntry = function(txt, col, revertFn)
    local entry = { text = txt, color = col, revert = revertFn, time = os.date and os.date("%H:%M:%S") or "" }
    table.insert(Nav.historyLog, entry)
    if #Nav.historyLog > 300 then table.remove(Nav.historyLog, 1) end   -- keep memory bounded
    if Nav.historySink then pcall(Nav.historySink, entry) end
end

local genCollapsed=false
genArrow.MouseButton1Click:Connect(function() playsfx("click"); genCollapsed=not genCollapsed; genArrow.Text=genCollapsed and ">" or "^"; if activeLeftPane then activeLeftPane.Visible=not genCollapsed end; leftDivLine.Visible=not genCollapsed end)
local prevCollapsed=false
prevArrow.MouseButton1Click:Connect(function() playsfx("click"); prevCollapsed=not prevCollapsed; prevArrow.Text=prevCollapsed and ">" or "^"; rightPane.Visible=not prevCollapsed end)

-- ===================== ROW BUILDER =====================
local function rowLine(p)
    local l=Instance.new("Frame",p); l.AnchorPoint=Vector2.new(0,1); l.Position=UDim2.new(0,0,1,0); l.Size=UDim2.new(1,0,0,1); l.BackgroundColor3=Color3.fromRGB(28,28,30); l.BorderSizePixel=0
end

local function makeRow(h)
    local r=Instance.new("Frame",settingsPage)
    r.Size=UDim2.new(1,0,0,RS.n(h or 28)); Track.WindowBG(r); r.BackgroundTransparency=.04; r.BorderSizePixel=0; r.Active=true
    table.insert(Elems.row, r)
    rowLine(r)
    if curSection then table.insert(curSection.rows,r) end
    return r
end

local function rowLabel(row,txt, category)
    local l=label(row,"TextLabel",{Name="Label",Size=UDim2.new(1,-RS.n(32),1,0),Text=txt or "Option", TextSize=RS.n(TSIZES.label), TextTruncate=Enum.TextTruncate.AtEnd,TextColor3=Color3.fromRGB(205,205,210), Category = category or "Labels"})
    l.TextStrokeTransparency=.75; pad(l,3); return l
end

local function addSection(txt,tabName)
    local sec=Instance.new("Frame",settingsPage)
    sec.Size=UDim2.new(1,0,0,RS.n(SIZES.sectionH)); Track.WindowBG(sec); sec.BorderSizePixel=0
    table.insert(Elems.section, sec)
    local top=Instance.new("Frame",sec); top.Position=UDim2.fromOffset(0,4); top.Size=UDim2.new(1,0,0,2); top.BorderSizePixel=0; Track.DkBG(top)
    local bot=Instance.new("Frame",sec); bot.AnchorPoint=Vector2.new(0,1); bot.Position=UDim2.new(0,0,1,0); bot.Size=UDim2.new(1,0,0,1); bot.BackgroundColor3=Color3.fromRGB(30,30,32); bot.BorderSizePixel=0
    local l=label(sec,"TextLabel",{Position=UDim2.fromOffset(0,4),Size=UDim2.new(1,-RS.n(28),0,RS.n(21)),Text=txt or "Section",TextSize=RS.n(TSIZES.section), Category="Labels"}); pad(l,3)
    local collapsed=false
    local arr=label(sec,"TextButton",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-3,0,RS.n(7)), Size=UDim2.fromOffset(RS.n(16),RS.n(16)),BackgroundTransparency=0,BackgroundColor3=Color3.fromRGB(8,8,9), Text="^",TextSize=RS.n(10),Font=Enum.Font.GothamBold,AutoButtonColor=false, Category="Buttons"})
    corner(arr,3); stroke(arr,COLORS.line,1,.15); bindCursorHover(arr)
    local grp={rows={},name=tabName}; curSection=grp
    arr.MouseButton1Click:Connect(function()
        playsfx("click")
        collapsed=not collapsed
        arr.Text=collapsed and ">" or "^"
        -- сворачиваем ВЕСЬ раздел целиком: заголовок, линии-разделители и содержимое —
        -- видимой остаётся только сама стрелка, чтобы можно было развернуть обратно
        l.Visible   = not collapsed
        top.Visible = not collapsed
        bot.Visible = not collapsed
        for _,r in ipairs(grp.rows) do if r and r.Parent then r.Visible=not collapsed end end
    end)
end

local function addToggle(txt,cb)
    local row=makeRow(23); rowLabel(row,txt, "Labels")
    local en=false
    local box=label(row,"TextButton",{AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-3,.5,0), Size=UDim2.fromOffset(RS.n(SIZES.toggleBox),RS.n(SIZES.toggleBox)),BackgroundTransparency=0, BackgroundColor3=Color3.fromRGB(16,10,15),Text="x",TextColor3=COLORS.pink, TextSize=RS.n(18),Font=FONTS.bold,AutoButtonColor=false, Category="Buttons"})
    box.TextStrokeTransparency=.25; corner(box,4); bindCursorHover(box)
    local inactStr=stroke(box,Color3.fromRGB(48,28,43),1,.05)
    local glowStr=stroke(box,COLORS.accent,2,.0); glowStr.Transparency=1; table.insert(Acc.strokes,glowStr)
    local function set(v, _silent)
        local prevVal = en
        en=v; menuState.toggles[txt]=v
        box.Text=v and "✓" or "x"
        box.TextColor3=v and Color3.fromRGB(70,230,120) or COLORS.pink
        box.BackgroundColor3=v and Color3.fromRGB(9,30,15) or Color3.fromRGB(16,10,15)
        row.BackgroundTransparency=v and .02 or .14
        TweenService:Create(glowStr,TweenInfo.new(.2),{Transparency=v and .1 or 1}):Play()
        inactStr.Transparency = v and 1 or .05
        if not _silent and addHistoryEntry then
            playsfx(v and "toggleOn" or "toggleOff")
            addHistoryEntry((v and "✓ ON  " or "✗ OFF ")..txt, v and COLORS.accent or COLORS.pink, function() set(prevVal, true) end)
        end
        if cb then cb(v) end
    end
    row.MouseEnter:Connect(function() TweenService:Create(row,TweenInfo.new(.12),{BackgroundTransparency=0}):Play() end)
    row.MouseLeave:Connect(function() TweenService:Create(row,TweenInfo.new(.12),{BackgroundTransparency=en and .02 or .14}):Play() end)
    toggleSet[txt]=function(v) set(v, true) end
    set(false, true)
    table.insert(scriptConnections,box.MouseButton1Click:Connect(function() set(not en) end))
end

local function addButton(txt,cb)
    local row=makeRow(23)
    local btn=label(row,"TextButton",{Size=UDim2.new(1,-12,1,-4),Position=UDim2.fromOffset(6,2),Text="", TextSize=RS.n(TSIZES.label),BackgroundTransparency=0,BackgroundColor3=COLORS.accent, Font=FONTS.bold,AutoButtonColor=false, Category="Buttons"})
    corner(btn,4); Track.BG(btn); bubble(btn,20,true,nil,nil,true); bindCursorHover(btn)
    local l2=label(btn,"TextLabel",{Size=UDim2.new(1,0,1,0),Text=txt,TextSize=RS.n(TSIZES.label), Font=FONTS.bold,TextXAlignment=Enum.TextXAlignment.Center, Category="Buttons"}); l2.ZIndex=10
    local btnSc=Instance.new("UIScale",btn); btnSc.Scale=1
    btn.MouseEnter:Connect(function() TweenService:Create(btn,TweenInfo.new(.12),{BackgroundColor3=scaledC(COLORS.accent,1.15)}):Play(); TweenService:Create(btnSc,TweenInfo.new(.12),{Scale=1.03}):Play() end)
    btn.MouseLeave:Connect(function() TweenService:Create(btn,TweenInfo.new(.12),{BackgroundColor3=COLORS.accent}):Play(); TweenService:Create(btnSc,TweenInfo.new(.12),{Scale=1}):Play() end)
    table.insert(scriptConnections,btn.MouseButton1Click:Connect(function()
        playsfx("click"); TweenService:Create(btn,TweenInfo.new(.08),{BackgroundColor3=COLORS.accentDk}):Play()
        task.delay(.08,function() if btn.Parent then TweenService:Create(btn,TweenInfo.new(.12),{BackgroundColor3=COLORS.accent}):Play() end end)
        if addHistoryEntry then addHistoryEntry("🔘 "..txt, COLORS.accent) end
        if cb then cb() else AddLog("Clicked: "..txt,COLORS.accent) end
    end))
end

local function addSlider(txt,val,fillScale,cb)
    local row=makeRow(23)
    local sH,sY=RS.n(SIZES.sliderH),RS.n(3)
    local track=Instance.new("Frame",row); track.Position=UDim2.fromOffset(0,sY); track.Size=UDim2.new(1,-2,0,sH); track.BackgroundColor3=Color3.fromRGB(10,10,11); track.BorderSizePixel=0; track.Active=true; stroke(track,Color3.fromRGB(28,28,30),1,.15); bindCursorHover(track)
    local fill=Instance.new("Frame",row); fill.Position=UDim2.fromOffset(0,sY); fill.Size=UDim2.new(fillScale or .5,0,0,sH); fill.BackgroundColor3=COLORS.accent; fill.BorderSizePixel=0; fill.Active=true; Track.Grad(gradient(fill,COLORS.accentDk,COLORS.accent,0)); bubble(fill,20,false,nil,nil,true)
    rowLabel(row,txt, "Sliders")
    local vt=label(row,"TextLabel",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-5,0,0), Size=UDim2.fromOffset(RS.n(72),RS.n(23)),Text=tostring(val or 50),TextSize=RS.n(TSIZES.value),TextXAlignment=Enum.TextXAlignment.Right, Category="Sliders"})
    local maxN=(tonumber(tostring(val)) or 100)/(fillScale or .5)
    local function setA(a)
        a=math.clamp(a,0,1); fill.Size=UDim2.new(a,0,0,sH)
        vt.Text=tostring(math.floor(maxN*a+.5)); menuState.sliders[txt]=a
        if cb then cb(a) end
    end
    local function fromX(x) setA((x-track.AbsolutePosition.X)/track.AbsoluteSize.X) end
    sliderSet[txt]=setA; menuState.sliders[txt]=fillScale or .5
    row.MouseEnter:Connect(function() TweenService:Create(track,TweenInfo.new(.12),{BackgroundColor3=Color3.fromRGB(18,18,20)}):Play() end)
    row.MouseLeave:Connect(function() TweenService:Create(track,TweenInfo.new(.12),{BackgroundColor3=Color3.fromRGB(10,10,11)}):Play() end)
    local dragging = false; local sf = nil; local prevVal = menuState.sliders[txt] or (fillScale or .5)
    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true; prevVal = menuState.sliders[txt] or (fillScale or .5); sf = row.Parent
            if sf and sf:IsA("ScrollingFrame") then sf.ScrollingEnabled = false end
            fromX(input.Position.X)
        end
    end)
    UserInputService.InputChanged:Connect(function(input) if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then fromX(input.Position.X) end end)
    UserInputService.InputEnded:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false; if sf and sf:IsA("ScrollingFrame") then sf.ScrollingEnabled = true end
            playsfx("slider")
            if addHistoryEntry then
                local snapVal = prevVal
                addHistoryEntry("⟷ "..txt.." → "..vt.Text, COLORS.muted, function() setA(snapVal) end)
            end
        end
    end)
end

local function addInput(txt,def,cb)
    local row=makeRow(28)
    rowLabel(row,txt, "Inputs")
    local box=Instance.new("TextBox",row)
    box.AnchorPoint=Vector2.new(1,.5); box.Position=UDim2.new(1,-4,.5,0); box.Size=UDim2.fromOffset(RS.n(120),RS.n(20)); box.BackgroundColor3=Color3.fromRGB(15,15,16)
    box.BorderSizePixel=0; box.Text=def or ""; box.PlaceholderText="..."
    box.PlaceholderColor3=COLORS.muted; box.TextColor3=COLORS.text; box.TextSize=RS.n(11)
    box.Font=Enum.Font.Code; box.ClearTextOnFocus=false
    corner(box,3); stroke(box,Color3.fromRGB(30,30,32),1,.2); pad(box,5); bindCursorHover(box); trackText("Inputs", box); trackColorText(box)
    local prevText = def or ""
    table.insert(scriptConnections,box.FocusLost:Connect(function() 
        if box.Text ~= prevText then
            local oldTxt = prevText; local newTxt = box.Text; prevText = newTxt
            if cb then cb(newTxt) end
            if addHistoryEntry then
                addHistoryEntry("⌨ " .. txt .. " → " .. newTxt, COLORS.text, function() box.Text = oldTxt; prevText = oldTxt; if cb then cb(oldTxt) end end)
            end
        end
    end))
    return box
end

-- Configurable keybind row: shows a "rebind" button (click then press a key)
-- and an ON/OFF toggle box. defaultKey is an Enum.KeyCode; onToggle(active)
-- fires whenever the bound key is pressed and the bind is enabled, or when
-- the toggle box itself is clicked directly.
local function addKeybind(txt, defaultKey, onToggle)
    local row=makeRow(23)
    rowLabel(row,txt, "Labels")

    local active=false
    local keyCode=defaultKey

    local toggleBox=label(row,"TextButton",{AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-3,.5,0), Size=UDim2.fromOffset(RS.n(SIZES.toggleBox),RS.n(SIZES.toggleBox)),BackgroundTransparency=0, BackgroundColor3=Color3.fromRGB(16,10,15),Text="x",TextColor3=COLORS.pink, TextSize=RS.n(18),Font=FONTS.bold,AutoButtonColor=false, Category="Buttons"})
    toggleBox.TextStrokeTransparency=.25; corner(toggleBox,4); bindCursorHover(toggleBox)
    local inactStr=stroke(toggleBox,Color3.fromRGB(48,28,43),1,.05)
    local glowStr=stroke(toggleBox,COLORS.accent,2,.0); glowStr.Transparency=1; table.insert(Acc.strokes,glowStr)

    local keyBtn=label(row,"TextButton",{AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-3-RS.n(SIZES.toggleBox)-6,.5,0), Size=UDim2.fromOffset(RS.n(64),RS.n(20)),BackgroundColor3=Color3.fromRGB(15,15,16), Text=keyCode and keyCode.Name or "None",TextColor3=COLORS.text,TextSize=RS.n(11),Font=Enum.Font.Code,AutoButtonColor=false, Category="Inputs"})
    corner(keyBtn,3); stroke(keyBtn,Color3.fromRGB(30,30,32),1,.2); bindCursorHover(keyBtn); trackText("Inputs", keyBtn); trackColorText(keyBtn)

    local entry = {keyCode=keyCode, button=keyBtn, active=false}

    local function setActive(v)
        local prevVal = active
        active=v; entry.active=v
        toggleBox.Text=v and "✓" or "x"
        toggleBox.TextColor3=v and Color3.fromRGB(70,230,120) or COLORS.pink
        toggleBox.BackgroundColor3=v and Color3.fromRGB(9,30,15) or Color3.fromRGB(16,10,15)
        row.BackgroundTransparency=v and .02 or .14
        TweenService:Create(glowStr,TweenInfo.new(.2),{Transparency=v and .1 or 1}):Play()
        inactStr.Transparency = v and 1 or .05
        if addHistoryEntry then
            playsfx(v and "toggleOn" or "toggleOff")
            addHistoryEntry((v and "✓ ON  " or "✗ OFF ")..txt, v and COLORS.accent or COLORS.pink, function() setActive(prevVal) end)
        end
        if onToggle then onToggle(v) end
    end
    entry.setActive = setActive

    row.MouseEnter:Connect(function() TweenService:Create(row,TweenInfo.new(.12),{BackgroundTransparency=0}):Play() end)
    row.MouseLeave:Connect(function() TweenService:Create(row,TweenInfo.new(.12),{BackgroundTransparency=active and .02 or .14}):Play() end)
    table.insert(scriptConnections,toggleBox.MouseButton1Click:Connect(function() setActive(not active) end))

    table.insert(scriptConnections,keyBtn.MouseButton1Click:Connect(function()
        playsfx("click")
        keyBtn.Text="..."
        waitingBind=entry
    end))

    table.insert(keybinds, entry)
    return entry
end

-- Simple "rebind only" row (no on/off checkbox) — used for things like the
-- menu open/close hotkey, where there's nothing to enable/disable, just a key.
local function addRebindOnly(txt, currentKey, onRebind)
    local row=makeRow(23)
    rowLabel(row,txt, "Labels")

    local keyBtn=label(row,"TextButton",{AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-3,.5,0), Size=UDim2.fromOffset(RS.n(80),RS.n(20)),BackgroundColor3=Color3.fromRGB(15,15,16), Text=currentKey and currentKey.Name or "None",TextColor3=COLORS.text,TextSize=RS.n(11),Font=Enum.Font.Code,AutoButtonColor=false, Category="Inputs"})
    corner(keyBtn,3); stroke(keyBtn,Color3.fromRGB(30,30,32),1,.2); bindCursorHover(keyBtn); trackText("Inputs", keyBtn); trackColorText(keyBtn)

    local entry = {keyCode=currentKey, button=keyBtn, isRebindOnly=true}
    entry.setKey = function(kc)
        entry.keyCode = kc
        keyBtn.Text = kc and kc.Name or "None"
        if onRebind then onRebind(kc) end
    end

    table.insert(scriptConnections,keyBtn.MouseButton1Click:Connect(function()
        playsfx("click")
        keyBtn.Text="..."
        waitingBind=entry
    end))

    table.insert(keybinds, entry)
    return entry
end



local function addColorPicker(txt, defaultCol, cb)
    local collapsedHeight = RS.n(28)
    local expandedHeight = collapsedHeight + 202
    local row = makeRow(28)
    row.ClipsDescendants = true
    
    local lbl = rowLabel(row, txt, "Palettes")
    lbl.Size = UDim2.new(1, -32, 0, collapsedHeight)
    lbl.TextYAlignment = Enum.TextYAlignment.Center

    
    local previewBtn = Instance.new("TextButton", row)
    previewBtn.Size = UDim2.fromOffset(RS.n(20), RS.n(20))
    previewBtn.Position = UDim2.new(1, -RS.n(26), 0, RS.n(4))
    previewBtn.BackgroundColor3 = defaultCol
    previewBtn.Text = ""
    previewBtn.AutoButtonColor = false
    corner(previewBtn, 4)
    stroke(previewBtn, COLORS.lineLight, 1, 0)
    bindCursorHover(previewBtn)

    local curH, curS, curV = defaultCol:ToHSV()
    local expanded = false

    local bodyCont = Instance.new("Frame", row)
    bodyCont.Size = UDim2.new(1, 0, 0, expandedHeight - collapsedHeight)
    bodyCont.Position = UDim2.new(0, 0, 0, collapsedHeight)
    bodyCont.BackgroundTransparency = 1
    bodyCont.Visible = false

    local colorBox = Instance.new("TextButton", bodyCont)
    colorBox.Size = UDim2.new(1, -45, 0, 150)
    colorBox.Position = UDim2.new(0, 10, 0, 10)
    colorBox.AutoButtonColor = false
    colorBox.Text = ""
    corner(colorBox, 4)
    stroke(colorBox, COLORS.lineLight, 1, 0)

    local satFrame = Instance.new("Frame", colorBox)
    satFrame.Size = UDim2.new(1, 0, 1, 0)
    satFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    satFrame.BorderSizePixel = 0
    corner(satFrame, 4)
    local satGrad = Instance.new("UIGradient", satFrame)
    satGrad.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)})
    
    local valFrame = Instance.new("Frame", colorBox)
    valFrame.Size = UDim2.new(1, 0, 1, 0)
    valFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    valFrame.BorderSizePixel = 0
    corner(valFrame, 4)
    local valGrad = Instance.new("UIGradient", valFrame)
    valGrad.Rotation = -90
    valGrad.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)})

    local colorThumb = Instance.new("Frame", colorBox)
    colorThumb.Size = UDim2.fromOffset(10, 10)
    colorThumb.AnchorPoint = Vector2.new(0.5, 0.5)
    colorThumb.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    corner(colorThumb, 10)
    stroke(colorThumb, Color3.fromRGB(0,0,0), 1, 0.2)

    local hueSlider = Instance.new("TextButton", bodyCont)
    hueSlider.Size = UDim2.new(0, 16, 0, 150)
    hueSlider.Position = UDim2.new(1, -26, 0, 10)
    hueSlider.AutoButtonColor = false
    hueSlider.Text = ""
    corner(hueSlider, 4)
    stroke(hueSlider, COLORS.lineLight, 1, 0)

    local hueGrad = Instance.new("UIGradient", hueSlider)
    hueGrad.Rotation = 90
    hueGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
        ColorSequenceKeypoint.new(0.167, Color3.fromRGB(255, 0, 255)),
        ColorSequenceKeypoint.new(0.333, Color3.fromRGB(0, 0, 255)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 255, 255)),
        ColorSequenceKeypoint.new(0.667, Color3.fromRGB(0, 255, 0)),
        ColorSequenceKeypoint.new(0.833, Color3.fromRGB(255, 255, 0)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0))
    })

    local hueThumb = Instance.new("Frame", hueSlider)
    hueThumb.Size = UDim2.new(1, 4, 0, 6)
    hueThumb.Position = UDim2.new(0, -2, 0, 0)
    hueThumb.AnchorPoint = Vector2.new(0, 0.5)
    hueThumb.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    corner(hueThumb, 2)
    stroke(hueThumb, Color3.fromRGB(0,0,0), 1, 0.5)

    local hexInput = Instance.new("TextBox", bodyCont)
    hexInput.Size = UDim2.new(0.5, -15, 0, 24)
    hexInput.Position = UDim2.new(0, 10, 0, 170)
    hexInput.BackgroundColor3 = Color3.fromRGB(15, 15, 16)
    hexInput.TextColor3 = COLORS.text
    hexInput.Font = Enum.Font.Code
    hexInput.TextSize = 11
    hexInput.ClearTextOnFocus = false
    corner(hexInput, 4)
    stroke(hexInput, COLORS.line, 1, 0.2)
    bindCursorHover(hexInput)
    trackText("Palettes", hexInput)
    trackColorText(hexInput)

    local rgbInput = Instance.new("TextBox", bodyCont)
    rgbInput.Size = UDim2.new(0.5, -15, 0, 24)
    rgbInput.Position = UDim2.new(0.5, 5, 0, 170)
    rgbInput.BackgroundColor3 = Color3.fromRGB(15, 15, 16)
    rgbInput.TextColor3 = COLORS.text
    rgbInput.Font = Enum.Font.Code
    rgbInput.TextSize = 11
    rgbInput.ClearTextOnFocus = false
    corner(rgbInput, 4)
    stroke(rgbInput, COLORS.line, 1, 0.2)
    bindCursorHover(rgbInput)
    trackText("Palettes", rgbInput)
    trackColorText(rgbInput)

    local function updateUI()
        colorBox.BackgroundColor3 = Color3.fromHSV(curH, 1, 1)
        colorThumb.Position = UDim2.new(curS, 0, 1 - curV, 0)
        hueThumb.Position = UDim2.new(0, -2, 1 - curH, 0)

        local fin = Color3.fromHSV(curH, curS, curV)
        previewBtn.BackgroundColor3 = fin
        local r, g, b = math.round(fin.R * 255), math.round(fin.G * 255), math.round(fin.B * 255)
        
        if not hexInput:IsFocused() then hexInput.Text = string.format("#%02X%02X%02X", r, g, b) end
        if not rgbInput:IsFocused() then rgbInput.Text = string.format("%d, %d, %d", r, g, b) end

        if cb then cb(fin) end
    end

    local draggingColor, draggingHue = false, false
    local dragStartH, dragStartS, dragStartV = curH, curS, curV

    local function setCol(input)
        local rx = math.clamp(input.Position.X - colorBox.AbsolutePosition.X, 0, colorBox.AbsoluteSize.X)
        local ry = math.clamp(input.Position.Y - colorBox.AbsolutePosition.Y, 0, colorBox.AbsoluteSize.Y)
        curS = rx / colorBox.AbsoluteSize.X
        curV = 1 - (ry / colorBox.AbsoluteSize.Y)
        updateUI()
    end

    local function setHue(input)
        local ry = math.clamp(input.Position.Y - hueSlider.AbsolutePosition.Y, 0, hueSlider.AbsoluteSize.Y)
        curH = 1 - (ry / hueSlider.AbsoluteSize.Y)
        updateUI()
    end

    colorBox.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            draggingColor = true
            dragStartH, dragStartS, dragStartV = curH, curS, curV 
            local sf = row.Parent
            if sf and sf:IsA("ScrollingFrame") then sf.ScrollingEnabled = false end
            setCol(i)
        end
    end)
    
    hueSlider.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            draggingHue = true
            dragStartH, dragStartS, dragStartV = curH, curS, curV 
            local sf = row.Parent
            if sf and sf:IsA("ScrollingFrame") then sf.ScrollingEnabled = false end
            setHue(i)
        end
    end)

    UserInputService.InputChanged:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseMovement then
            if draggingColor then setCol(i)
            elseif draggingHue then setHue(i) end
        end
    end)

    UserInputService.InputEnded:Connect(function(i)
         if i.UserInputType == Enum.UserInputType.MouseButton1 then
            if draggingColor or draggingHue then
                draggingColor = false
                draggingHue = false
                local sf = row.Parent
                if sf and sf:IsA("ScrollingFrame") then sf.ScrollingEnabled = true end
                
                if addHistoryEntry then 
                    local snapH, snapS, snapV = dragStartH, dragStartS, dragStartV
                    addHistoryEntry("🎨 Changed color: " .. txt, previewBtn.BackgroundColor3, function()
                        curH, curS, curV = snapH, snapS, snapV
                        updateUI()
                    end)
                end
            end
        end
    end)

    hexInput:GetPropertyChangedSignal("Text"):Connect(function()
        if not hexInput:IsFocused() then return end
        local t = hexInput.Text:gsub("#", "")
        if #t == 6 then
            local r, g, b = tonumber(t:sub(1,2), 16), tonumber(t:sub(3,4), 16), tonumber(t:sub(5,6), 16)
            if r and g and b then curH, curS, curV = Color3.fromRGB(r, g, b):ToHSV(); updateUI() end
        end
    end)

    rgbInput:GetPropertyChangedSignal("Text"):Connect(function()
        if not rgbInput:IsFocused() then return end
        local parts = rgbInput.Text:split(",")
        if #parts == 3 then
            local r = tonumber(parts[1]:match("%d+")); local g = tonumber(parts[2]:match("%d+")); local b = tonumber(parts[3]:match("%d+"))
            if r and g and b and r <= 255 and g <= 255 and b <= 255 then curH, curS, curV = Color3.fromRGB(r, g, b):ToHSV(); updateUI() end
        end
    end)

    hexInput.FocusLost:Connect(function(enter)
        if enter then
            local t = hexInput.Text:gsub("#", "")
            if #t == 6 then
                local r, g, b = tonumber(t:sub(1,2), 16), tonumber(t:sub(3,4), 16), tonumber(t:sub(5,6), 16)
                if r and g and b then
                    local oldH, oldS, oldV = curH, curS, curV 
                    curH, curS, curV = Color3.fromRGB(r, g, b):ToHSV()
                    updateUI()
                    if addHistoryEntry then 
                        addHistoryEntry("🎨 Hex Changed: " .. txt, previewBtn.BackgroundColor3, function()
                            curH, curS, curV = oldH, oldS, oldV
                            updateUI()
                         end) 
                    end
                end
            end
        end
        updateUI()
    end)

    previewBtn.MouseButton1Click:Connect(function()
        expanded = not expanded
        if expanded then bodyCont.Visible = true end 
        local tw = TweenService:Create(row, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.new(1, 0, 0, expanded and expandedHeight or collapsedHeight)})
        tw:Play()
        if not expanded then task.delay(0.25, function() if not expanded then bodyCont.Visible = false end end) end
        playsfx("click")
    end)

    updateUI()
end

-- Dropdown: a row that shows the current choice; click it to open a list under it, click an option to pick it.
-- opts = list of strings, startIdx = initially selected index, cb(index, text) is called when the choice changes.
local function addDropdown(txt, opts, startIdx, cb)
    local collapsedHeight = RS.n(28)
    local itemH = RS.n(24)
    local expandedHeight = collapsedHeight + #opts * itemH + 6
    local row = makeRow(28)
    row.ClipsDescendants = true

    local lbl = rowLabel(row, txt, "Labels")
    lbl.Size = UDim2.new(.4, 0, 0, collapsedHeight)
    lbl.TextYAlignment = Enum.TextYAlignment.Center

    local selected = math.clamp(startIdx or 1, 1, #opts)
    local expanded = false

    -- header button: shows the current choice
    local btn = label(row, "TextButton", {AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-6,0,RS.n(3)),
        Size=UDim2.new(.56,0,0,collapsedHeight - RS.n(6)), BackgroundTransparency=0, BackgroundColor3=Color3.fromRGB(15,15,16),
        Text="", TextSize=RS.n(11), Font=Enum.Font.Code, AutoButtonColor=false, Category="Inputs"})
    corner(btn, 4); stroke(btn, COLORS.lineLight, 1, .2); bindCursorHover(btn)
    local btnText = label(btn, "TextLabel", {Position=UDim2.fromOffset(8,0), Size=UDim2.new(1,-RS.n(26),1,0),
        Text=opts[selected], TextSize=RS.n(11), Font=Enum.Font.Code, TextXAlignment=Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd, Category="Inputs"})
    local arrow = label(btn, "TextLabel", {AnchorPoint=Vector2.new(1,.5), Position=UDim2.new(1,-6,.5,0),
        Size=UDim2.fromOffset(RS.n(14),RS.n(14)), Text="v", TextSize=RS.n(11), Font=FONTS.bold,
        TextColor3=COLORS.accent, TextXAlignment=Enum.TextXAlignment.Center, Category="Buttons"})
    table.insert(Acc.texts, arrow)

    -- option buttons live inside the row, under the header (the row is clipped, so they only show when it is expanded)
    local items = {}
    local function refresh()
        for i, it in ipairs(items) do
            local sel = (i == selected)
            it.Text = (sel and "✓ " or "   ") .. opts[i]
            it.BackgroundColor3 = sel and Color3.fromRGB(28,28,34) or Color3.fromRGB(12,12,14)
            it.Font = sel and FONTS.bold or Enum.Font.Code
        end
        btnText.Text = opts[selected]
    end
    local function setExpanded(v)
        expanded = v
        arrow.Text = v and "^" or "v"
        if v then for _, it in ipairs(items) do it.Visible = true end end
        TweenService:Create(row, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            {Size = UDim2.new(1, 0, 0, v and expandedHeight or collapsedHeight)}):Play()
        if not v then
            task.delay(0.25, function()
                if not expanded then for _, it in ipairs(items) do it.Visible = false end end
            end)
        end
    end
    for i = 1, #opts do
        local it = label(row, "TextButton", {Position=UDim2.new(0,6,0,collapsedHeight + 2 + (i-1)*itemH),
            Size=UDim2.new(1,-12,0,itemH - 2), BackgroundTransparency=0, BackgroundColor3=Color3.fromRGB(12,12,14),
            Text="", TextSize=RS.n(11), Font=Enum.Font.Code, TextXAlignment=Enum.TextXAlignment.Left,
            AutoButtonColor=false, Category="Inputs"})
        it.Visible = false
        corner(it, 3); bindCursorHover(it)
        it.MouseButton1Click:Connect(function()
            selected = i
            refresh()
            playsfx("click")
            setExpanded(false)
            if cb then cb(i, opts[i]) end
        end)
        items[i] = it
    end
    refresh()
    btn.MouseButton1Click:Connect(function() playsfx("click"); setExpanded(not expanded) end)
end

-- ===================== NEW YEAR THEME (Themes > New Year) =====================
-- Festive colors, a blinking garland around the window, a countdown to New Year and fireworks.
-- Everything is drawn with Frames (no extra assets). Kept in Nav.ny and wrapped in a function to save local registers.
Nav.ny = { on = false }
;(function()
    local NY = Nav.ny
    local BULBS = {
        Color3.fromRGB(255, 70, 80), Color3.fromRGB(255, 205, 70), Color3.fromRGB(70, 230, 120),
        Color3.fromRGB(80, 170, 255), Color3.fromRGB(220, 110, 255),
    }
    local WIRE = Color3.fromRGB(28, 70, 45)

    local function frame(parent, w, h, color, z)
        local f = Instance.new("Frame")
        f.AnchorPoint = Vector2.new(.5, .5)
        f.Size = UDim2.fromOffset(w, h)
        f.BackgroundColor3 = color
        f.BorderSizePixel = 0
        f.Active = false
        f.ZIndex = z
        f.Parent = parent
        return f
    end

    -- ---------- garland ----------
    local function buildGarland(root)
        NY.bulbs = {}
        -- one edge of the window: a wire and a row of bulbs on it (positions are relative, so it follows the window size)
        local function edge(count, posAt, horizontal)
            local group = Instance.new("Frame")
            group.BackgroundTransparency = 1
            group.Size = UDim2.fromScale(1, 1)
            group.ZIndex = 12
            group.Parent = root
            local wire = frame(group, 0, 0, WIRE, 12)
            wire.Position = posAt(.5)
            wire.Size = horizontal and UDim2.new(1, 0, 0, 2) or UDim2.new(0, 2, 1, 0)
            for i = 1, count do
                local color = BULBS[(#NY.bulbs % #BULBS) + 1]
                local glow = frame(group, 18, 18, color, 13)
                glow.Position = posAt((i - .5) / count)
                corner(glow, 9)
                local bulb = frame(group, 8, 10, color, 14)
                bulb.Position = glow.Position
                corner(bulb, 5)
                table.insert(NY.bulbs, { bulb = bulb, glow = glow, color = color })
            end
            return group
        end
        edge(24, function(t) return UDim2.new(t, 0, 0, 0) end, true)
        NY.right = edge(18, function(t) return UDim2.new(1, 0, t, 0) end, false)
        edge(24, function(t) return UDim2.new(1 - t, 0, 1, 0) end, true)
        NY.left = edge(18, function(t) return UDim2.new(0, 0, 1 - t, 0) end, false)
    end

    local function blink(step)
        local mode = math.floor(step / 24) % 3   -- the pattern changes every few seconds
        for i, b in ipairs(NY.bulbs) do
            local lit
            if mode == 0 then lit = (i + step) % 2 == 0          -- every other bulb
            elseif mode == 1 then lit = (i - step) % 5 < 2       -- running light
            else lit = step % 4 < 3 end                          -- all together
            b.bulb.BackgroundColor3 = lit and b.color or scaledC(b.color, .35)
            b.glow.BackgroundTransparency = lit and .7 or 1
        end
    end

    -- ---------- fireworks ----------
    local function burst(layer)
        local color = BULBS[math.random(#BULBS)]
        local x, y = .15 + math.random() * .7, .12 + math.random() * .45
        local radius = math.random(60, 110)
        for i = 1, 30 do
            local angle = (i / 30) * math.pi * 2
            local reach = radius * (.6 + math.random() * .4)
            local p = frame(layer, 5, 5, color, 95)
            p.Position = UDim2.fromScale(x, y)
            corner(p, 3)
            local tween = TweenService:Create(p, TweenInfo.new(.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Position = UDim2.new(x, math.cos(angle) * reach, y, math.sin(angle) * reach + 18),
                BackgroundTransparency = 1,
                Size = UDim2.fromOffset(2, 2),
            })
            tween.Completed:Connect(function() p:Destroy() end)
            tween:Play()
        end
    end

    NY.fireworks = function()
        if not NY.on then
            AddLog("Turn on New Year Theme first", COLORS.accent)
            return
        end
        task.spawn(function()
            for _ = 1, 7 do
                if not NY.on or not NY.layer then return end
                burst(NY.layer)
                playsfx("open")
                task.wait(.35)
            end
        end)
    end

    -- ---------- countdown (uses the player's local clock) ----------
    local function countdownText()
        local t = os.date("*t")
        if t.month == 1 and t.day <= 7 then
            return "🎉 Happy New Year " .. t.year .. "! 🎉", t.year
        end
        local leap = t.year % 4 == 0 and (t.year % 100 ~= 0 or t.year % 400 == 0)
        local left = ((leap and 366 or 365) - t.yday + 1) * 86400 - (t.hour * 3600 + t.min * 60 + t.sec)
        return string.format("🎄 New Year %d in %dd %02d:%02d:%02d ⛄", t.year + 1,
            math.floor(left / 86400), math.floor(left / 3600) % 24, math.floor(left / 60) % 60, left % 60), t.year
    end

    local function build()
        local root = Instance.new("Frame")
        root.Name = "NewYearDecor"
        root.BackgroundTransparency = 1
        root.Size = UDim2.fromScale(1, 1)
        root.ZIndex = 80
        root.Parent = window
        NY.root = root

        local layer = Instance.new("Frame")   -- fireworks: clipped to the window, clicks go through
        layer.BackgroundTransparency = 1
        layer.Position = UDim2.fromOffset(0, SIZES.topBar)
        layer.Size = UDim2.new(1, 0, 1, -SIZES.topBar)
        layer.ClipsDescendants = true
        layer.Active = false
        layer.ZIndex = 80
        layer.Parent = root
        NY.layer = layer

        buildGarland(root)

        local pill = frame(root, 300, 28, Color3.fromRGB(120, 20, 34), 20)
        pill.AnchorPoint = Vector2.new(.5, 0)
        pill.Position = UDim2.new(.5, 0, 1, 14)
        corner(pill, 14)
        stroke(pill, Color3.fromRGB(255, 205, 90), 1.5, .1)
        local text = Instance.new("TextLabel")
        text.BackgroundTransparency = 1
        text.Size = UDim2.fromScale(1, 1)
        text.Font = Enum.Font.GothamBold
        text.TextSize = 13
        text.TextColor3 = Color3.fromRGB(255, 236, 190)
        text.ZIndex = 21
        text.Text = countdownText()
        text.Parent = pill

        local step, blinkTime, clockTime = 0, 0, 0
        local _, lastYear = countdownText()
        NY.connection = RunService.RenderStepped:Connect(function(dt)
            if not screenGui.Enabled or not window.Visible then return end
            dt = math.min(dt, .1)
            blinkTime = blinkTime + dt
            if blinkTime >= .3 then
                blinkTime, step = 0, step + 1
                blink(step)
                local tall = window.AbsoluteSize.Y > 120   -- hide the side garlands when the menu is minimized
                NY.left.Visible, NY.right.Visible = tall, tall
                layer.Visible = tall
            end
            clockTime = clockTime + dt
            if clockTime >= .5 then
                clockTime = 0
                local value, year = countdownText()
                text.Text = value
                if year ~= lastYear then   -- midnight has just passed
                    lastYear = year
                    NY.fireworks()
                end
            end
        end)
        table.insert(scriptConnections, NY.connection)
    end

    local function applyColors(c)
        setWindowBackground(c.windowBg)
        setPanel(c.panel)
        setPanel2(c.panel2)
        setScrollbarColor(c.scrollbar)
        setTextColor(c.text)
        ui.savedAccentColor = c.accent
        if not ui.rainbow then setAccent(c.accent) end
    end

    NY.set = function(on)
        on = on == true
        if on == NY.on then return end   -- the toggle reports "false" while the page is being built
        NY.on = on
        if on then
            NY.before = {
                windowBg = COLORS.windowBg, panel = COLORS.panel, panel2 = COLORS.panel2,
                scrollbar = COLORS.scrollbar, text = COLORS.text,
                accent = ui.savedAccentColor or COLORS.accent,
            }
            applyColors({
                windowBg = Color3.fromRGB(8, 14, 30), panel = Color3.fromRGB(12, 22, 42),
                panel2 = Color3.fromRGB(58, 12, 24), scrollbar = Color3.fromRGB(220, 175, 80),
                text = Color3.fromRGB(232, 240, 255), accent = Color3.fromRGB(214, 40, 58),
            })
            build()
            AddLog("🎄 Happy New Year!", COLORS.accent)
        else
            if NY.connection then NY.connection:Disconnect(); NY.connection = nil end
            if NY.root then NY.root:Destroy() end
            NY.root, NY.layer, NY.bulbs = nil, nil, nil
            if NY.before then
                applyColors(NY.before)
            end
        end
    end
end)()

-- ===================== NEW YEAR THEME (Themes > New Year) =====================
-- Festive colors, a blinking garland around the window, a countdown to New Year and fireworks.
-- Everything is drawn with Frames (no extra assets). Kept in Nav.ny and wrapped in a function to save local registers.
Nav.ny = { on = false }
;(function()
    local NY = Nav.ny
    local BULBS = {
        Color3.fromRGB(255, 70, 80), Color3.fromRGB(255, 205, 70), Color3.fromRGB(70, 230, 120),
        Color3.fromRGB(80, 170, 255), Color3.fromRGB(220, 110, 255),
    }
    local WIRE = Color3.fromRGB(28, 70, 45)

    local function frame(parent, w, h, color, z)
        local f = Instance.new("Frame")
        f.AnchorPoint = Vector2.new(.5, .5)
        f.Size = UDim2.fromOffset(w, h)
        f.BackgroundColor3 = color
        f.BorderSizePixel = 0
        f.Active = false
        f.ZIndex = z
        f.Parent = parent
        return f
    end

    -- ---------- garland ----------
    local function buildGarland(root)
        NY.bulbs = {}
        -- one edge of the window: a wire and a row of bulbs on it (positions are relative, so it follows the window size)
        local function edge(count, posAt, horizontal)
            local group = Instance.new("Frame")
            group.BackgroundTransparency = 1
            group.Size = UDim2.fromScale(1, 1)
            group.ZIndex = 12
            group.Parent = root
            local wire = frame(group, 0, 0, WIRE, 12)
            wire.Position = posAt(.5)
            wire.Size = horizontal and UDim2.new(1, 0, 0, 2) or UDim2.new(0, 2, 1, 0)
            for i = 1, count do
                local color = BULBS[(#NY.bulbs % #BULBS) + 1]
                local glow = frame(group, 18, 18, color, 13)
                glow.Position = posAt((i - .5) / count)
                corner(glow, 9)
                local bulb = frame(group, 8, 10, color, 14)
                bulb.Position = glow.Position
                corner(bulb, 5)
                table.insert(NY.bulbs, { bulb = bulb, glow = glow, color = color })
            end
            return group
        end
        edge(24, function(t) return UDim2.new(t, 0, 0, 0) end, true)
        NY.right = edge(18, function(t) return UDim2.new(1, 0, t, 0) end, false)
        edge(24, function(t) return UDim2.new(1 - t, 0, 1, 0) end, true)
        NY.left = edge(18, function(t) return UDim2.new(0, 0, 1 - t, 0) end, false)
    end

    local function blink(step)
        local mode = math.floor(step / 24) % 3   -- the pattern changes every few seconds
        for i, b in ipairs(NY.bulbs) do
            local lit
            if mode == 0 then lit = (i + step) % 2 == 0          -- every other bulb
            elseif mode == 1 then lit = (i - step) % 5 < 2       -- running light
            else lit = step % 4 < 3 end                          -- all together
            b.bulb.BackgroundColor3 = lit and b.color or scaledC(b.color, .35)
            b.glow.BackgroundTransparency = lit and .7 or 1
        end
    end

    -- ---------- fireworks ----------
    local function burst(layer)
        local color = BULBS[math.random(#BULBS)]
        local x, y = .15 + math.random() * .7, .12 + math.random() * .45
        local radius = math.random(60, 110)
        for i = 1, 30 do
            local angle = (i / 30) * math.pi * 2
            local reach = radius * (.6 + math.random() * .4)
            local p = frame(layer, 5, 5, color, 95)
            p.Position = UDim2.fromScale(x, y)
            corner(p, 3)
            local tween = TweenService:Create(p, TweenInfo.new(.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Position = UDim2.new(x, math.cos(angle) * reach, y, math.sin(angle) * reach + 18),
                BackgroundTransparency = 1,
                Size = UDim2.fromOffset(2, 2),
            })
            tween.Completed:Connect(function() p:Destroy() end)
            tween:Play()
        end
    end

    NY.fireworks = function()
        if not NY.on then
            AddLog("Turn on New Year Theme first", COLORS.accent)
            return
        end
        task.spawn(function()
            for _ = 1, 7 do
                if not NY.on or not NY.layer then return end
                burst(NY.layer)
                playsfx("open")
                task.wait(.35)
            end
        end)
    end

    -- ---------- countdown (uses the player's local clock) ----------
    local function countdownText()
        local t = os.date("*t")
        if t.month == 1 and t.day <= 7 then
            return "🎉 Happy New Year " .. t.year .. "! 🎉", t.year
        end
        local leap = t.year % 4 == 0 and (t.year % 100 ~= 0 or t.year % 400 == 0)
        local left = ((leap and 366 or 365) - t.yday + 1) * 86400 - (t.hour * 3600 + t.min * 60 + t.sec)
        return string.format("🎄 New Year %d in %dd %02d:%02d:%02d ⛄", t.year + 1,
            math.floor(left / 86400), math.floor(left / 3600) % 24, math.floor(left / 60) % 60, left % 60), t.year
    end

    local function build()
        local root = Instance.new("Frame")
        root.Name = "NewYearDecor"
        root.BackgroundTransparency = 1
        root.Size = UDim2.fromScale(1, 1)
        root.ZIndex = 80
        root.Parent = window
        NY.root = root

        local layer = Instance.new("Frame")   -- fireworks: clipped to the window, clicks go through
        layer.BackgroundTransparency = 1
        layer.Position = UDim2.fromOffset(0, SIZES.topBar)
        layer.Size = UDim2.new(1, 0, 1, -SIZES.topBar)
        layer.ClipsDescendants = true
        layer.Active = false
        layer.ZIndex = 80
        layer.Parent = root
        NY.layer = layer

        buildGarland(root)

        local pill = frame(root, 300, 28, Color3.fromRGB(120, 20, 34), 20)
        pill.AnchorPoint = Vector2.new(.5, 0)
        pill.Position = UDim2.new(.5, 0, 1, 14)
        corner(pill, 14)
        stroke(pill, Color3.fromRGB(255, 205, 90), 1.5, .1)
        local text = Instance.new("TextLabel")
        text.BackgroundTransparency = 1
        text.Size = UDim2.fromScale(1, 1)
        text.Font = Enum.Font.GothamBold
        text.TextSize = 13
        text.TextColor3 = Color3.fromRGB(255, 236, 190)
        text.ZIndex = 21
        text.Text = countdownText()
        text.Parent = pill

        local step, blinkTime, clockTime = 0, 0, 0
        local _, lastYear = countdownText()
        NY.connection = RunService.RenderStepped:Connect(function(dt)
            if not screenGui.Enabled or not window.Visible then return end
            dt = math.min(dt, .1)
            blinkTime = blinkTime + dt
            if blinkTime >= .3 then
                blinkTime, step = 0, step + 1
                blink(step)
                local tall = window.AbsoluteSize.Y > 120   -- hide the side garlands when the menu is minimized
                NY.left.Visible, NY.right.Visible = tall, tall
                layer.Visible = tall
            end
            clockTime = clockTime + dt
            if clockTime >= .5 then
                clockTime = 0
                local value, year = countdownText()
                text.Text = value
                if year ~= lastYear then   -- midnight has just passed
                    lastYear = year
                    NY.fireworks()
                end
            end
        end)
        table.insert(scriptConnections, NY.connection)
    end

    local function applyColors(c)
        setWindowBackground(c.windowBg)
        setPanel(c.panel)
        setPanel2(c.panel2)
        setScrollbarColor(c.scrollbar)
        setTextColor(c.text)
        ui.savedAccentColor = c.accent
        if not ui.rainbow then setAccent(c.accent) end
    end

    NY.set = function(on)
        on = on == true
        if on == NY.on then return end   -- the toggle reports "false" while the page is being built
        NY.on = on
        if on then
            NY.before = {
                windowBg = COLORS.windowBg, panel = COLORS.panel, panel2 = COLORS.panel2,
                scrollbar = COLORS.scrollbar, text = COLORS.text,
                accent = ui.savedAccentColor or COLORS.accent,
            }
            applyColors({
                windowBg = Color3.fromRGB(8, 14, 30), panel = Color3.fromRGB(12, 22, 42),
                panel2 = Color3.fromRGB(58, 12, 24), scrollbar = Color3.fromRGB(220, 175, 80),
                text = Color3.fromRGB(232, 240, 255), accent = Color3.fromRGB(214, 40, 58),
            })
            build()
            AddLog("🎄 Happy New Year!", COLORS.accent)
        else
            if NY.connection then NY.connection:Disconnect(); NY.connection = nil end
            if NY.root then NY.root:Destroy() end
            NY.root, NY.layer, NY.bulbs = nil, nil, nil
            if NY.before then
                applyColors(NY.before)
            end
        end
    end
end)()

-- ===================== TAB CONTENT =====================
local TAB_CONTENT = {
    Themes = {
        {"section", "New Year"},
        {"toggle", "New Year Theme", function(v) Nav.ny.set(v) end},
        {"button", "Launch Fireworks", function() Nav.ny.fireworks() end},

        {"section", "New Year"},
        {"toggle", "New Year Theme", function(v) Nav.ny.set(v) end},
        {"button", "Launch Fireworks", function() Nav.ny.fireworks() end},

        {"section", "Interface Style"},
        {"button", "Bubble Theme", function() setBubbles(true) end},
        {"button", "Solid Theme", function() setBubbles(false) end},
        
        {"section", "Colors"},
        {"colorpicker", "Accent Color (Buttons, etc.)", COLORS.accent, function(c)
            ui.savedAccentColor = c
            if not ui.rainbow then setAccent(c) end
        end},
        {"colorpicker", "Text Color (Global)", COLORS.text, function(c) setTextColor(c) end},
        {"colorpicker", "Window Background", COLORS.windowBg, function(c) setWindowBackground(c) end},
        {"colorpicker", "Panel Color", COLORS.panel, function(c) setPanel(c) end},
        {"colorpicker", "Panel2 Color", COLORS.panel2, function(c) setPanel2(c) end},
        {"colorpicker", "Scrollbar Color", COLORS.scrollbar, function(c) setScrollbarColor(c) end},

        {"section", "Rainbow Mode"},
        {"toggle", "Rainbow Accent (title, buttons, etc.)", function(v)
            ui.rainbow = v
            if not v then
                setAccent(ui.savedAccentColor or COLORS.accent)
            end
        end},
        {"slider", "Rainbow Speed", 40, 0.4, function(a) ui.rainbowSpeed = a * 2.0 end},

        {"section", "Transparency"},
        {"slider", "Window BG", 0, 0, function(a) setWindowTransparency(a) end},
        {"slider", "TopBar", 0, 0, function(a) setPanel2Transparency(a) end},
        {"slider", "Side Panel", 0, 0, function(a) setPanelTransparency(a) end},
        
        {"section", "Tab Size"},
        {"slider", "Top Tabs Size", 50, 0.5, function(a) updateTextSize("TopTabs", math.floor(8 + a * 16)) end},
        {"slider", "Side Tabs Size", 50, 0.5, function(a) updateTextSize("SideTabs", math.floor(8 + a * 16)) end},
        
        {"section", "Element Size"},
        {"slider", "Copy / Save Buttons Size", 50, 0.5, function(a) updateTextSize("ActionButtons", math.floor(9 + a * 14)) end},
        {"slider", "Regular Buttons Size", 50, 0.5, function(a) updateTextSize("Buttons", math.floor(9 + a * 16)) end},
        {"slider", "Slider Text Size", 50, 0.5, function(a) updateTextSize("Sliders", math.floor(9 + a * 16)) end},
        {"slider", "Input Fields Size", 50, 0.5, function(a) updateTextSize("Inputs", math.floor(8 + a * 14)) end},
        {"slider", "Palette Text Size", 50, 0.5, function(a) updateTextSize("Palettes", math.floor(8 + a * 14)) end},
        {"slider", "Other Text Size", 50, 0.5, function(a) updateTextSize("Labels", math.floor(9 + a * 16)) end},
    },

}

