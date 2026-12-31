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

-- ===================== BUILDER =====================
local function buildPage(page,rows,tabName)
    settingsPage=page; curSection=nil
    for _,r in ipairs(rows) do
        if     r[1]=="section"      then addSection(r[2],tabName)
        elseif r[1]=="toggle"       then addToggle(r[2],r[3])
        elseif r[1]=="button"       then addButton(r[2],r[3])
        elseif r[1]=="slider"       then addSlider(r[2],r[3],r[4],r[5])
        elseif r[1]=="input"        then local b=addInput(r[2],r[3],r[4]);
        elseif r[1]=="colorpicker"  then addColorPicker(r[2],r[3],r[4])
        elseif r[1]=="keybind"      then addKeybind(r[2],r[3],r[4])
        elseif r[1]=="rebind"       then addRebindOnly(r[2],r[3],r[4])
        elseif r[1]=="dropdown"     then addDropdown(r[2],r[3],r[4],r[5])
        end
    end
end

for _,name in ipairs(SIDE_TABS) do
    if Nav.tabPages[name] then buildPage(Nav.tabPages[name],TAB_CONTENT[name] or {},name) end
end

if Nav.topTabBtns[1] then selectTop(Nav.topTabBtns[1].button,Nav.topTabBtns[1].name) end

-- ===================== RESIZE HINT / COLLAPSE TO LOGO =====================
local resizeHint=Instance.new("TextButton",window)
resizeHint.AnchorPoint=Vector2.new(1,1); resizeHint.Position=UDim2.new(1,0,1,0)
resizeHint.Size=UDim2.fromOffset(12,12); resizeHint.BackgroundTransparency=.35
resizeHint.BorderSizePixel=0; resizeHint.Rotation=45; resizeHint.Text=""; resizeHint.AutoButtonColor=false
Track.BG(resizeHint)

local isCollapsed=false
local preCollapseSize, preCollapsePos = nil, nil

-- ===================== TOGGLE COOLDOWN =====================
-- защита от спама: открытие/закрытие/сворачивание/разворачивание меню
-- (любым способом — RightShift, кнопка "-", клик по кружку, мобильная кнопка)
-- не чаще одного раза в TOGGLE_COOLDOWN секунд
local TOGGLE_COOLDOWN = 1.0
local lastToggleTime = 0
local function canToggle()
    local now = os.clock()
    if now - lastToggleTime < TOGGLE_COOLDOWN then
        return false
    end
    lastToggleTime = now
    return true
end

-- small circular bubble shown only while collapsed
local collapseBubble=Instance.new("ImageButton",screenGui)
collapseBubble.Name="DyserCollapseBubble"
collapseBubble.Size=UDim2.fromOffset(54,54)
collapseBubble.BackgroundColor3=COLORS.panel2
collapseBubble.Image=""
collapseBubble.Visible=false
collapseBubble.AutoButtonColor=false
collapseBubble.ZIndex=50
corner(collapseBubble,27)
Track.Panel2BG(collapseBubble)
local collapseStroke=stroke(collapseBubble,COLORS.accent,2,.1)
table.insert(Acc.strokes,collapseStroke)

local collapseLogo=Instance.new("ImageLabel",collapseBubble)
collapseLogo.Size=UDim2.new(0.7,0,0.7,0)
collapseLogo.AnchorPoint=Vector2.new(.5,.5)
collapseLogo.Position=UDim2.fromScale(.5,.5)
collapseLogo.BackgroundTransparency=1
collapseLogo.Image="rbxassetid://85321985213119"
collapseLogo.ScaleType=Enum.ScaleType.Fit

-- вспышка-эффект: расширяется и тает в момент схлопывания/раскрытия/сворачивания меню.
-- Может быть круглой (для кружка/минимизации) или прямоугольной формы окна (для RightShift).
local glowRing=Instance.new("Frame",screenGui)
glowRing.Name="DyserGlowRing"
glowRing.AnchorPoint=Vector2.new(.5,.5)
glowRing.Size=UDim2.fromOffset(40,40)
glowRing.BackgroundTransparency=1
glowRing.BorderSizePixel=0
glowRing.ZIndex=60   -- above the collapsed bubble (ZIndex 50), so the effect is drawn ON the bubble, not behind it
glowRing.Visible=false
local glowCorner=corner(glowRing,1000)
local glowStroke=Instance.new("UIStroke",glowRing)
glowStroke.Color=COLORS.accent
glowStroke.Thickness=3
glowStroke.Transparency=1
table.insert(Acc.strokes, glowStroke)  -- the effect follows the menu accent color (including rainbow)

-- круглая вспышка (кружок, minimize) — центр в точке, размер растёт как квадрат
local function pulseGlow(centerPos, startSize, endSize, duration)
    glowCorner.CornerRadius=UDim.new(0,1000)
    glowRing.Position=UDim2.fromOffset(centerPos.X, centerPos.Y)
    glowRing.Size=UDim2.fromOffset(startSize,startSize)
    glowRing.Visible=true
    glowStroke.Color=COLORS.accent
    glowStroke.Transparency=0.1
    glowStroke.Thickness=4
    TweenService:Create(glowRing,TweenInfo.new(duration,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
        {Size=UDim2.fromOffset(endSize,endSize)}):Play()
    local fade=TweenService:Create(glowStroke,TweenInfo.new(duration,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
        {Transparency=1, Thickness=0.5})
    fade:Play()
    fade.Completed:Connect(function()
        glowRing.Visible=false
    end)
end

-- Window glow (open / close / minimize / restore). It lives INSIDE the window in a clipped host frame, so it is
-- measured in the window's own units: it automatically follows every move / resize / UI scale of the window and can
-- never extend outside the menu frame (an overlay in the ScreenGui could, because its size had to be calculated by hand).
--   "open"  = the outline starts deep inside the window and ripples OUTWARD to the frame edge while fading
--   "close" = the outline starts at the frame edge and collapses INWARD while fading
Nav.wgHost = Instance.new("Frame", window)
Nav.wgHost.Name = "DyserWindowGlowHost"; Nav.wgHost.Size = UDim2.new(1,0,1,0)
Nav.wgHost.BackgroundTransparency = 1; Nav.wgHost.BorderSizePixel = 0
Nav.wgHost.ClipsDescendants = true; Nav.wgHost.Active = false; Nav.wgHost.ZIndex = 100
Nav.wgRing = Instance.new("Frame", Nav.wgHost)
Nav.wgRing.Name = "DyserWindowGlow"; Nav.wgRing.BackgroundTransparency = 1; Nav.wgRing.BorderSizePixel = 0
Nav.wgRing.Active = false; Nav.wgRing.ZIndex = 101; Nav.wgRing.Visible = false
Nav.wgRing.Size = UDim2.new(1,0,1,0)
corner(Nav.wgRing, 10)
Nav.wgStroke = Instance.new("UIStroke", Nav.wgRing)
Nav.wgStroke.Color = COLORS.accent; Nav.wgStroke.Thickness = 3; Nav.wgStroke.Transparency = 1
table.insert(Acc.strokes, Nav.wgStroke)   -- follows the menu accent color (including rainbow)

Nav.playGlow = function(kind, duration)
    Nav.glowToken = (Nav.glowToken or 0) + 1
    local token = Nav.glowToken
    local ring, stroke = Nav.wgRing, Nav.wgStroke
    duration = math.max(duration or .5, .05)
    stroke.Color = COLORS.accent
    ring.Visible = true
    local t0 = os.clock()
    local conn
    conn = RunService.RenderStepped:Connect(function()
        if token ~= Nav.glowToken then conn:Disconnect(); return end   -- a newer effect took over
        local p = math.clamp((os.clock() - t0) / duration, 0, 1)
        local sz = window.AbsoluteSize / math.max(uiScale.Scale, 0.01)  -- window size in its own units
        local minDim = math.max(math.min(sz.X, sz.Y), 8)
        local depth = (kind == "open") and (1 - p) or p                 -- how far inside the window the outline sits
        local inset = math.min(3 + minDim*0.18*depth, minDim/2 - 2)
        ring.Position = UDim2.fromOffset(inset, inset)
        ring.Size = UDim2.new(1, -2*inset, 1, -2*inset)
        if kind == "open" then
            stroke.Transparency = 0.1 + 0.9*p*p
            stroke.Thickness = math.max(0.5, 5 - 4.5*p)
        else
            stroke.Transparency = 0.15 + 0.85*p
            stroke.Thickness = math.max(0.5, 4 - 3.5*p)
        end
        if p >= 1 then
            conn:Disconnect()
            ring.Visible = false
        end
    end)
end

-- open / restore / expand: the outline ripples outward (old arguments are ignored, only the duration is used)
local function pulseGlowRect(a1, a2, a3, a4, duration) Nav.playGlow("open", duration or .6) end

-- close / minimize: the outline collapses inward
local function pulseGlowShrink(a1, a2, a3, a4, duration) Nav.playGlow("close", duration or .5) end

-- AbsolutePosition and Position are NOT in the same coordinate space here: the menu's ScreenGui ignores the GUI inset, but
-- AbsolutePosition is measured from below Roblox's top bar, so  Position-space Y = AbsolutePosition.Y + inset  (the original
-- custom-cursor code relies on the same fact). Anything placed with Position (effects, the bubble) must therefore NOT be
-- computed from AbsolutePosition, otherwise it ends up one top-bar height too high.
Nav.guiInset = function()
    local ok, v = pcall(function() return game:GetService("GuiService"):GetGuiInset().Y end)
    return (ok and type(v) == "number") and v or 0
end
-- center of the collapsed bubble (its final size is 54x54), taken from its Position so it always matches where it is drawn
Nav.bubbleCenter = function()
    local pos, ss = collapseBubble.Position, screenGui.AbsoluteSize
    return Vector2.new(pos.X.Scale * ss.X + pos.X.Offset + 27, pos.Y.Scale * ss.Y + pos.Y.Offset + 27)
end

local function expandFromBubble()
    isCollapsed=false
    playsfx("open")

    -- зелёная вспышка-кольцо точно по центру кружка в момент его исчезновения
    pulseGlow(Nav.bubbleCenter(), 54, 130, .5)

    -- 1. пузырь медленно "сжимается" и тает, лого прокручивается напоследок
    local shrink = TweenService:Create(collapseBubble, TweenInfo.new(.32,Enum.EasingStyle.Quad,Enum.EasingDirection.In),
        {Size=UDim2.fromOffset(14,14), BackgroundTransparency=1})
    local fadeStroke = TweenService:Create(collapseStroke, TweenInfo.new(.32,Enum.EasingStyle.Quad,Enum.EasingDirection.In),
        {Transparency=1})
    local spinOut = TweenService:Create(collapseLogo, TweenInfo.new(.32,Enum.EasingStyle.Quad,Enum.EasingDirection.In),
        {Rotation=collapseLogo.Rotation+120, ImageTransparency=1})
    shrink:Play(); fadeStroke:Play(); spinOut:Play()
    shrink.Completed:Wait()

    -- зелёная вспышка размером с будущее окно, растёт из левого верхнего угла —
    -- такой же эффект, как при обычном открытии меню, а не круглый
    local restoreSize = isMin and UDim2.new((preCollapseSize or fullSize).X.Scale,(preCollapseSize or fullSize).X.Offset,0,30) or (preCollapseSize or fullSize)
    local finalPosForGlow = preCollapsePos or window.Position
    local glowW = restoreSize.X.Scale * screenGui.AbsoluteSize.X + restoreSize.X.Offset
    local glowH = restoreSize.Y.Scale * screenGui.AbsoluteSize.Y + restoreSize.Y.Offset
    local glowX = finalPosForGlow.X.Scale * screenGui.AbsoluteSize.X + finalPosForGlow.X.Offset
    local glowY = finalPosForGlow.Y.Scale * screenGui.AbsoluteSize.Y + finalPosForGlow.Y.Offset
    pulseGlowRect(Vector2.new(glowX, glowY), Vector2.new(0,0), glowW, glowH, .65)

    collapseBubble.Visible=false
    collapseLogo.Rotation=0
    collapseLogo.ImageTransparency=0
    collapseBubble.BackgroundTransparency=0
    collapseStroke.Transparency=.1

    -- 2. окно появляется из той же точки, маленьким и полностью прозрачным
    window.Visible=true
    window.Size=UDim2.fromOffset(40,40)
    window.Position=collapseBubble.Position
    window.BackgroundTransparency=1
    if windowStroke then windowStroke.Transparency=1 end
    topBar.BackgroundTransparency=1
    local savedBodyTransp = body.BackgroundTransparency
    body.BackgroundTransparency=1

    if not isMin then
        body.Visible=true
    end

    -- 3. растягиваем окно и одновременно проявляем его и контент внутри — медленно и мягко, без рывка
    TweenService:Create(window,TweenInfo.new(.75,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),
        {Size=restoreSize, Position=preCollapsePos or window.Position, BackgroundTransparency=0}):Play()
    if windowStroke then
        TweenService:Create(windowStroke,TweenInfo.new(.65,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
            {Transparency=.35}):Play()
    end
    -- контент проявляется чуть позже самого окна — лёгкая "задержка слоями"
    task.delay(.25, function()
        if topBar and topBar.Parent then
            TweenService:Create(topBar,TweenInfo.new(.45,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{BackgroundTransparency=0}):Play()
        end
        if body and body.Parent then
            TweenService:Create(body,TweenInfo.new(.45,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{BackgroundTransparency=savedBodyTransp}):Play()
        end
    end)
end

local function collapseToCircle()
    isCollapsed=true
    preCollapseSize=window.Size
    preCollapsePos=window.Position
    playsfx("click")

    -- 1. контент гаснет первым (медленный "выдох"), окно следом сжимается
    local savedBodyTransp = body.BackgroundTransparency
    TweenService:Create(topBar,TweenInfo.new(.3,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{BackgroundTransparency=1}):Play()
    TweenService:Create(body,TweenInfo.new(.3,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{BackgroundTransparency=1}):Play()
    task.wait(.1)

    -- заметный "вдох" перед сжатием для пружинистости
    local punch = TweenService:Create(window, TweenInfo.new(.15,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
        {Size=UDim2.new(preCollapseSize.X.Scale,preCollapseSize.X.Offset+8,preCollapseSize.Y.Scale,preCollapseSize.Y.Offset+6)})
    punch:Play(); punch.Completed:Wait()

    local shrink=TweenService:Create(window,TweenInfo.new(.6,Enum.EasingStyle.Quint,Enum.EasingDirection.In),
        {Size=UDim2.fromOffset(40,40), BackgroundTransparency=1})
    if windowStroke then
        TweenService:Create(windowStroke,TweenInfo.new(.4,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{Transparency=1}):Play()
    end
    shrink:Play()
    shrink.Completed:Wait()
    window.Visible=false
    window.BackgroundTransparency=0
    topBar.BackgroundTransparency=0
    body.BackgroundTransparency=savedBodyTransp
    if windowStroke then windowStroke.Transparency=.35 end

    -- 2. пузырь появляется на том же месте: маленький+прозрачный → растёт с лёгким overshoot, лого крутится при появлении
    do  -- same coordinate space as Position (see Nav.guiInset above), as pure offsets because the bubble drag code works with offsets
        local wp, ss = window.Position, screenGui.AbsoluteSize
        collapseBubble.Position=UDim2.fromOffset(wp.X.Scale*ss.X + wp.X.Offset, wp.Y.Scale*ss.Y + wp.Y.Offset)
    end
    collapseBubble.Size=UDim2.fromOffset(10,10)
    collapseBubble.BackgroundTransparency=1
    collapseBubble.Visible=true
    collapseStroke.Transparency=1
    collapseLogo.Rotation=-100
    collapseLogo.ImageTransparency=1

    -- зелёная вспышка-кольцо точно по центру того места, где появится кружок
    -- (финальный размер кружка 54x54, поэтому центр = позиция + 27)
    pulseGlow(Nav.bubbleCenter(), 54, 140, .6)

    TweenService:Create(collapseBubble,TweenInfo.new(.55,Enum.EasingStyle.Back,Enum.EasingDirection.Out),
        {Size=UDim2.fromOffset(54,54), BackgroundTransparency=0}):Play()
    TweenService:Create(collapseStroke,TweenInfo.new(.55,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
        {Transparency=.1}):Play()
    TweenService:Create(collapseLogo,TweenInfo.new(.6,Enum.EasingStyle.Back,Enum.EasingDirection.Out),
        {Rotation=0, ImageTransparency=0}):Play()
end

resizeHint.MouseButton1Click:Connect(function()
    if not isCollapsed and canToggle() then collapseToCircle() end
end)

-- allow dragging the little bubble around the screen while collapsed
local bubbleDragging,bubbleDragStart,bubbleStartPos=false,nil,nil
local bubbleDidDrag=false
local BUBBLE_DRAG_THRESHOLD=4 -- pixels of movement before it counts as a drag, not a click

collapseBubble.MouseButton1Click:Connect(function()
    if isCollapsed and not bubbleDidDrag and canToggle() then expandFromBubble() end
end)

collapseBubble.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
        bubbleDragging=true; bubbleDidDrag=false; bubbleDragStart=i.Position; bubbleStartPos=collapseBubble.Position
    end
end)
collapseBubble.InputEnded:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
        bubbleDragging=false
    end
end)
table.insert(scriptConnections, UserInputService.InputChanged:Connect(function(i)
    if bubbleDragging and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then
        local delta=i.Position-bubbleDragStart
        if not bubbleDidDrag and (math.abs(delta.X)>BUBBLE_DRAG_THRESHOLD or math.abs(delta.Y)>BUBBLE_DRAG_THRESHOLD) then
            bubbleDidDrag=true
        end
        collapseBubble.Position=UDim2.fromOffset(bubbleStartPos.X.Offset+delta.X, bubbleStartPos.Y.Offset+delta.Y)
    end
end))

-- ===================== CLOSE =====================
table.insert(scriptConnections,closeBtn.MouseButton1Click:Connect(function()
    playsfx("click"); UserInputService.MouseIconEnabled = true
    for _,c in ipairs(scriptConnections) do if c and c.Connected then c:Disconnect() end end
    table.clear(scriptConnections)
    if screenGui then screenGui:Destroy() end
end))

-- ===================== MAXIMIZE (removed — kept as inert constant for downstream code) =====================
local isMaxed=false
local preMaxSize, preMaxPos = nil, nil

local function applyMaximizedSize()
    -- no-op: maximize feature removed
end

screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyMaximizedSize)

-- ===================== MINIMIZE =====================
fullSize=window.Size; local fullMin=szLim.MinSize; isMin=false
local _minimizeGen = 0
minimizeBtn.MouseButton1Click:Connect(function()
    if not canToggle() then return end
    playsfx("click")
    if isMin then
        isMin=false; body.Visible=true; szLim.MinSize=fullMin
        _minimizeGen = _minimizeGen + 1
        minimizeBtn.Text="-"
        -- restore to maximized size if it was maximized before minimizing,
        -- otherwise restore to its normal pre-minimize size
        local restoreSize
        if isMaxed then
            local sz = screenGui.AbsoluteSize
            restoreSize = UDim2.fromOffset(sz.X, sz.Y)
            window.Position = UDim2.fromOffset(0,0)
        else
            restoreSize = fullSize
        end
        -- зелёная вспышка размером с окно, растёт из левого верхнего угла, в момент восстановления из мини-полоски
        local rw = restoreSize.X.Scale * screenGui.AbsoluteSize.X + restoreSize.X.Offset
        local rh = restoreSize.Y.Scale * screenGui.AbsoluteSize.Y + restoreSize.Y.Offset
        pulseGlowRect(Vector2.new(window.AbsolutePosition.X, window.AbsolutePosition.Y), Vector2.new(0,0), rw, rh, .5)
        TweenService:Create(window,TweenInfo.new(.6,Enum.EasingStyle.Quint,Enum.EasingDirection.Out), {Size=restoreSize}):Play()
        TweenService:Create(minimizeBtn,TweenInfo.new(.35),{TextColor3=COLORS.text}):Play()
    else
        isMin=true; minimizeBtn.Text="□"
        TweenService:Create(minimizeBtn,TweenInfo.new(.25),{TextColor3=COLORS.accent}):Play()
        local shrinkWidth = isMaxed and screenGui.AbsoluteSize.X or fullSize.X.Offset
        -- зелёная вспышка "собирается" из полного размера окна в точку у левого верхнего угла —
        -- эффект стягивания/сборки, синхронный со сжатием самого окна в полоску
        pulseGlowShrink(nil, nil, nil, nil, .85)
        local shrink=TweenService:Create(window,TweenInfo.new(.55,Enum.EasingStyle.Quint,Enum.EasingDirection.In), {Size=UDim2.fromOffset(shrinkWidth,30)})
        local savedBodyTransp = body.BackgroundTransparency
        body.BackgroundColor3=COLORS.windowBg
        TweenService:Create(body,TweenInfo.new(.3),{BackgroundTransparency=math.clamp(savedBodyTransp+.5,0,1)}):Play()
        _minimizeGen = _minimizeGen + 1
        local myGen = _minimizeGen
        task.delay(.3,function()
            if myGen ~= _minimizeGen then return end -- state changed (un-minimized/maximized) while waiting
            body.Visible=false; body.BackgroundTransparency=savedBodyTransp
            szLim.MinSize=Vector2.new(fullMin.X,30)
            shrink:Play()
        end)
    end
end)

-- ===================== MAXIMIZE (removed) =====================

-- ===================== DRAG =====================
-- The window is moved with closed-loop correction: every frame we compare where it SHOULD be (where it was when grabbed
-- + how far the mouse has moved since) with where it ACTUALLY is (AbsolutePosition) and nudge Position by the difference.
-- Only mouse DELTAS are used, so the result does not depend on the screen inset, the UI scale or the coordinate space,
-- and the window stays exactly under the cursor at the point where you grabbed it.
-- (all drag state lives in one table to save local variables: the main chunk is close to the 200-local limit)
local drag = { on = false, gain = 1 }
-- current pointer position: the finger that started the drag (touch) or the mouse
drag.point = function()
    if drag.touch then return Vector2.new(drag.touch.Position.X, drag.touch.Position.Y) end
    return UserInputService:GetMouseLocation()
end
table.insert(scriptConnections,topBar.InputBegan:Connect(function(i)
    local t = i.UserInputType
    if t==Enum.UserInputType.MouseButton1 or t==Enum.UserInputType.Touch then
        drag.on=true; drag.touch=(t==Enum.UserInputType.Touch) and i or nil
        drag.mouse0=drag.point(); drag.win0=window.AbsolutePosition
        drag.gain=1; drag.lastDelta=nil; drag.lastAbs=nil
    end
end))
table.insert(scriptConnections,UserInputService.InputEnded:Connect(function(i)
    local t = i.UserInputType
    if t==Enum.UserInputType.MouseButton1 or (t==Enum.UserInputType.Touch and i==drag.touch) then drag.on=false; drag.touch=nil end
end))
table.insert(scriptConnections,RunService.RenderStepped:Connect(function()
    if not drag.on or not drag.mouse0 then return end
    local screenSize = screenGui.AbsoluteSize
    local winSize = window.AbsoluteSize
    local want = drag.win0 + (drag.point() - drag.mouse0)
    -- where the window may go. Normally it must stay fully on screen. With Nav.allowOffscreen it may be pushed partly outside
    -- the screen (left / right / bottom), but a strip of Nav.offscreenMargin always stays visible and the top bar never goes
    -- above the top edge, so the window can always be grabbed back. It is never snapped if it started outside the range.
    local minX, maxX, minY, maxY
    if Nav.allowOffscreen then
        local keep = (Nav.offscreenMargin or 40) * uiScale.Scale
        minX, maxX = keep - winSize.X, screenSize.X - keep
        minY, maxY = 0, screenSize.Y - keep - Nav.guiInset()
    else
        minX, maxX = 0, math.max(0, screenSize.X - winSize.X)
        minY, maxY = 0, math.max(0, screenSize.Y - winSize.Y - Nav.guiInset())
    end
    want = Vector2.new(
        math.clamp(want.X, math.min(minX, drag.win0.X), math.max(maxX, drag.win0.X)),
        math.clamp(want.Y, math.min(minY, drag.win0.Y), math.max(maxY, drag.win0.Y)))
    local nowAbs = window.AbsolutePosition
    -- learn how many absolute pixels the window really moves per 1 unit of Position offset
    -- (exactly 1 normally; measured here so the drag stays correct even if the UI scale also scales the offset)
    if drag.lastDelta and drag.lastAbs and drag.lastDelta.Magnitude > 4 then
        local ratio = (nowAbs - drag.lastAbs).Magnitude / drag.lastDelta.Magnitude
        if ratio > 0.2 and ratio < 5 then drag.gain = ratio end
    end
    local err = want - nowAbs
    if err.Magnitude < 0.5 then drag.lastDelta = nil; return end
    local delta = err / drag.gain
    local pos = window.Position
    window.Position = UDim2.new(pos.X.Scale, pos.X.Offset + delta.X, pos.Y.Scale, pos.Y.Offset + delta.Y)
    drag.lastDelta, drag.lastAbs = delta, nowAbs
end))

-- ===================== TOGGLE KEY =====================
table.insert(scriptConnections,UserInputService.InputBegan:Connect(function(input,proc)
    if input.UserInputType==Enum.UserInputType.MouseButton1 and cur.inside then cursorPulse() end
    if input.UserInputType~=Enum.UserInputType.Keyboard then return end
    if input.KeyCode==Enum.KeyCode.Delete then
        if not screenGui or not screenGui.Parent then return end
        for _,c in ipairs(scriptConnections) do if c and c.Connected then c:Disconnect() end end
        table.clear(scriptConnections)
        local killTween=TweenService:Create(window,TweenInfo.new(.35,Enum.EasingStyle.Back,Enum.EasingDirection.In),
            {Size=UDim2.new(0,0,0,0),Position=UDim2.new(MENU_POS.x+MENU_SIZE.x/2,0,MENU_POS.y+MENU_SIZE.y/2,0)})
        UserInputService.MouseIconEnabled = true
        killTween:Play(); killTween.Completed:Wait()
        if screenGui then screenGui:Destroy() end
        return
    end
    if TOGGLE_KEY and input.KeyCode==TOGGLE_KEY then
        if not screenGui or not screenGui.Parent then return end
        if not canToggle() then return end
        if isCollapsed then
            -- меню свёрнуто в кружок: RightShift прячет/показывает именно кружок, круглым эффектом
            if collapseBubble.Visible then
                pulseGlow(Nav.bubbleCenter(), 54, 120, .5)
                local t=TweenService:Create(collapseBubble,TweenInfo.new(.3,Enum.EasingStyle.Quad,Enum.EasingDirection.In),
                    {Size=UDim2.fromOffset(10,10), BackgroundTransparency=1})
                TweenService:Create(collapseStroke,TweenInfo.new(.3,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{Transparency=1}):Play()
                TweenService:Create(collapseLogo,TweenInfo.new(.3,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{ImageTransparency=1}):Play()
                t:Play(); t.Completed:Wait()
                collapseBubble.Visible=false
            else
                collapseBubble.Visible=true
                collapseBubble.Size=UDim2.fromOffset(10,10)
                collapseBubble.BackgroundTransparency=1
                collapseStroke.Transparency=1
                collapseLogo.ImageTransparency=1
                -- центр считаем по ФИНАЛЬНОМУ размеру кружка (54x54), а не по
                -- временному стартовому (10x10) — иначе вспышка окажется не на месте
                pulseGlow(Nav.bubbleCenter(), 54, 120, .5)
                TweenService:Create(collapseBubble,TweenInfo.new(.4,Enum.EasingStyle.Back,Enum.EasingDirection.Out),
                    {Size=UDim2.fromOffset(54,54), BackgroundTransparency=0}):Play()
                TweenService:Create(collapseStroke,TweenInfo.new(.4,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Transparency=.1}):Play()
                TweenService:Create(collapseLogo,TweenInfo.new(.4,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{ImageTransparency=0}):Play()
                playsfx("open")
            end
            return
        end
        if screenGui.Enabled then
            -- зелёная вспышка размером с менюшку, растёт из левого верхнего угла окна
            pulseGlowShrink(nil, nil, nil, nil, .5)
            local t=TweenService:Create(window,TweenInfo.new(.55,Enum.EasingStyle.Quint,Enum.EasingDirection.In),
             {Size=UDim2.new(MENU_SIZE.x,0,0,0),Position=UDim2.new(MENU_POS.x,0,MENU_POS.y+.1,0)})
            t:Play(); t.Completed:Wait(); screenGui.Enabled=false
            UserInputService.MouseIconEnabled=true; if cur.hide then cur.hide() end
        else
            local tgt
            if isMin then
                -- minimized takes visual priority; width matches whatever
                -- state (maximized or normal) it was minimized from
                szLim.MinSize=Vector2.new(fullMin.X,30)
                local w = isMaxed and screenGui.AbsoluteSize.X or fullSize.X.Offset
                tgt = UDim2.fromOffset(w,30)
            elseif isMaxed then
                local sz = screenGui.AbsoluteSize
                szLim.MaxSize=Vector2.new(math.huge,math.huge)
                szLim.MinSize=fullMin
                tgt = UDim2.fromOffset(sz.X, sz.Y)
            else
                szLim.MinSize=fullMin
                tgt = fullSize
            end
            screenGui.Enabled=true
            window.Size=UDim2.new(MENU_SIZE.x,0,0,0); window.Position=UDim2.new(MENU_POS.x,0,MENU_POS.y+.1,0)
            -- зелёная вспышка размером с менюшку в момент открытия по RightShift
            -- считаем центр по ФИНАЛЬНОЙ позиции/размеру окна, а не по текущему (схлопнутому в полоску) состоянию
            local finalPos = (isMaxed and not isMin) and UDim2.fromOffset(0,0) or UDim2.new(MENU_POS.x,0,MENU_POS.y,0)
            local tgtW = tgt.X.Scale * screenGui.AbsoluteSize.X + tgt.X.Offset
            local tgtH = tgt.Y.Scale * screenGui.AbsoluteSize.Y + tgt.Y.Offset
            local finalX = finalPos.X.Scale * screenGui.AbsoluteSize.X + finalPos.X.Offset
            local finalY = finalPos.Y.Scale * screenGui.AbsoluteSize.Y + finalPos.Y.Offset
            pulseGlowRect(Vector2.new(finalX, finalY), Vector2.new(0,0), tgtW, tgtH, .7)
            TweenService:Create(window,TweenInfo.new(.75,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),
                {Size=tgt,Position=finalPos}):Play()
            playsfx("open")
        end
        return
    end
    if waitingBind then
        local newKey = (input.KeyCode==Enum.KeyCode.Escape or input.KeyCode==Enum.KeyCode.Backspace) and nil or input.KeyCode
        if waitingBind.isRebindOnly and waitingBind.setKey then
            waitingBind.setKey(newKey)
        else
            waitingBind.keyCode=newKey
            waitingBind.button.Text=newKey and newKey.Name or "None"
        end
        waitingBind=nil; return
    end
    if proc then return end
    for _,b in ipairs(keybinds) do if not b.isRebindOnly and b.keyCode==input.KeyCode and b.setActive then b.setActive(not b.active) end end
end))

-- ===================== [CROSSPLATFORM] MOBILE BUTTON =====================
;(function()
if UserInputService.TouchEnabled then
    local mobileToggleBtn = Instance.new("TextButton", screenGui)
    mobileToggleBtn.Name = "DyserMobileToggle"
    mobileToggleBtn.Size = UDim2.fromOffset(50, 50)
    mobileToggleBtn.Position = UDim2.new(0, 15, 0, 120) 
    mobileToggleBtn.BackgroundColor3 = COLORS.panel2
    mobileToggleBtn.Text = MENU_NAME; mobileToggleBtn.TextScaled = true
    mobileToggleBtn.TextColor3 = COLORS.accent
    mobileToggleBtn.Font = FONTS.bold
    mobileToggleBtn.TextSize = 11
    mobileToggleBtn.ZIndex = 10005
    mobileToggleBtn.Active = true
    
    local btnCorner = Instance.new("UICorner", mobileToggleBtn)
    btnCorner.CornerRadius = UDim.new(0, 10)
    
    local btnStroke = Instance.new("UIStroke", mobileToggleBtn)
    btnStroke.Color = COLORS.accent
    btnStroke.Thickness = 1.5
    btnStroke.Transparency = 0.2
    
    table.insert(Acc.texts, mobileToggleBtn)
    table.insert(Acc.strokes, btnStroke)
    
    local draggingBtn, dragBtnInput, dragBtnStart, startBtnPos
    mobileToggleBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            draggingBtn = true; dragBtnStart = input.Position; startBtnPos = mobileToggleBtn.Position
            input.Changed:Connect(function() if input.UserInputState == Enum.UserInputState.End then draggingBtn = false end end)
        end
    end)
    
    mobileToggleBtn.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement then dragBtnInput = input end
    end)
    
    UserInputService.InputChanged:Connect(function(input)
        if input == dragBtnInput and draggingBtn then
            local delta = input.Position - dragBtnStart
            mobileToggleBtn.Position = UDim2.new(startBtnPos.X.Scale, startBtnPos.X.Offset + delta.X, startBtnPos.Y.Scale, startBtnPos.Y.Offset + delta.Y)
        end
    end)

    mobileToggleBtn.MouseButton1Click:Connect(function()
        if not screenGui or not screenGui.Parent then return end
        if not canToggle() then return end
        if screenGui.Enabled then
            -- зелёная вспышка размером с менюшку в момент закрытия (мобильная кнопка)
            pulseGlowShrink(nil, nil, nil, nil, .5)
            local t=TweenService:Create(window,TweenInfo.new(.55,Enum.EasingStyle.Quint,Enum.EasingDirection.In),
             {Size=UDim2.new(MENU_SIZE.x,0,0,0),Position=UDim2.new(MENU_POS.x,0,MENU_POS.y+.1,0)})
            t:Play(); t.Completed:Wait(); screenGui.Enabled=false
            UserInputService.MouseIconEnabled=true; if cur.hide then cur.hide() end
        else
            local tgt
            if isMaxed then
                local sz = screenGui.AbsoluteSize
                szLim.MaxSize=Vector2.new(math.huge,math.huge)
                szLim.MinSize=fullMin
                tgt = UDim2.fromOffset(sz.X, sz.Y)
            elseif isMin then
                szLim.MinSize=Vector2.new(fullMin.X,30)
                tgt = UDim2.new(fullSize.X.Scale,fullSize.X.Offset,0,30)
            else
                szLim.MinSize=fullMin
                tgt = fullSize
            end
            screenGui.Enabled=true
            window.Size=UDim2.new(MENU_SIZE.x,0,0,0); window.Position=UDim2.new(MENU_POS.x,0,MENU_POS.y+.1,0)
            -- зелёная вспышка размером с менюшку в момент открытия (мобильная кнопка)
            local finalPos = isMaxed and UDim2.fromOffset(0,0) or UDim2.new(MENU_POS.x,0,MENU_POS.y,0)
            local tgtW = tgt.X.Scale * screenGui.AbsoluteSize.X + tgt.X.Offset
            local tgtH = tgt.Y.Scale * screenGui.AbsoluteSize.Y + tgt.Y.Offset
            local finalX = finalPos.X.Scale * screenGui.AbsoluteSize.X + finalPos.X.Offset
            local finalY = finalPos.Y.Scale * screenGui.AbsoluteSize.Y + finalPos.Y.Offset
            pulseGlowRect(Vector2.new(finalX, finalY), Vector2.new(0,0), tgtW, tgtH, .7)
            TweenService:Create(window,TweenInfo.new(.75,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),
                {Size=tgt,Position=finalPos}):Play()
            playsfx("open")
        end
    end)
end
end)()

-- ===================== DOCK "<" (side tab that reopens the menu, scaled for 4K) =====================
-- When the menu is hidden (RightShift, mobile button, or the collapsed bubble hidden), a "<" tab appears on the right screen edge and reopens it.
-- The tab lives in a separate ScreenGui because screenGui.Enabled=false hides everything inside it.
-- Everything is wrapped in a function so it doesn't use up the main chunk's local registers (Luau limit).
;(function()
    local oldDock = playerGui:FindFirstChild("DyserDock"); if oldDock then oldDock:Destroy() end

    -- separate ScreenGui for the tab
    local dockGui = Instance.new("ScreenGui")
    dockGui.Name = "DyserDock"; dockGui.IgnoreGuiInset = true; dockGui.ResetOnSpawn = false
    dockGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    dockGui.DisplayOrder = 2147483647
    dockGui.Parent = playerGui

    local TAB_W, TAB_H = 26, 72
    local tab = Instance.new("TextButton")
    tab.Name = "DockTab"; tab.AnchorPoint = Vector2.new(1,.5); tab.Position = UDim2.new(1.05,0,.5,0)
    tab.Size = UDim2.fromOffset(TAB_W,TAB_H); tab.BackgroundColor3 = COLORS.panel2; tab.BorderSizePixel = 0
    tab.Text = "<"; tab.Font = FONTS.bold; tab.TextSize = 22; tab.TextColor3 = COLORS.accent
    tab.AutoButtonColor = false; tab.Visible = false; tab.Parent = dockGui
    corner(tab,8)
    local tabStroke = stroke(tab,COLORS.accent,1.5,.2)
    table.insert(Acc.strokes,tabStroke); table.insert(Acc.texts,tab)

    -- scale for the resolution: 1080p = x1, 1440p = x1.33, 4K (3840x2160) = x2
    local tabScale = Instance.new("UIScale",tab)
    local function rescale()
        local s = dockGui.AbsoluteSize
        if s.X == 0 or s.Y == 0 then return end
        tabScale.Scale = math.clamp(math.min(s.X/1920, s.Y/1080), 1, 3)
    end
    dockGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale); rescale()

    -- the tab is visible only while the main menu is hidden (by any means: RightShift, mobile button)
    local function syncTab()
        -- show the tab if the menu is fully hidden OR it is collapsed into the bubble and the bubble itself is hidden (RightShift)
        local shouldShow = screenGui.Parent ~= nil
            and (not screenGui.Enabled or (isCollapsed and not collapseBubble.Visible))
        if shouldShow and not tab.Visible then
            tab.Position = UDim2.new(1.05,0,.5,0); tab.Visible = true
            TweenService:Create(tab,TweenInfo.new(.45,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),
                {Position=UDim2.new(1,0,.5,0)}):Play()
        elseif not shouldShow and tab.Visible then
            tab.Visible = false
        end
    end
    screenGui:GetPropertyChangedSignal("Enabled"):Connect(syncTab)
    collapseBubble:GetPropertyChangedSignal("Visible"):Connect(syncTab)
    -- closing with "x" or Delete destroys the menu — remove the tab together with it
    screenGui.Destroying:Connect(function() if dockGui then dockGui:Destroy() end end)

    tab.MouseEnter:Connect(function()
        TweenService:Create(tab,TweenInfo.new(.15),{Size=UDim2.fromOffset(TAB_W+8,TAB_H)}):Play()
    end)
    tab.MouseLeave:Connect(function()
        TweenService:Create(tab,TweenInfo.new(.15),{Size=UDim2.fromOffset(TAB_W,TAB_H)}):Play()
    end)

    -- reopen the menu (same animation as RightShift)
    local function openMenu()
        if not screenGui or not screenGui.Parent then return end
        if isCollapsed then
            -- the menu was collapsed into the bubble and the bubble is hidden: bring the bubble back and expand the menu right away
            if collapseBubble.Visible then return end
            collapseBubble.Size=UDim2.fromOffset(54,54); collapseBubble.BackgroundTransparency=0
            collapseStroke.Transparency=.1; collapseLogo.ImageTransparency=0; collapseLogo.Rotation=0
            collapseBubble.Visible=true
            expandFromBubble()
            return
        end
        if screenGui.Enabled then return end
        local tgt
        if isMin then
            szLim.MinSize=Vector2.new(fullMin.X,30)
            local w = isMaxed and screenGui.AbsoluteSize.X or fullSize.X.Offset
            tgt = UDim2.fromOffset(w,30)
        elseif isMaxed then
            local sz = screenGui.AbsoluteSize
            szLim.MaxSize=Vector2.new(math.huge,math.huge)
            szLim.MinSize=fullMin
            tgt = UDim2.fromOffset(sz.X, sz.Y)
        else
            szLim.MinSize=fullMin
            tgt = fullSize
        end
        screenGui.Enabled=true
        window.Size=UDim2.new(MENU_SIZE.x,0,0,0); window.Position=UDim2.new(MENU_POS.x,0,MENU_POS.y+.1,0)
        local finalPos = (isMaxed and not isMin) and UDim2.fromOffset(0,0) or UDim2.new(MENU_POS.x,0,MENU_POS.y,0)
        local tgtW = tgt.X.Scale * screenGui.AbsoluteSize.X + tgt.X.Offset
        local tgtH = tgt.Y.Scale * screenGui.AbsoluteSize.Y + tgt.Y.Offset
        local finalX = finalPos.X.Scale * screenGui.AbsoluteSize.X + finalPos.X.Offset
        local finalY = finalPos.Y.Scale * screenGui.AbsoluteSize.Y + finalPos.Y.Offset
        pulseGlowRect(Vector2.new(finalX, finalY), Vector2.new(0,0), tgtW, tgtH, .7)
        TweenService:Create(window,TweenInfo.new(.75,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),
            {Size=tgt,Position=finalPos}):Play()
        playsfx("open")
    end

    tab.MouseButton1Click:Connect(function()
        if not canToggle() then return end
        openMenu()
    end)
end)()

-- ===================== MENU SIZE (used by the three buttons in Settings > Menu Size) =====================
-- mult is a multiplier on top of the automatic scale (1 = normal). The menu stays on screen and is re-centered.
Nav.setMenuSize = function(mult)
    if isMaxed then return end   -- a maximized window already fills the screen
    Nav.sizeBoost = mult
    autoScaleUI()   -- recalculates the scale and the centered position (MENU_POS) using the multiplier
    if Nav.refreshDevice then Nav.refreshDevice() end
    -- smoothly move the window to its new center (if the menu is minimized to a strip, keep its vertical position)
    local target = isMin and UDim2.new(MENU_POS.x,0,window.Position.Y.Scale,window.Position.Y.Offset)
        or UDim2.new(MENU_POS.x,0,MENU_POS.y,0)
    TweenService:Create(window,TweenInfo.new(.3,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Position=target}):Play()
    -- if the screen is too small for the asked size, say what was really applied
    local eff = Nav.effectiveBoost or mult
    if math.abs(eff - mult) > 0.02 then
        AddLog(string.format("Menu size: x%s (limited by the screen to x%.2f)", tostring(mult), eff), COLORS.accent)
    else
        AddLog("Menu size: x"..tostring(mult), COLORS.accent)
    end
end

-- ===================== KEEP ON SCREEN (after rotation / window resize) =====================
Nav.keepOnScreen = function()
    if not screenGui or not screenGui.Parent or not window.Visible or isMaxed or isCollapsed then return end
    local screenSize = screenGui.AbsoluteSize
    local pos, size = window.AbsolutePosition, window.AbsoluteSize
    local x, y
    if Nav.allowOffscreen then
        -- off-screen dragging is allowed: only make sure a strip of the menu (and its top bar) is still reachable
        local keep = (Nav.offscreenMargin or 40) * uiScale.Scale
        x = math.clamp(pos.X, keep - size.X, math.max(keep - size.X, screenSize.X - keep))
        y = math.clamp(pos.Y, 0, math.max(0, screenSize.Y - keep - Nav.guiInset()))
    else
        x = math.clamp(pos.X, 0, math.max(0, screenSize.X - size.X))
        y = math.clamp(pos.Y, 0, math.max(0, screenSize.Y - size.Y - Nav.guiInset()))
    end
    if math.abs(x - pos.X) < 1 and math.abs(y - pos.Y) < 1 then return end
    local p = window.Position
    TweenService:Create(window, TweenInfo.new(.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        {Position = UDim2.new(p.X.Scale, p.X.Offset + (x - pos.X), p.Y.Scale, p.Y.Offset + (y - pos.Y))}):Play()
end

-- ===================== REJOIN (Settings > Server > Rejoin) =====================
-- Rejoins the same server when other players are in it; if you are alone there, joins a fresh server of the same place.
Nav.rejoin = function()
    if Nav.rejoining then return end
    Nav.rejoining = true
    local Players = game:GetService("Players")
    local TeleportService = game:GetService("TeleportService")
    AddLog("Rejoining...", COLORS.accent)
    local ok, err = pcall(function()
        if #Players:GetPlayers() <= 1 then
            TeleportService:Teleport(game.PlaceId, Players.LocalPlayer)
        else
            TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, Players.LocalPlayer)
        end
    end)
    if not ok then
        AddLog("Rejoin failed: "..tostring(err), COLORS.pink)
        Nav.rejoining = false   -- allow another try (teleport can fail, e.g. inside Studio)
    else
        task.delay(10, function() Nav.rejoining = false end)   -- teleport started; unlock again if we are still here
    end
end


-- ===================== STARTUP =====================
spawn(function()
    local notif=Instance.new("Frame",screenGui)
    notif.Size=UDim2.fromOffset(250,60); notif.Position=UDim2.new(1,-260,0,20)
    notif.BackgroundColor3=COLORS.panel2; notif.BackgroundTransparency=1; corner(notif,8)
    Track.Stroke(stroke(notif,COLORS.accent,1,0))
    gradient(notif,Color3.fromRGB(20,20,21),Color3.fromRGB(5,5,5),90)
    local tl=Instance.new("Frame",notif); tl.Size=UDim2.new(1,0,0,2); tl.BackgroundColor3=COLORS.accentDk; tl.BorderSizePixel=0
    local nt=label(notif,"TextLabel",{Size=UDim2.new(1,0,1,-8),Text="Loading "..MENU_NAME,TextSize=18,Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Center,TextTransparency=1})
    pad(nt,0,0,2)
    local pbg=Instance.new("Frame",notif); pbg.Size=UDim2.new(1,-10,0,4); pbg.Position=UDim2.fromOffset(5,52); pbg.BackgroundColor3=Color3.fromRGB(30,30,30); pbg.BorderSizePixel=0; corner(pbg,2)
    local pf=Instance.new("Frame",pbg); pf.Size=UDim2.new(1,0,1,0); pf.BackgroundColor3=COLORS.accent; pf.BorderSizePixel=0; corner(pf,2)
    TweenService:Create(notif,TweenInfo.new(.4,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{BackgroundTransparency=0}):Play()
    TweenService:Create(nt,TweenInfo.new(.4,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{TextTransparency=0}):Play()
    TweenService:Create(pf,TweenInfo.new(2.5,Enum.EasingStyle.Linear),{Size=UDim2.new(0,0,1,0)}):Play()
    task.wait(2.5)
    local a=TweenService:Create(notif,TweenInfo.new(.4,Enum.EasingStyle.Back,Enum.EasingDirection.In),{BackgroundTransparency=1,Position=UDim2.new(1,-260,0,-70)})
    TweenService:Create(nt,TweenInfo.new(.4),{TextTransparency=1}):Play(); a:Play(); a.Completed:Wait(); notif:Destroy()
    
    local tgt
    if isMaxed then
        local sz = screenGui.AbsoluteSize
        szLim.MaxSize=Vector2.new(math.huge,math.huge)
        szLim.MinSize=fullMin; body.Visible=true
        tgt = UDim2.fromOffset(sz.X, sz.Y)
    elseif isMin then
        szLim.MinSize=Vector2.new(fullMin.X,30)
        tgt = UDim2.new(fullSize.X.Scale,fullSize.X.Offset,0,30)
    else
        szLim.MinSize=fullMin; body.Visible=true
        tgt = fullSize
    end
    window.Visible=true
    window.Size=UDim2.new(MENU_SIZE.x,0,0,0); window.Position=UDim2.new(MENU_POS.x,0,MENU_POS.y+.1,0)
    TweenService:Create(window,TweenInfo.new(.55,Enum.EasingStyle.Quint,Enum.EasingDirection.Out), {Size=tgt,Position=isMaxed and UDim2.fromOffset(0,0) or UDim2.new(MENU_POS.x,0,MENU_POS.y,0)}):Play()
    playsfx("open")
    AddLog(MENU_NAME.." loaded! [right-scale "..tostring(RS.scale).."]", COLORS.accent)

    task.wait(0.9)
    if not screenGui or not screenGui.Parent then return end
    local DS_LINK = "https://discord.gg/wy4BwVb8DC"
    local dn = Instance.new("Frame", screenGui)
    dn.Size = UDim2.fromOffset(268, 70); dn.Position = UDim2.new(1,-278, 1, 20)
    dn.BackgroundColor3 = Color3.fromRGB(30,33,36); dn.BackgroundTransparency = 0; dn.BorderSizePixel = 0; dn.ZIndex = 50
    corner(dn, 10)
    local dnStr = Instance.new("UIStroke", dn); dnStr.Color = Color3.fromRGB(88,101,242); dnStr.Thickness = 1; dnStr.Transparency = 0
    local dnTop = Instance.new("Frame", dn); dnTop.Size = UDim2.new(1,0,0,3); dnTop.BackgroundColor3 = Color3.fromRGB(88,101,242); dnTop.BorderSizePixel = 0; corner(dnTop, 2); dnTop.ZIndex = 51
    local dnIco = Instance.new("TextLabel", dn); dnIco.Position = UDim2.fromOffset(10,10); dnIco.Size = UDim2.fromOffset(30,30); dnIco.BackgroundTransparency = 1; dnIco.Text = "💬"; dnIco.TextSize = 22; dnIco.Font = Enum.Font.GothamBold; dnIco.ZIndex = 51
    local dnTitle = Instance.new("TextLabel", dn); dnTitle.Position = UDim2.fromOffset(46,8); dnTitle.Size = UDim2.new(1,-68,0,18); dnTitle.BackgroundTransparency = 1; dnTitle.Text = "Join our Discord!"; dnTitle.TextSize = 12; dnTitle.Font = Enum.Font.GothamBold; dnTitle.TextColor3 = Color3.fromRGB(255,255,255); dnTitle.TextXAlignment = Enum.TextXAlignment.Left; dnTitle.ZIndex = 51
    local dnUrl = Instance.new("TextLabel", dn); dnUrl.Position = UDim2.fromOffset(46,26); dnUrl.Size = UDim2.new(1,-68,0,14); dnUrl.BackgroundTransparency = 1; dnUrl.Text = "discord.gg/wy4BwVb8DC"; dnUrl.TextSize = 10; dnUrl.Font = Enum.Font.Code; dnUrl.TextColor3 = Color3.fromRGB(88,101,242); dnUrl.TextXAlignment = Enum.TextXAlignment.Left; dnUrl.ZIndex = 51
    local dnJoin = Instance.new("TextButton", dn); dnJoin.Position = UDim2.fromOffset(46,44); dnJoin.Size = UDim2.fromOffset(56,20); dnJoin.BackgroundColor3 = Color3.fromRGB(88,101,242); dnJoin.BorderSizePixel = 0; dnJoin.Text = "Join"; dnJoin.TextSize = 11; dnJoin.Font = Enum.Font.GothamBold; dnJoin.TextColor3 = Color3.fromRGB(255,255,255); dnJoin.AutoButtonColor = false; dnJoin.ZIndex = 52; corner(dnJoin, 4)
    local dnX = Instance.new("TextButton", dn); dnX.AnchorPoint = Vector2.new(1,0); dnX.Position = UDim2.new(1,-5,0,5); dnX.Size = UDim2.fromOffset(18,18); dnX.BackgroundTransparency = 1; dnX.Text = "✕"; dnX.TextSize = 11; dnX.Font = Enum.Font.GothamBold; dnX.TextColor3 = Color3.fromRGB(140,140,145); dnX.AutoButtonColor = false; dnX.ZIndex = 52
    
    local function closeDn()
        TweenService:Create(dn, TweenInfo.new(.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position=UDim2.new(1,-278,1,20)}):Play()
        task.delay(.25, function() if dn and dn.Parent then dn:Destroy() end end)
    end
    dnJoin.MouseEnter:Connect(function() TweenService:Create(dnJoin,TweenInfo.new(.1),{BackgroundColor3=Color3.fromRGB(110,125,255)}):Play() end)
    dnJoin.MouseLeave:Connect(function() TweenService:Create(dnJoin,TweenInfo.new(.1),{BackgroundColor3=Color3.fromRGB(88,101,242)}):Play() end)
    dnJoin.MouseButton1Click:Connect(function()
        if setclipboard then setclipboard(DS_LINK) end
        dnJoin.Text = "Copied!"; dnJoin.BackgroundColor3 = Color3.fromRGB(46,204,113)
        task.delay(2, function() if dnJoin and dnJoin.Parent then dnJoin.Text="Join"; dnJoin.BackgroundColor3=Color3.fromRGB(88,101,242) end end)
    end)
    dnX.MouseButton1Click:Connect(closeDn)
    TweenService:Create(dn, TweenInfo.new(.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position=UDim2.new(1,-278, 1,-80)}):Play()
    task.delay(8, function() if dn and dn.Parent then closeDn() end end)
end)


-- ===================== PUBLIC API =====================
-- Это публичный интерфейс библиотеки — возвращается наружу через loadstring(...)()
-- Пример использования:
--   local Dyser = loadstring(game:HttpGet(URL))()
--   local Win   = Dyser:GetWindow()
--   local Tab   = Win:AddTopTab("Combat")
--   local Side  = Tab:AddSideTab("Aimbot")
--   Side:AddSection("Settings")
--   Side:AddToggle({ Text = "Silent Aim", Callback = function(v) end })
--   Side:AddButton({ Text = "Teleport", Callback = function() end })
--   Side:AddSlider({ Text = "FOV", Min = 1, Max = 360, Default = 90, Callback = function(v) end })
--   Side:AddInput({ Text = "Name", Default = "", Callback = function(v) end })
--   Side:AddKeybind({ Text = "Macro", Default = Enum.KeyCode.F, Callback = function(v) end })
--   Side:AddColorPicker({ Text = "Color", Default = Color3.fromRGB(255,0,0), Callback = function(c) end })
--   Dyser:AddLog("Hello!", Color3.fromRGB(70,230,120))
--   Dyser:SetAccent(Color3.fromRGB(255,100,0))

-- ── Вспомогательная функция: создаёт новую верхнюю вкладку с ОТДЕЛЬНОЙ боковой панелью
-- Каждая верхняя вкладка через API получает свою собственную боковую панель (изолированно
-- от системных вкладок Main/Profiles/Theme и друг от друга).

-- Переключает активную боковую вкладку внутри одной API-панели (data), с плавным
-- "свечением" (accent-обводка) у выбранной кнопки, чтобы было видно в какой вкладке ты сейчас
function selectApiSideTab(data, entry)
    for _, e in ipairs(data.sideButtons) do
        TweenService:Create(e.btn, TweenInfo.new(.15), {BackgroundColor3 = Color3.fromRGB(17,17,18)}):Play()
        if e.activeStroke then
            TweenService:Create(e.activeStroke, TweenInfo.new(.15), {Transparency = 1}):Play()
        end
        e.page.Visible = false
    end
    TweenService:Create(entry.btn, TweenInfo.new(.15), {BackgroundColor3 = COLORS.accent}):Play()
    if entry.activeStroke then
        TweenService:Create(entry.activeStroke, TweenInfo.new(.15), {Transparency = 0}):Play()
    end
    entry.page.Visible = true
    data.selectedSide = entry.page
    settingsPage = entry.page
end

local function createTopTabBtn(name)
    local btn = label(topTabsFrame, "TextButton", {
        Size      = UDim2.fromOffset(56, 22),
        BackgroundTransparency = 0,
        BackgroundColor3 = Color3.fromRGB(8,8,9),
        Text = "", TextSize = TSIZES.tab, Font = FONTS.bold,
        AutoButtonColor = false, Category = "TopTabs",
    })
    corner(btn, 3); stroke(btn, COLORS.lineLight, 1, .25); bubble(btn, 6, true)
    local lbl2 = label(btn, "TextLabel", {
        Size = UDim2.new(1,0,1,0), Text = name, TextSize = TSIZES.tab,
        Font = FONTS.bold, TextXAlignment = Enum.TextXAlignment.Center,
        TextColor3 = COLORS.text, Category = "TopTabs",
    })
    lbl2.ZIndex = 10
    bindCursorHover(btn)
    local sc = Instance.new("UIScale", btn)
    btn.MouseEnter:Connect(function()
        TweenService:Create(sc, TweenInfo.new(.15), {Scale=1.05}):Play()
        if btn ~= Nav.selectedTop then TweenService:Create(btn, TweenInfo.new(.15), {BackgroundColor3=Color3.fromRGB(15,15,16)}):Play() end
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(sc, TweenInfo.new(.15), {Scale=1}):Play()
        if btn ~= Nav.selectedTop then TweenService:Create(btn, TweenInfo.new(.15), {BackgroundColor3=Color3.fromRGB(8,8,9)}):Play() end
    end)

    -- Создаём отдельную боковую панель для этой верхней вкладки
    -- она живёт поверх системного sidePanel и показывается только когда активна эта вкладка
    local apiPanel = Instance.new("ScrollingFrame", body)
    apiPanel.Name = name.."_SidePanel"
    apiPanel.Size = UDim2.new(0, SIZES.sideW, 1, 0)
    apiPanel.BorderSizePixel = 0
    apiPanel.ScrollingDirection = Enum.ScrollingDirection.Y
    apiPanel.ScrollBarThickness = 3
    apiPanel.CanvasSize = UDim2.fromOffset(0,0)
    apiPanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
    apiPanel.Visible = false
    apiPanel.ZIndex = 6
    Track.Scrollbar(apiPanel)
    Track.PanelBG(apiPanel)
    pad(apiPanel, 5, 5, 8, 0)
    local apiLL = Instance.new("UIListLayout", apiPanel)
    apiLL.Padding = UDim.new(0, 6); apiLL.SortOrder = Enum.SortOrder.LayoutOrder

    -- Отдельный leftPane (контейнер страниц) для этой верхней вкладки
    local apiLeftPane = Instance.new("Frame", contentZone)
    apiLeftPane.Name = name.."_LeftPane"
    apiLeftPane.Size = UDim2.new(0, Nav.leftW, 1, 0)
    apiLeftPane.BorderSizePixel = 0
    apiLeftPane.ClipsDescendants = true
    apiLeftPane.Visible = false
    Track.WindowBG(apiLeftPane)

    apiSidePanels[name] = {
        panel = apiPanel,
        leftPane = apiLeftPane,
        sideButtons = {},
        selectedSide = nil,
    }

    Nav.topToSide[name] = {}
    table.insert(Nav.topTabBtns, {button=btn, label=lbl2, name=name})

    local function selectThisApiTab()
        playsfx("click")
        -- скрываем системную боковую панель и все API-панели
        sidePanel.Visible = false
        leftPane.Visible  = false
        for n, data in pairs(apiSidePanels) do
            data.panel.Visible    = false
            data.leftPane.Visible = false
        end
        -- показываем свою
        apiPanel.Visible    = true
        apiLeftPane.Visible = true
        activeLeftPane      = apiLeftPane -- теперь стрелка "^" сворачивает именно эту панель
        -- подсвечиваем верхнюю кнопку
        for _, e in ipairs(Nav.topTabBtns) do
            e.button.BackgroundColor3 = Color3.fromRGB(8,8,9)
            if e.label then e.label.TextColor3 = COLORS.text end
        end
        Nav.selectedTop = btn
        btn.BackgroundColor3 = COLORS.accent
        lbl2.TextColor3 = COLORS.white
        -- скрываем системный bottomBtn (он только для старой захардкоженной "Main")
        if Nav.sideBottomBtn then Nav.sideBottomBtn.Visible = false end
        -- активируем первую боковую кнопку этой вкладки (с подсветкой/свечением)
        local data = apiSidePanels[name]
        if data and data.sideButtons[1] then
            selectApiSideTab(data, data.sideButtons[1])
        end
    end

    btn.MouseButton1Click:Connect(selectThisApiTab)

    -- если это самая первая верхняя вкладка, добавленная через API — выбираем её
    -- сразу же, чтобы меню при запуске открывалось не пустым, а уже на ней
    if #Nav.topTabBtns == 1 and not Nav.selectedTop then
        task.defer(selectThisApiTab)
    end

    return btn
end

-- ── Создаёт боковую вкладку внутри конкретной верхней вкладки (изолированно)
local function createSideTabEntry(topName, sideName)
    local data = apiSidePanels[topName]
    if not data then return Instance.new("ScrollingFrame") end

    local page -- declared in advance: used in the hover functions below, created a bit later
    local btn = label(data.panel, "TextButton", {
        Size = UDim2.new(1, 0, 0, SIZES.rowH),
        BackgroundColor3 = Color3.fromRGB(17,17,18),
        Text = "", Font = Enum.Font.Gotham,
        AutoButtonColor = false, TextColor3 = COLORS.white,
    })
    corner(btn, 4)
    stroke(btn, COLORS.lineLight, 1, .2)
    local activeStroke = stroke(btn, COLORS.accent, 1, 0); activeStroke.Transparency = 1
    table.insert(Acc.strokes, activeStroke)
    local gr = gradient(btn, Color3.fromRGB(23,23,24), Color3.fromRGB(9,9,10), 90)
    bubble(btn, 8, true)
    local lbl3 = label(btn, "TextLabel", {
        Size = UDim2.new(1,0,1,0), Text = sideName,
        TextSize = TSIZES.sideTab, Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = COLORS.text,
    })
    lbl3.TextScaled = true; lbl3.ZIndex = 10; pad(lbl3, 4, 4)
    bindCursorHover(btn)
    local uiSc = Instance.new("UIScale", btn)
    btn.MouseEnter:Connect(function()
        TweenService:Create(uiSc, TweenInfo.new(.15), {Scale=1.02}):Play()
        if data.selectedSide ~= page then
            TweenService:Create(btn,TweenInfo.new(.15),{BackgroundColor3=Color3.fromRGB(22,22,24)}):Play()
            TweenService:Create(lbl3,TweenInfo.new(.15),{TextColor3=COLORS.white}):Play()
        end
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(uiSc, TweenInfo.new(.15), {Scale=1}):Play()
        if data.selectedSide ~= page then
            TweenService:Create(btn,TweenInfo.new(.15),{BackgroundColor3=Color3.fromRGB(17,17,18)}):Play()
            TweenService:Create(lbl3,TweenInfo.new(.15),{TextColor3=COLORS.text}):Play()
        end
    end)

    -- Страница контента — живёт в отдельном leftPane этой верхней вкладки
    page = Instance.new("ScrollingFrame", data.leftPane)
    page.Name = sideName.."Page"
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BorderSizePixel = 0
    Track.WindowBG(page)
    page.ScrollBarThickness = 3; Track.Scrollbar(page)
    page.CanvasSize = UDim2.fromOffset(0,0); page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Visible = false; pad(page, 6, 2, 2)
    local pLL = Instance.new("UIListLayout", page)
    pLL.SortOrder = Enum.SortOrder.LayoutOrder; pLL.Padding = UDim.new(0,0)

    local entry = {btn = btn, page = page, name = sideName, activeStroke = activeStroke}
    table.insert(data.sideButtons, entry)

    -- если это первая боковая кнопка — показываем её сразу (при активации верхней вкладки)
    if #data.sideButtons == 1 then
        btn.BackgroundColor3 = COLORS.accent
    end

    btn.MouseButton1Click:Connect(function()
        playsfx("click")
        selectApiSideTab(data, entry)
    end)

    return page
end

-- ── SideTab объект — то, через что пользователь добавляет элементы
local function makeSideTabAPI(page, sideName)
    local api = {}
    local pageSection = nil -- текущая секция ИМЕННО ЭТОЙ страницы — сохраняется между вызовами,
                              -- чтобы toggle/button/slider попадали в rows той секции, что была
                              -- открыта последним AddSection() на этой же странице

    -- перед каждым вызовом builder-функции нужно переключить settingsPage на нужную страницу
    local function withPage(fn)
        local prevPage    = settingsPage
        local prevSection = curSection
        settingsPage = page
        curSection   = pageSection -- восстанавливаем секцию, в которую писали в прошлый раз
        fn()
        pageSection  = curSection  -- запоминаем (возможно обновлённую addSection'ом) секцию
        settingsPage = prevPage
        curSection   = prevSection
    end

    -- builds the whole Themes content on this page
    function api:AddThemes()
        withPage(function() buildPage(page, TAB_CONTENT.Themes, sideName) end)
        return self
    end

    function api:AddSection(txt)
        withPage(function() addSection(txt, sideName) end)
        return self
    end

    function api:AddToggle(opts)
        -- opts: { Text, Default, Callback }
        withPage(function()
            local cb = opts.Callback
            addToggle(opts.Text or "Toggle", cb)
            -- применяем значение по умолчанию через toggleSetters
            if opts.Default and Nav.ipairts then end
            local key = opts.Text or "Toggle"
            if opts.Default ~= nil and toggleSet and toggleSet[key] then
                toggleSet[key](opts.Default)
            end
        end)
        return self
    end

    function api:AddButton(opts)
        -- opts: { Text, Callback, DoubleClick }
        withPage(function() addButton(opts.Text or "Button", opts.Callback) end)
        return self
    end

    function api:AddSlider(opts)
        -- opts: { Text, Min, Max, Default, Callback }
        local min  = opts.Min     or 0
        local max  = opts.Max     or 100
        local def  = opts.Default or min
        local scale = (max - min) > 0 and (def - min) / (max - min) or 0
        withPage(function() addSlider(opts.Text or "Slider", def, scale, opts.Callback) end)
        return self
    end

    function api:AddInput(opts)
        -- opts: { Text, Default, Callback }
        withPage(function() addInput(opts.Text or "Input", opts.Default or "", opts.Callback) end)
        return self
    end

    function api:AddKeybind(opts)
        -- opts: { Text, Default, Callback }
        withPage(function() addKeybind(opts.Text or "Keybind", opts.Default, opts.Callback) end)
        return self
    end

    function api:AddColorPicker(opts)
        -- opts: { Text, Default, Callback }
        withPage(function() addColorPicker(opts.Text or "Color", opts.Default or Color3.fromRGB(255,255,255), opts.Callback) end)
        return self
    end

    function api:AddDropdown(opts)
        -- opts: { Text, Options = { "a", "b", ... }, Default = index, Callback = function(index, text) }
        local options = opts.Options or {}
        if #options == 0 then return self end
        withPage(function() addDropdown(opts.Text or "Dropdown", options, opts.Default, opts.Callback) end)
        return self
    end

    function api:AddRebind(opts)
        -- opts: { Text, Default = Enum.KeyCode, Callback = function(keyCode) }
        -- a row with a key button: click it, then press the new key (used for the menu hotkey)
        withPage(function() addRebindOnly(opts.Text or "Rebind", opts.Default, opts.Callback) end)
        return self
    end

    -- ===================== МИНИ-ВКЛАДКИ (только для правых вкладок) =====================
    -- local a, b, c = Tab:AddSubTabs({ "A", "B", "C" })
    -- Возвращает по одному API на каждую мини-вкладку (AddSection, AddToggle, GetPage и т.д.).
    local subApis
    function api:AddSubTabs(names)
        if subApis then return table.unpack(subApis) end
        assert(page.Parent == RS.pane, "AddSubTabs: only for tabs created with AddRightTab")
        assert(type(names) == "table" and #names > 0, "AddSubTabs: names list is empty")
        subApis = {}

        local host = page   -- исходная страница: её Visible показывает, открыта ли вся вкладка
        local bar = Instance.new("Frame", RS.pane)
        bar.Name = sideName.."SubTabBar"
        bar.Position = UDim2.fromOffset(5, 54)          -- под строкой поиска (y = 29 занимает второй модуль)
        -- все кнопки в один ряд: ширина делится поровну между вкладками
        local perRow = #names
        local barH = math.ceil(#names / perRow) * 26 - 4
        local top = 54 + barH + 4                       -- отсюда начинаются страницы
        bar.Size = UDim2.new(1, -10, 0, barH)
        bar.BackgroundTransparency = 1
        bar.ZIndex = 2
        bar.Visible = host.Visible

        local pages, buttons = {}, {}
        local current = 1

        local function refresh()
            bar.Visible = host.Visible
            for i, p in ipairs(pages) do
                local active = (i == current)
                p.Visible = host.Visible and active
                buttons[i].btn.BackgroundColor3 = active and Color3.fromRGB(24,24,27) or Color3.fromRGB(8,8,9)
                buttons[i].line.Visible = active
                buttons[i].text.TextColor3 = active and COLORS.white or COLORS.text
            end
        end

        for i, name in ipairs(names) do
            local btn = label(bar, "TextButton", {
                Position = UDim2.new(((i-1) % perRow) / perRow, 2, 0, math.floor((i-1) / perRow) * 26),
                Size = UDim2.new(1 / perRow, -4, 0, 22),
                BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(8,8,9),
                Text = "", AutoButtonColor = false, Category = "Buttons",
            })
            corner(btn, 3); stroke(btn, COLORS.lineLight, 1, .25); bindCursorHover(btn)
            local text = label(btn, "TextLabel", {
                Size = UDim2.new(1,0,1,0), Text = name, TextSize = TSIZES.tab, Font = FONTS.bold,
                TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
                Category = "TopTabs",
            })
            local line = Instance.new("Frame", btn)     -- полоска под активной вкладкой
            line.AnchorPoint = Vector2.new(.5, 1)
            line.Position = UDim2.new(.5, 0, 1, 0)
            line.Size = UDim2.new(1, -8, 0, 2)
            line.BorderSizePixel = 0
            Track.BG(line)                              -- меняет цвет вместе с акцентом
            buttons[i] = { btn = btn, text = text, line = line }

            local sub = Instance.new("ScrollingFrame", RS.pane)
            sub.Name = sideName.."_"..name.."Page"
            sub.Position = UDim2.fromOffset(0, top)
            sub.Size = UDim2.new(1, 0, 1, -top)
            sub.BorderSizePixel = 0
            sub.Visible = false
            Track.WindowBG(sub)
            sub.ScrollBarThickness = 3; Track.Scrollbar(sub)
            sub.CanvasSize = UDim2.fromOffset(0,0); sub.AutomaticCanvasSize = Enum.AutomaticSize.Y
            pad(sub, 8, 8, 8)
            local ll = Instance.new("UIListLayout", sub)
            ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Padding = UDim.new(0, RS.f(4))
            pages[i] = sub

            btn.MouseButton1Click:Connect(function()
                playsfx("click"); current = i; refresh()
            end)

            -- по этой записи поиск и корзина второго модуля узнают, чья это страница, и открывают её
            Nav.subPages = Nav.subPages or {}
            Nav.subPages[sub] = { tab = sideName, title = name, button = btn,
                select = function() current = i; refresh() end }

            local subApi = makeSideTabAPI(sub, name)
            subApi.AddSubTabs = nil
            subApis[i] = subApi
        end

        -- всё, что уже было на странице, переносим в первую мини-вкладку
        for _, child in ipairs(host:GetChildren()) do
            if child:IsA("GuiObject") then child.Parent = pages[1] end
        end
        host.Size = UDim2.fromOffset(0, 0)   -- сама старая страница больше не видна
        page = pages[1]                      -- Tab:AddToggle(...) и т.п. теперь пишут в первую мини-вкладку

        Nav.subHosts = Nav.subHosts or {}
        Nav.subHosts[host] = function() return pages[current] end   -- открытая сейчас мини-вкладка

        host:GetPropertyChangedSignal("Visible"):Connect(refresh)
        refresh()
        return table.unpack(subApis)
    end

    -- доступ к самому ScrollingFrame если нужен для кастомного кода
    function api:GetPage() return page end

    return api
end

-- ── TopTab объект
local function makeTopTabAPI(topName)
    local api = {}

    function api:AddSideTab(sideName)
        local page = createSideTabEntry(topName, sideName)
        return makeSideTabAPI(page, sideName)
    end

    function api:GetName() return topName end

    return api
end

-- ── Главный объект Window
local WindowAPI = {}

function WindowAPI:AddTopTab(name)
    createTopTabBtn(name)
    return makeTopTabAPI(name)
end

-- Adds a tab to the RIGHT-hand panel (next to Settings / History / Themes / Cursor). It has the same element methods as a
-- side tab (AddSection, AddToggle, AddButton, AddSlider, AddInput, AddKeybind, AddColorPicker, AddDropdown) plus :GetPage()
-- for fully custom UI. opts = { Order = position in the tab bar (Info 10, Settings 20, History 30, Themes 40, Cursor 50),
--                              Select = true to open the tab right away }
function WindowAPI:AddRightTab(name, opts)
    opts = opts or {}
    local page = Nav.createRightTab(name, opts.Order, opts.Select)
    local api = makeSideTabAPI(page, name)
    function api:GetName() return name end
    return api
end

-- Переключиться на нужную верхнюю вкладку программно
function WindowAPI:SelectTopTab(name)
    for _, e in ipairs(Nav.topTabBtns) do
        if e.name == name then selectTop(e.button, name); break end
    end
end

-- Переключиться на нужную боковую вкладку программно
function WindowAPI:SelectSideTab(name)
    for _, e in ipairs(Nav.sideButtons) do
        if e.name == name then selectSide(e.button, e.gradient, name, e.page); break end
    end
end

-- ── Корневой объект библиотеки
local DyserLib = {}

-- Получить объект окна (у нас одно окно, создаётся автоматически)
function DyserLib:GetWindow()
    return WindowAPI
end

-- Добавить лог снаружи
function DyserLib:AddLog(text, color)
    AddLog(text, color)
end

-- Сменить акцентный цвет снаружи
function DyserLib:SetAccent(color)
    setAccent(color)
end

-- Сменить фон окна
function DyserLib:SetWindowBG(color)
    if setWindowBackground then setWindowBackground(color) end
end

-- Включить/выключить звуки
function DyserLib:SetSoundEnabled(state)
    sfxEnabled = state
end

-- Прочитать/записать состояние тоглов (для интеграции с конфигами)
function DyserLib:SetToggle(name, value)
    if toggleSet and toggleSet[name] then toggleSet[name](value) end
end

function DyserLib:GetToggleState(name)
    return menuState and menuState.toggles and menuState.toggles[name]
end

function DyserLib:SetSlider(name, value)
    if sliderSet and sliderSet[name] then sliderSet[name](value) end
end

-- ===================== API FOR THE SECOND MODULE =====================
-- Action history: the library records every action (toggles, sliders, colors...); the History tab draws them.
function DyserLib:AddHistory(text, color, revertFn) addHistoryEntry(text, color, revertFn) end
function DyserLib:ClearHistory() Nav.historyLog = {} end
-- sink(entry) is called for every entry: entry = { text, color, revert, time }. The entries recorded so far are replayed first.
function DyserLib:SetHistorySink(sink)
    Nav.historySink = sink
    if sink then for _, e in ipairs(Nav.historyLog) do pcall(sink, e) end end
end

-- Sound system and menu hotkey (the Settings tab only draws the controls; the state lives here).
function DyserLib:GetSoundEnabled() return sfxEnabled end
function DyserLib:SetSoundVolume(v) uiSoundGroup.Volume = math.clamp(v, 0, 1) end
function DyserLib:GetSoundVolume() return uiSoundGroup.Volume end
function DyserLib:GetToggleKey() return TOGGLE_KEY end
function DyserLib:SetToggleKey(keyCode) TOGGLE_KEY = keyCode end

-- Toolkit: everything the second module needs to build custom pages (the Info, Settings, History and Cursor tabs) in the menu's own style.
-- The tables are shared (not copied), so theme changes (accent color, rainbow...) reach those pages automatically.
DyserLib.UI = {
    label = label, corner = corner, stroke = stroke, pad = pad,
    bindCursorHover = bindCursorHover, addTT = addTT, playsfx = playsfx,
    Acc = Acc, COLORS = COLORS, FONTS = FONTS, RS = RS, Nav = Nav,
    screenGui = screenGui, uiScale = uiScale, MENU_NAME = MENU_NAME, Track = Track, gradient = gradient,
    cur = cur,   -- shared cursor state; Module 2 owns all rendering and animation
}

-- Возвращаем таблицу наружу — это то, что получает пользователь через loadstring(...)()
return DyserLib

end -- end of __init

-- Запускаем и возвращаем Library наружу
return __init()
