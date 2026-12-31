-- ██████╗ ██╗   ██╗███████╗███████╗██████╗
-- ██╔══██╗╚██╗ ██╔╝██╔════╝██╔════╝██╔══██╗
-- ██║  ██║ ╚████╔╝ ███████╗█████╗  ██████╔╝
-- ██║  ██║  ╚██╔╝  ╚════██║██╔══╝  ██╔══██╗
-- ██████╔╝   ██║   ███████║███████╗██║  ██║
-- ╚═════╝    ╚═╝   ╚══════╝╚══════╝╚═╝  ╚═╝
--             Template / Skeleton

-- ===================== SERVICES =====================
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local TweenService     = game:GetService("TweenService")
local RunService       = game:GetService("RunService")
local SoundService     = game:GetService("SoundService")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local scriptConnections = {}

-- everything below runs inside its own function scope so the script
-- doesn't exceed Luau's 200-local-register limit for a single chunk
local function __init()

-- ===================== CONFIGURATION =====================
local MENU_NAME    = "Thedyserrealm"
local TOGGLE_KEY   = Enum.KeyCode.RightShift

-- Top tabs -> side tabs included in them
local TOP_TABS = {}  -- верхние вкладки добавляются через API во втором модуле
local SIDE_TABS  = {} -- боковые вкладки добавляются через API во втором модуле
-- Built-in right-hand tabs. Info, Settings, History and Cursor are NOT built here any more: the second module adds them
-- with Window:AddRightTab(...). The library only provides what they need: Dyser.UI, the history log, the sound / hotkey
-- API and the cursor table.
local RIGHT_TABS = {}   -- Themes is now a mini tab of Settings (see api:AddThemes)

local COLORS = {
    windowBg  = Color3.fromRGB(0,   0,   0), -- Dynamic Window Background
    panel     = Color3.fromRGB(4,   4,   5),
    panel2    = Color3.fromRGB(12,  12,  13),
    line      = Color3.fromRGB(30,  30,  32),
    lineLight = Color3.fromRGB(48,  48,  50),
   
    accent    = Color3.fromRGB(70,  230, 120),
    accentDk  = Color3.fromRGB(40,  140, 80),
    pink      = Color3.fromRGB(216, 39,  130),
    text      = Color3.fromRGB(218, 218, 222),
    muted     = Color3.fromRGB(170, 170, 176),
    white     = Color3.fromRGB(255, 255, 255),
    scrollbar = Color3.fromRGB(50,  50,  52),
}

local SIZES = {
    topBar    = 30,
    sideW     = 132,
    rowH      = 23,
    sectionH  = 25,
    sliderH   = 17,
    toggleBox = 20,
}
local FONTS = { default = Enum.Font.Code, bold = Enum.Font.GothamBold }
local TSIZES = { title=14, tab=11, sideTab=10, label=13, value=14, section=12 }
local MENU_POS  = { x=0.21, y=0.21 }
local MENU_SIZE = { x=0.50, y=0.85 }
-- SQUARE window: width and height are at most 800 each (before scaling). To change the size, edit MENU_MAX
-- (e.g. (900, 900) = bigger square, (700, 700) = smaller). Left pane width is Nav.leftW (see below).
local MENU_MIN  = Vector2.new(800, 460)
local MENU_MAX  = Vector2.new(800, 800)
local MENU_SCALE = 0.95

-- ===================== SOUND SYSTEM =====================
local uiSoundGroup = Instance.new("SoundGroup")
uiSoundGroup.Name = "DyserMenuSounds"
uiSoundGroup.Volume = 0.5 
uiSoundGroup.Parent = SoundService

local sfxEnabled = true
local function mksfx(id, vol, pitch)
    local ok, s = pcall(function()
        local snd = Instance.new("Sound")
        snd.SoundId = "rbxassetid://"..tostring(id)
        snd.Volume = vol or 3.0 
        snd.PlaybackSpeed = pitch or 1
        snd.SoundGroup = uiSoundGroup 
        snd.Parent = SoundService
        return snd
    end)
    return ok and s or nil
end

local SFX = {
    hover     = mksfx(4590662766, 1.0, 2.5),
    click     = mksfx(4590662766, 3.0, 1.0),
    toggleOn  = mksfx(4590662766, 2.5, 1.5),
    toggleOff = mksfx(4590662766, 2.5, 1.1),
    slider    = mksfx(4590662766, 1.5, 2.0),
    open      = mksfx(4590662766, 4.0, 0.75),
}

local function playsfx(key)
    if not sfxEnabled then return end
    local s = SFX[key]
    if s and s.Parent then pcall(function() s:Stop(); s:Play() end) end
end

-- ===================== STATE =====================
local Acc = {bgs={},dkBgs={},strokes={},grads={},texts={},texParts={},bubbles={}}

local isUIBubbles = true

local Nav = {sideButtons={}, tabPages={}, topTabBtns={}, rightTabBtns={}, rightTabPgs={}, topToSide={}, selectedTop=nil, selectedSide=nil, selectedRight=nil, sideBottomBtn=nil}
for _, t in ipairs(TOP_TABS) do Nav.topToSide[t.name] = t.side end

-- таблица изолированных боковых панелей для вкладок добавленных через API
-- объявляем здесь чтобы selectTop мог её видеть (она заполняется позже через AddTopTab)
local apiSidePanels = {}

-- forward-объявления GUI-фреймов — создаются позже, но нужны в selectTop/selectSide выше
local sidePanel, leftPane, contentZone, body

-- ссылка на ТЕКУЩУЮ активную левую панель (системную или одну из API-панелей) —
-- нужна чтобы стрелка "^"/">" сворачивала именно то, что сейчас видно, а не всегда системную leftPane
local activeLeftPane

-- (Nav.selectedTop/Nav.selectedSide/Nav.selectedRight/Nav.sideBottomBtn now live in Nav table above)
local isMin = false -- forward declared; real minimize logic sets this below
local fullSize = nil -- forward declared; set to window.Size once minimize logic initializes below

local menuState   = { toggles={}, sliders={}, colors={} }
local toggleSet   = {}
local sliderSet   = {}

local curSection    = nil
local settingsPage  = nil

-- Scale of row sizes, text and spacing on the RIGHT-hand tabs (Settings, Themes, Cursor, History).
-- RS.scale is the only number you need to change: bigger = larger and roomier (1 = original size)
local RS = { scale = (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) and 1.4 or 1.1, pane = nil }   -- touch devices: taller rows
Nav.leftW = 360   -- left pane width (General / your tabs); right pane = window width - 134 - leftW
Nav.fitToScreen = true   -- true: the menu never grows past the screen edges; false: the biggest sizes may exceed the screen
Nav.allowOffscreen = true   -- true: the menu may be dragged partly outside the screen (Settings > Window > Allow Off-Screen Drag)
Nav.offscreenMargin = 40    -- how much of the menu (in menu units, scaled with it) always stays on screen so it can be grabbed back
function RS.n(v)   -- scales the number only while a right-pane page is being built
    if RS.pane and settingsPage and settingsPage:IsDescendantOf(RS.pane) then return math.floor(v * RS.scale + 0.5) end
    return v
end
function RS.f(v) return math.floor(v * RS.scale + 0.5) end  -- always scales (for rows built by hand)
local waitingBind   = nil
local keybinds      = {}
local addHistoryEntry = nil

-- ===================== SCALE AND TEXT COLOR SYSTEM =====================
local textCaches = {
    TopTabs = {},
    SideTabs = {},
    ActionButtons = {},
    Buttons = {},
    Sliders = {},
    Labels = {},
    Inputs = {},
    Palettes = {}
}
local dynamicTextElements = {}

local function trackText(category, obj)
    if obj then table.insert(textCaches[category] or textCaches.Labels, obj) end
end

local function trackColorText(o)
    if o then table.insert(dynamicTextElements, o) end
end

local function updateTextSize(category, size)
    if not textCaches[category] then return end
    for _, obj in ipairs(textCaches[category]) do
        if obj and obj.Parent then
            obj.TextSize = size
        end
    end
end

local function setTextColor(color)
    COLORS.text = color
    for _, o in ipairs(dynamicTextElements) do
        if o and o.Parent then
            local isSelected = false
            
            for _, btnData in ipairs(Nav.topTabBtns) do
                if btnData.label == o and btnData.button == Nav.selectedTop then isSelected = true end
            end
            for _, btnData in ipairs(Nav.rightTabBtns) do
                if btnData.label == o and btnData.button == Nav.selectedRight then isSelected = true end
            end
            if o.Name == "SideTabText" then
                for _, btnData in ipairs(Nav.sideButtons) do
                    if btnData.button == o.Parent and btnData.button == Nav.selectedSide then isSelected = true end
                end
            end
            
            if not isSelected then
                o.TextColor3 = color
            end
        end
    end
end

-- ===================== UTILITIES =====================
local function scaledC(c,s) return Color3.new(math.clamp(c.R*s,0,1),math.clamp(c.G*s,0,1),math.clamp(c.B*s,0,1)) end
local function corner(p,r) local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,r); c.Parent=p; return c end
local function stroke(p,col,th,tr)
    local s=Instance.new("UIStroke"); s.Color=col; s.Thickness=th or 1
    s.Transparency=tr or 0; s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; s.Parent=p; return s
end
local function gradient(p,a,b,rot)
    local g=Instance.new("UIGradient"); g.Color=ColorSequence.new(a,b); g.Rotation=rot or 90; g.Parent=p; return g
end
local function label(p, cls, props)
    local category = props.Category
    props.Category = nil
    
    local o=Instance.new(cls)
    o.BackgroundTransparency=props.BackgroundTransparency or 1
    o.Text=props.Text or ""; 
    local isStandardColor = (props.TextColor3 == nil or props.TextColor3 == COLORS.text)
    o.TextColor3=props.TextColor3 or COLORS.text
    
    o.TextSize=props.TextSize or 14; o.Font=props.Font or Enum.Font.Code
    o.TextXAlignment=props.TextXAlignment or Enum.TextXAlignment.Left
    o.TextYAlignment=props.TextYAlignment or Enum.TextYAlignment.Center
    o.BorderSizePixel=0
    
    if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
        o.TextScaled = false
    end

    for k,v in pairs(props) do pcall(function() o[k]=v end) end
    if p then o.Parent=p end
    
    if isStandardColor then
        trackColorText(o)
    end
    trackText(category or "Labels", o)
    
    return o
end
local function pad(p,l,r,t,b)
    local u=Instance.new("UIPadding",p)
    if l then u.PaddingLeft=UDim.new(0,l) end; if r then u.PaddingRight=UDim.new(0,r) end
    if t then u.PaddingTop=UDim.new(0,t) end; if b then u.PaddingBottom=UDim.new(0,b) end
end

-- ===================== ACCENT AND THEME =====================
local Elems = {window={}, panel={}, panel2={}, row={}, section={}, windowFrame={}, scrollbar={}}
local Track = {}
function Track.BG(o)  table.insert(Acc.bgs,o);   o.BackgroundColor3=COLORS.accent; return o end
function Track.DkBG(o) table.insert(Acc.dkBgs,o); o.BackgroundColor3=COLORS.accentDk; return o end
function Track.Stroke(s) table.insert(Acc.strokes,s); s.Color=COLORS.accent; return s end
function Track.Grad(g)   table.insert(Acc.grads,g); g.Color=ColorSequence.new(COLORS.accentDk,COLORS.accent); return g end
function Track.TextElement(o)   table.insert(Acc.texts,o);  o.TextColor3=COLORS.accent; return o end

function Track.WindowBG(o)
    table.insert(Elems.window, o)
    o.BackgroundColor3 = COLORS.windowBg
    return o
end

function Track.PanelBG(o)
    table.insert(Elems.panel, o)
    o.BackgroundColor3 = COLORS.panel
    return o
end

function Track.Panel2BG(o)
    table.insert(Elems.panel2, o)
    o.BackgroundColor3 = COLORS.panel2
    return o
end


function Track.Scrollbar(o)
    table.insert(Elems.scrollbar, o)
    o.ScrollBarImageColor3 = COLORS.scrollbar
    return o
end

local function setScrollbarColor(color)
    COLORS.scrollbar = color
    for _, o in ipairs(Elems.scrollbar) do
        if o and o.Parent then o.ScrollBarImageColor3 = color end
    end
end

local function setAccent(color)
    COLORS.accent  = color
    COLORS.accentDk= scaledC(color,0.55)
    for _,o in ipairs(Acc.bgs)    do if o.Parent then o.BackgroundColor3=COLORS.accent end end
    for _,o in ipairs(Acc.dkBgs)  do if o.Parent then o.BackgroundColor3=COLORS.accentDk end end
    for _,s in ipairs(Acc.strokes)do if s.Parent then s.Color=COLORS.accent end end
    for _,g in ipairs(Acc.grads)  do if g.Parent then g.Color=ColorSequence.new(COLORS.accentDk,COLORS.accent) end end
    for _,o in ipairs(Acc.texts)  do if o.Parent then o.TextColor3=COLORS.accent end end
    
    if Nav.selectedTop and Nav.selectedTop.Parent then Nav.selectedTop.BackgroundColor3=COLORS.accent end
    if Nav.selectedSide and Nav.selectedSide.Parent then
        Nav.selectedSide.BackgroundColor3=COLORS.accent
        for _,e in ipairs(Nav.sideButtons) do
            if e.button==Nav.selectedSide then
                if e.gradient then e.gradient.Enabled=false end
                if e.fillGrad then e.fillGrad.Enabled=true end
                break
            end
        end
    end
    if Nav.selectedRight and Nav.selectedRight.Parent then Nav.selectedRight.BackgroundColor3=COLORS.accent end
    
    local tc=scaledC(color,1.7)
    for _,p in ipairs(Acc.texParts) do
        if p.f and p.f.Parent then p.f.BackgroundColor3=tc end
        if p.s and p.s.Parent then p.s.Color=tc end
    end
end

local function setWindowBackground(color)
    COLORS.windowBg = color
    for _, o in ipairs(Elems.window) do
        if o and o.Parent then
            o.BackgroundColor3 = color
        end
    end
end

local function setPanel(color)
    COLORS.panel = color
    for _, o in ipairs(Elems.panel) do
        if o and o.Parent then
            o.BackgroundColor3 = color
        end
    end
end

local function setPanel2(color)
    COLORS.panel2 = color
    for _, o in ipairs(Elems.panel2) do
        if o and o.Parent then
            o.BackgroundColor3 = color
        end
    end
end

local function setWindowTransparency(t)
    for _, o in ipairs(Elems.window) do
        if o and o.Parent then o.BackgroundTransparency = t end
    end
end

local function setPanelTransparency(t)
    for _, o in ipairs(Elems.panel) do
        if o and o.Parent then o.BackgroundTransparency = t end
    end
end

local function setPanel2Transparency(t)
    for _, o in ipairs(Elems.panel2) do
        if o and o.Parent then o.BackgroundTransparency = t end
    end
end

local function setRowTransparency(t)
    for _, o in ipairs(Elems.row) do
        if o and o.Parent then o.BackgroundTransparency = math.max(0.02, t) end
    end
end

local function setSectionTransparency(t)
    for _, o in ipairs(Elems.section) do
        if o and o.Parent then o.BackgroundTransparency = t end
    end
end

local function setWindowFrameTransparency(t)
    for _, o in ipairs(Elems.windowFrame) do
        if o and o.Parent then o.BackgroundTransparency = t end
    end
end

-- ===================== BUBBLES =====================
local bSeed=24680
local function bubble(parent,count,noCenter,getActive,customColor,onAccent)
    parent.ClipsDescendants=true
    local function rnd() bSeed=(bSeed*1103515245+12345)%2147483648; return bSeed/2147483648 end
    
    local ic = onAccent and Color3.fromRGB(255,255,255)
              or customColor and scaledC(customColor,0.55)
              or scaledC(COLORS.accent,1.7)
    local transp = onAccent and .55 or customColor and .35 or .55
    local strokeTranp = onAccent and .7 or customColor and .45 or .25
    
    for _=1,(count or 8) do
        local d=noCenter and (3+math.floor(rnd()*4)) or (4+math.floor(rnd()*7))
        local py=noCenter and (rnd()<.5 and .04+rnd()*.2 or .76+rnd()*.2) or rnd()
        local b=Instance.new("Frame",parent)
        b.AnchorPoint=Vector2.new(.5,.5); b.Position=UDim2.new(rnd(),0,py,0)
        b.Size=UDim2.fromOffset(d,d); b.BackgroundColor3=ic; b.BackgroundTransparency=transp
        b.BorderSizePixel=0; b.ZIndex=6; b.Active=false
        b.Visible=customColor and true or (isUIBubbles and (getActive==nil or getActive()))
        corner(b,50)
        local bs=Instance.new("UIStroke",b); bs.Color=ic; bs.Thickness=1; bs.Transparency=strokeTranp
        
        if not customColor and not onAccent then
            table.insert(Acc.texParts,{f=b,s=bs})
            table.insert(Acc.bubbles,{f=b,ga=getActive})
        elseif not customColor then
            table.insert(Acc.bubbles,{f=b,ga=getActive})
        end
    end
end
local function setBubbles(v)
    isUIBubbles=v
    for _,item in ipairs(Acc.bubbles) do
        if item.f and item.f.Parent then item.f.Visible=v and (item.ga==nil or item.ga()) end
    end
end

local topTab2Label = nil

-- ===================== NAVIGATION =====================
local function showPage(page)
    for _,e in ipairs(Nav.sideButtons) do e.page.Visible=false end
    if page then page.Visible=true end
end

local function selectSide(btn,grad,name,page)
    for _,e in ipairs(Nav.sideButtons) do
        e.gradient.Enabled=true
        e.button.BackgroundColor3=Color3.fromRGB(17,17,18)
        if e.fillGrad then e.fillGrad.Enabled=false end
        if e.activeStroke then e.activeStroke.Transparency=1 end
        if e.inactiveStroke then e.inactiveStroke.Transparency=.2 end
        local lbl = e.button:FindFirstChild("SideTabText")
        if lbl then lbl.TextColor3=COLORS.text end
    end
    Nav.selectedSide=btn
    grad.Enabled=false
    btn.BackgroundColor3=COLORS.accent
    for _,e in ipairs(Nav.sideButtons) do
        if e.button==btn then
            if e.fillGrad then e.fillGrad.Enabled=true end
            if e.activeStroke then e.activeStroke.Transparency=0 end
            if e.inactiveStroke then e.inactiveStroke.Transparency=1 end
            break
        end
    end
    local actLbl = btn:FindFirstChild("SideTabText")
    if actLbl then actLbl.TextColor3=COLORS.white end
    showPage(page)
end

local function selectTop(btn,name)
    for _,e in ipairs(Nav.topTabBtns) do
        e.button.BackgroundColor3=Color3.fromRGB(8,8,9)
        if e.label then e.label.TextColor3=COLORS.text end
    end
    Nav.selectedTop=btn
    btn.BackgroundColor3=COLORS.accent
    for _,e in ipairs(Nav.topTabBtns) do
        if e.button==btn and e.label then e.label.TextColor3=COLORS.white end
    end
    -- скрываем все API-панели (они принадлежат вкладкам добавленным через AddTopTab)
    if apiSidePanels then
        for _, data in pairs(apiSidePanels) do
            if data.panel and data.panel.Parent then data.panel.Visible = false end
            if data.leftPane and data.leftPane.Parent then data.leftPane.Visible = false end
        end
    end
    -- показываем системную боковую панель и leftPane
    if sidePanel and sidePanel.Parent then sidePanel.Visible = true end
    if leftPane and leftPane.Parent then leftPane.Visible = true end
    local allowed=Nav.topToSide[name] or {}
    local allowSet={}; for _,n in ipairs(allowed) do allowSet[n]=true end
    for _,e in ipairs(Nav.sideButtons) do
        e.button.Visible=allowSet[e.name]==true
    end
    local first=nil
    for _,n in ipairs(allowed) do
        for _,e in ipairs(Nav.sideButtons) do
            if e.name==n then first=e; break end
        end
        if first then break end
    end
    if first then selectSide(first.button,first.gradient,first.name,first.page)
    else showPage(nil) end

    if Nav.sideBottomBtn then
        Nav.sideBottomBtn.Visible = (name == "Main")
    end
end

local function selectRight(btn,name,page)
    for _,e in ipairs(Nav.rightTabBtns) do
        e.button.BackgroundColor3=Color3.fromRGB(8,8,9)
        if e.label then e.label.TextColor3=COLORS.text end
    end
    Nav.selectedRight=btn
    btn.BackgroundColor3=COLORS.accent
    for _,e in ipairs(Nav.rightTabBtns) do
        if e.button==btn and e.label then e.label.TextColor3=COLORS.white end
    end
    for _,p in pairs(Nav.rightTabPgs) do p.Visible=false end
    if page then page.Visible=true end
end

-- ===================== GUI INIT =====================
local old=playerGui:FindFirstChild("DyserMenu"); if old then old:Destroy() end
local screenGui=Instance.new("ScreenGui",playerGui)
screenGui.Name="DyserMenu"; screenGui.IgnoreGuiInset=true
screenGui.ResetOnSpawn=false; screenGui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder=2147483647

-- ===================== LOGS =====================
local logCont=Instance.new("Frame",screenGui)
logCont.AnchorPoint=Vector2.new(1,1); logCont.Position=UDim2.new(1,-20,1,-20)
logCont.Size=UDim2.new(0,250,1,-40); logCont.BackgroundTransparency=1
local logLL=Instance.new("UIListLayout",logCont)
logLL.SortOrder=Enum.SortOrder.LayoutOrder; logLL.VerticalAlignment=Enum.VerticalAlignment.Bottom; logLL.Padding=UDim.new(0,8)

local function AddLog(text,col)
    col=col or COLORS.accent
    local f=Instance.new("Frame",logCont)
    f.Size=UDim2.new(1,0,0,30); f.BackgroundColor3=COLORS.panel; f.BackgroundTransparency=1; corner(f,4)
    local s=stroke(f,col,1,1)
    local t=label(f,"TextLabel",{Size=UDim2.new(1,-16,1,0),Position=UDim2.fromOffset(8,0),Text=text,TextColor3=COLORS.white,TextSize=12,Font=FONTS.bold,TextTransparency=1})
    TweenService:Create(f,TweenInfo.new(.3),{BackgroundTransparency=.1}):Play()
    TweenService:Create(s,TweenInfo.new(.3),{Transparency=0}):Play()
    TweenService:Create(t,TweenInfo.new(.3),{TextTransparency=0}):Play()
    task.delay(3.5,function()
        if not f.Parent then return end
        local a=TweenService:Create(f,TweenInfo.new(.5),{BackgroundTransparency=1})
        TweenService:Create(s,TweenInfo.new(.5),{Transparency=1}):Play()
        TweenService:Create(t,TweenInfo.new(.5),{TextTransparency=1}):Play()
        a:Play(); a.Completed:Wait(); f:Destroy()
    end)
end
_G._DLog=AddLog

-- ===================== WINDOW =====================
local window=Instance.new("Frame",screenGui)
window.Name="MenuWindow"; window.Position=UDim2.new(MENU_POS.x,0,MENU_POS.y,0)
window.Size=UDim2.new(MENU_SIZE.x,0,MENU_SIZE.y,0); window.BorderSizePixel=0; window.Visible=false
Track.WindowBG(window)
table.insert(Elems.windowFrame, window)

-- ===================== CUSTOM CURSOR API =====================
-- Rendering, styles and animation live in Module 2. Module 1 keeps only
-- this shared state/API so its controls can notify the cursor without owning it.
local cur = { inside = false, enabled = true }
local ui = {}
ui.rainbow = false
ui.rainbowHue = 0
ui.rainbowSpeed = 0.4
ui.savedAccentColor = COLORS.accent

local function bindCursorHover(obj)
    obj.MouseEnter:Connect(function()
        if cur.setHover then cur.setHover(true) end
        playsfx("hover")
    end)
    obj.MouseLeave:Connect(function()
        if cur.setHover then cur.setHover(false) end
    end)
    if obj:IsA("TextBox") then
        obj.Focused:Connect(function()
            if cur.setHover then cur.setHover(true) end
            playsfx("click")
        end)
        obj.FocusLost:Connect(function()
            if cur.setHover then cur.setHover(false) end
        end)
    end
end

local function cursorPulse()
    if cur.pulse then cur.pulse() end
end

-- Menu accent rainbow remains in Module 1; only cursor rainbow moved to Module 2.
table.insert(scriptConnections, RunService.RenderStepped:Connect(function(dt)
    if not ui.rainbow then return end
    ui.rainbowHue = (ui.rainbowHue + dt * ui.rainbowSpeed) % 1
    setAccent(Color3.fromHSV(ui.rainbowHue, 1, 1))
end))

local windowStroke = stroke(window,COLORS.accent,1,.35)
Track.Stroke(windowStroke)

local uiScale = Instance.new("UIScale",window)
uiScale.Scale = MENU_SCALE
local szLim = Instance.new("UISizeConstraint",window)
szLim.MinSize = MENU_MIN; szLim.MaxSize = MENU_MAX

-- reference resolution the menu was designed for; scale grows/shrinks
-- proportionally to the actual window size relative to this
local REF_SCREEN = Vector2.new(1920, 1080)

-- ===================== DEVICE DETECTION =====================
-- Works out what kind of device the menu is running on, so the menu can fit itself to it:
--   Console = TV / gamepad interface      Phone / Tablet = touch without a keyboard (told apart by screen size)
--   PC      = everything else (keyboard + mouse, also a PC plugged into a TV)
-- NOTE: Roblox only reports the screen size in PIXELS, never its physical size. A PC connected to a 65" 4K TV looks exactly
-- like a PC with a 4K monitor, so that case cannot be detected: pick the size yourself in Settings > Menu Size.
Nav.profileScale = { PC = 1, Tablet = 1, Phone = 1, Console = 1.3 }   -- extra scale per device kind (a console is viewed from a sofa)
Nav.detectDevice = function(viewport)
    local UIS = UserInputService
    local tenFoot = false
    pcall(function() tenFoot = game:GetService("GuiService"):IsTenFootInterface() end)
    local kind
    if tenFoot then
        kind = "Console"
    elseif UIS.TouchEnabled and not UIS.KeyboardEnabled then
        kind = (math.min(viewport.X, viewport.Y) < 600) and "Phone" or "Tablet"
    else
        kind = "PC"
    end
    local inputs = {}
    if UIS.KeyboardEnabled then table.insert(inputs, UIS.MouseEnabled and "Keyboard + Mouse" or "Keyboard") end
    if UIS.TouchEnabled then table.insert(inputs, "Touch") end
    if UIS.GamepadEnabled then table.insert(inputs, "Gamepad") end
    return { kind = kind, input = (#inputs > 0) and table.concat(inputs, " / ") or "Unknown" }
end

local function autoScaleUI()
    local screenSize = screenGui.AbsoluteSize
    if screenSize.X == 0 or screenSize.Y == 0 then return end
    Nav.device = Nav.detectDevice(screenSize)   -- re-checked on every screen change (rotation, window resize)

    -- the window's size at scale 1 (after the size limits) and the biggest scale at which it still fits the screen
    local baseW = math.clamp(MENU_SIZE.x * screenSize.X, MENU_MIN.X, MENU_MAX.X)
    local baseH = math.clamp(MENU_SIZE.y * screenSize.Y, MENU_MIN.Y, MENU_MAX.Y)
    local fit = math.min(screenSize.X * 0.96 / baseW, screenSize.Y * 0.96 / baseH)

    -- proportional scale based on how big the Roblox window currently is
    local propScale = math.min(screenSize.X / REF_SCREEN.X, screenSize.Y / REF_SCREEN.Y) * MENU_SCALE

    local targetScale = propScale
    local padding = 40

    -- phones / tablets have small screens, where the proportional scale would make the menu tiny:
    -- use the biggest scale (up to MENU_SCALE) at which the menu still fits the screen
    local kind = Nav.device.kind
    if (kind == "Phone" or kind == "Tablet") and targetScale < math.min(fit, MENU_SCALE) then
        targetScale = math.min(fit, MENU_SCALE)
    end

    -- still shrink further if the window gets too small for the menu's min size
    if screenSize.X < (MENU_MIN.X + padding) or screenSize.Y < (MENU_MIN.Y + padding) then
        local scaleX = screenSize.X / (MENU_MIN.X + padding)
        local scaleY = screenSize.Y / (MENU_MIN.Y + padding)
        targetScale = math.min(targetScale, math.min(scaleX, scaleY) * MENU_SCALE)
    end

    -- device profile (e.g. a console is viewed from far away, so it starts bigger); never past the screen edges
    local profile = Nav.profileScale[kind] or 1
    if profile ~= 1 then
        if Nav.fitToScreen == false then
            targetScale = targetScale * profile
        else
            targetScale = math.min(targetScale * profile, math.max(fit, targetScale))
        end
    end

    -- size multiplier chosen in Settings > Menu Size (1 = normal, up to 2)
    local boost = Nav.sizeBoost or 1
    Nav.normalScale = targetScale
    if boost ~= 1 then
        if Nav.fitToScreen == false then
            targetScale = targetScale * boost   -- no screen limit: the menu may grow past the screen edges
        else
            -- keep the menu inside the screen: never grow beyond 96% of the screen width / height
            targetScale = math.min(targetScale * boost, math.max(fit, targetScale))
        end
    end

    -- on big screens (4K, 65" TV) the menu grows proportionally to the resolution instead of stopping at MENU_SCALE
    -- (6 = upper scale limit; on 3840x2160 this gives roughly x1.9 at normal size)
    uiScale.Scale = math.clamp(targetScale, 0.45, 6)
    Nav.effectiveBoost = uiScale.Scale / math.max(Nav.normalScale, 0.001)   -- what was really applied (can be lower than asked)

    -- center the menu on screen using the new scale (used on startup and when opening via the "<" tab / RightShift)
    local winW = baseW * uiScale.Scale
    local winH = baseH * uiScale.Scale
    MENU_POS.x = math.clamp((screenSize.X - winW) / 2 / screenSize.X, 0, 1)
    MENU_POS.y = math.clamp((screenSize.Y - winH) / 2 / screenSize.Y, 0, 1)

    -- after a screen change (rotation, window resize) make sure an open menu is not left off-screen
    if Nav.keepOnScreen then task.delay(0.15, Nav.keepOnScreen) end
end
screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(autoScaleUI)
task.spawn(autoScaleUI)

local outerL=Instance.new("Frame",window); outerL.Position=UDim2.fromOffset(-2,-2)
outerL.Size=UDim2.new(1,4,1,4); outerL.BackgroundTransparency=1; outerL.ZIndex=window.ZIndex-1
stroke(outerL,Color3.fromRGB(16,16,16),2,0)

-- ── TOPBAR ──
local topBar=Instance.new("Frame",window)
topBar.Name="TopBar"; topBar.ZIndex=10; topBar.Size=UDim2.new(1,0,0,SIZES.topBar)
topBar.BorderSizePixel=0
Track.Panel2BG(topBar)

do
-- Logo image in the top bar next to the menu name.
-- Replace the rbxassetid below with your own to use a custom logo.
local logoImg = Instance.new("ImageLabel", topBar)
logoImg.Name = "MenuLogo"
logoImg.Position = UDim2.fromOffset(10, 3)
logoImg.Size = UDim2.fromOffset(24, 24)
logoImg.BackgroundTransparency = 1
logoImg.Image = "rbxassetid://85321985213119"

local dTitle=label(topBar,"TextLabel",{Position=UDim2.fromOffset(40,0),Size=UDim2.fromOffset(170,30),
    Text=MENU_NAME,TextSize=15,Font=Enum.Font.Michroma,TextColor3=COLORS.accent, TextXAlignment=Enum.TextXAlignment.Left})
dTitle.TextStrokeTransparency=.5; Track.TextElement(dTitle)
end

local topTabsFrame=Instance.new("ScrollingFrame",topBar)
topTabsFrame.Position=UDim2.fromOffset(220,4); topTabsFrame.Size=UDim2.new(1,-305,0,22)
topTabsFrame.BackgroundTransparency=1
topTabsFrame.BorderSizePixel=0
topTabsFrame.ScrollingDirection=Enum.ScrollingDirection.X
topTabsFrame.ScrollBarThickness=3
Track.Scrollbar(topTabsFrame)
topTabsFrame.CanvasSize=UDim2.new(0,0,0,0)
topTabsFrame.AutomaticCanvasSize=Enum.AutomaticSize.X
local topTabLL=Instance.new("UIListLayout",topTabsFrame)
topTabLL.FillDirection=Enum.FillDirection.Horizontal; topTabLL.Padding=UDim.new(0,4); topTabLL.SortOrder=Enum.SortOrder.LayoutOrder

for i,t in ipairs(TOP_TABS) do
    local btn=label(topTabsFrame,"TextButton",{Size=UDim2.fromOffset(66,22),BackgroundTransparency=0,
        BackgroundColor3=i==1 and COLORS.accent or Color3.fromRGB(8,8,9),Text="",
        TextSize=TSIZES.tab,Font=FONTS.bold,AutoButtonColor=false})
    corner(btn,3); stroke(btn,COLORS.lineLight,1,.25); bubble(btn,6,true)
    local lbl2=label(btn,"TextLabel",{Size=UDim2.new(1,0,1,0),Text=t.name,TextSize=TSIZES.tab,Font=FONTS.bold,
        TextXAlignment=Enum.TextXAlignment.Center,TextColor3=i==1 and COLORS.white or COLORS.text, Category="TopTabs"})
    lbl2.ZIndex=10

    bindCursorHover(btn)

    btn.MouseEnter:Connect(function()
        if btn ~= Nav.selectedTop then
            TweenService:Create(btn,TweenInfo.new(.15),{BackgroundColor3=Color3.fromRGB(22,22,24)}):Play()
            TweenService:Create(lbl2,TweenInfo.new(.15),{TextColor3=COLORS.white}):Play()
        end
    end)
    btn.MouseLeave:Connect(function()
        if btn ~= Nav.selectedTop then
            TweenService:Create(btn,TweenInfo.new(.15),{BackgroundColor3=Color3.fromRGB(8,8,9)}):Play()
            TweenService:Create(lbl2,TweenInfo.new(.15),{TextColor3=COLORS.text}):Play()
        end
    end)

    table.insert(Nav.topTabBtns,{button=btn,label=lbl2,name=t.name})
    btn.MouseButton1Click:Connect(function()
        playsfx("click")
        selectTop(btn,t.name)
    end)
end


local minimizeBtn=label(topBar,"TextButton",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-31,0,5), Size=UDim2.fromOffset(20,20),BackgroundTransparency=0,BackgroundColor3=Color3.fromRGB(8,8,9), Text="-",TextSize=20,Font=Enum.Font.GothamBold,AutoButtonColor=false, Category="Buttons"})
corner(minimizeBtn,4); stroke(minimizeBtn,COLORS.lineLight,1,.15); bindCursorHover(minimizeBtn)

local closeBtn=label(topBar,"TextButton",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-7,0,5), Size=UDim2.fromOffset(20,20),BackgroundTransparency=0,BackgroundColor3=Color3.fromRGB(8,8,9), Text="x",TextSize=18,Font=Enum.Font.GothamBold,AutoButtonColor=false, Category="Buttons"})
corner(closeBtn,4); stroke(closeBtn,COLORS.lineLight,1,.15); bindCursorHover(closeBtn)
for _, topBarObject in ipairs(topBar:GetDescendants()) do
    if topBarObject:IsA("GuiObject") then topBarObject.ZIndex = math.max(topBarObject.ZIndex, 10) end
end

-- ── BODY ──
body=Instance.new("Frame",window)
body.Name="Body"; body.Position=UDim2.fromOffset(0,SIZES.topBar)
body.Size=UDim2.new(1,0,1,-SIZES.topBar); body.BorderSizePixel=0
Track.WindowBG(body)

sidePanel=Instance.new("ScrollingFrame",body)
sidePanel.Name="Side"; sidePanel.Size=UDim2.new(0,SIZES.sideW,1,0)
sidePanel.BorderSizePixel=0
sidePanel.ScrollingDirection=Enum.ScrollingDirection.Y
sidePanel.ScrollBarThickness=3
Track.Scrollbar(sidePanel)
sidePanel.CanvasSize=UDim2.new(0,0,0,0)
sidePanel.AutomaticCanvasSize=Enum.AutomaticSize.Y
Track.PanelBG(sidePanel)
pad(sidePanel,5,5,38,0)
local sideLL=Instance.new("UIListLayout",sidePanel); sideLL.Padding=UDim.new(0,6); sideLL.SortOrder=Enum.SortOrder.LayoutOrder

-- Bottom button in side panel
Nav.sideBottomBtn=Instance.new("TextButton",body)
Nav.sideBottomBtn.Name="SideBottomBtn"
Nav.sideBottomBtn.AnchorPoint=Vector2.new(0,0)
Nav.sideBottomBtn.Position=UDim2.new(0,5,0,8)
Nav.sideBottomBtn.Size=UDim2.new(0,SIZES.sideW-10,0,SIZES.rowH)
Nav.sideBottomBtn.BackgroundColor3=COLORS.accent
Nav.sideBottomBtn.BorderSizePixel=0
Nav.sideBottomBtn.Text=""; Nav.sideBottomBtn.AutoButtonColor=false
Nav.sideBottomBtn.Visible=false -- скрыт по умолчанию: это системная кнопка для старой захардкоженной
                                  -- вкладки "Main", которой больше нет — показывать нечего пока
                                  -- явно не выбрана системная вкладка с таким именем
corner(Nav.sideBottomBtn,4); Track.BG(Nav.sideBottomBtn); bubble(Nav.sideBottomBtn,8,true,nil,nil,true); bindCursorHover(Nav.sideBottomBtn)
local sideBottomLbl=label(Nav.sideBottomBtn,"TextLabel",{Size=UDim2.new(1,0,1,0),Text="Main",TextSize=TSIZES.sideTab,Font=FONTS.bold,TextXAlignment=Enum.TextXAlignment.Center, Category="SideTabs"})
sideBottomLbl.ZIndex=10
local sbScale=Instance.new("UIScale",Nav.sideBottomBtn)
Nav.sideBottomBtn.MouseEnter:Connect(function() TweenService:Create(Nav.sideBottomBtn,TweenInfo.new(.12),{BackgroundColor3=scaledC(COLORS.accent,1.15)}):Play(); TweenService:Create(sbScale,TweenInfo.new(.12),{Scale=1.04}):Play() end)
Nav.sideBottomBtn.MouseLeave:Connect(function() TweenService:Create(Nav.sideBottomBtn,TweenInfo.new(.12),{BackgroundColor3=COLORS.accent}):Play(); TweenService:Create(sbScale,TweenInfo.new(.12),{Scale=1}):Play() end)
Nav.sideBottomBtn.MouseButton1Click:Connect(function()
    playsfx("click")
    TweenService:Create(Nav.sideBottomBtn,TweenInfo.new(.08),{BackgroundColor3=COLORS.accentDk}):Play()
    task.delay(.08,function() if Nav.sideBottomBtn.Parent then TweenService:Create(Nav.sideBottomBtn,TweenInfo.new(.12),{BackgroundColor3=COLORS.accent}):Play() end end)
    if addHistoryEntry then addHistoryEntry("🔘 Main", COLORS.accent) end
end)

local sideDivLine=Instance.new("Frame",body)
sideDivLine.Position=UDim2.fromOffset(SIZES.sideW,0); sideDivLine.Size=UDim2.new(0,2,1,0)
sideDivLine.BackgroundColor3=Color3.fromRGB(18,18,19); sideDivLine.BorderSizePixel=0

-- ── SIDE PANEL HOVER EXPAND ──
-- Плавно расширяет боковую панель при наведении курсора, не двигая
-- остальной layout (mainZone/divider остаются на месте, панель просто
-- "наезжает" поверх них благодаря увеличенному ZIndex).
do
    local SIDE_EXPANDED_W = SIZES.sideW + 48

    sidePanel.ZIndex = 6
    Nav.sideBottomBtn.ZIndex = 7

    local sideExpandTween = TweenInfo.new(.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local sideCollapseTween = TweenInfo.new(.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

    local function expandSide()
        TweenService:Create(sidePanel, sideExpandTween, {Size = UDim2.new(0, SIDE_EXPANDED_W, 1, 0)}):Play()
        TweenService:Create(Nav.sideBottomBtn, sideExpandTween, {Size = UDim2.new(0, SIDE_EXPANDED_W - 10, 0, SIZES.rowH)}):Play()
    end
    local function collapseSide()
        TweenService:Create(sidePanel, sideCollapseTween, {Size = UDim2.new(0, SIZES.sideW, 1, 0)}):Play()
        TweenService:Create(Nav.sideBottomBtn, sideCollapseTween, {Size = UDim2.new(0, SIZES.sideW - 10, 0, SIZES.rowH)}):Play()
    end

    sidePanel.MouseEnter:Connect(expandSide)
    Nav.sideBottomBtn.MouseEnter:Connect(expandSide)

    sidePanel.MouseLeave:Connect(collapseSide)
    Nav.sideBottomBtn.MouseLeave:Connect(collapseSide)
end

local mainZone=Instance.new("Frame",body)
mainZone.Name="Main"; mainZone.Position=UDim2.fromOffset(SIZES.sideW+2,0)
mainZone.Size=UDim2.new(1,-(SIZES.sideW+2),1,0); mainZone.BorderSizePixel=0
Track.WindowBG(mainZone)

local subTabBar=Instance.new("Frame",mainZone)
subTabBar.Size=UDim2.new(1,0,0,22); subTabBar.BorderSizePixel=0
Track.PanelBG(subTabBar)

local function tinyArrow(parent)
    local a=label(parent,"TextButton",{AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-5,.5,0), Size=UDim2.fromOffset(14,14),BackgroundTransparency=0,BackgroundColor3=Color3.fromRGB(8,8,9), Text="^",TextSize=10,Font=Enum.Font.GothamBold,AutoButtonColor=false, Category="Buttons"})
    corner(a,3); stroke(a,COLORS.line,1,.15); bindCursorHover(a); return a
end

local genTab=label(subTabBar,"TextLabel",{Size=UDim2.new(0,Nav.leftW,1,0),Text="General",TextSize=12, Category="Labels"})
pad(genTab,9); local genArrow=tinyArrow(genTab)
local prevTab=label(subTabBar,"TextLabel",{Position=UDim2.fromOffset(Nav.leftW,0),Size=UDim2.new(1,-Nav.leftW,1,0),Text="Preview",TextSize=12, Category="Labels"})
pad(prevTab,9); local prevArrow=tinyArrow(prevTab)
local subDiv=Instance.new("Frame",subTabBar); subDiv.Position=UDim2.fromOffset(Nav.leftW,0)
subDiv.Size=UDim2.fromOffset(1,22); subDiv.BackgroundColor3=COLORS.line; subDiv.BorderSizePixel=0

contentZone=Instance.new("Frame",mainZone)
contentZone.Name="Content"; contentZone.Position=UDim2.fromOffset(0,22)
contentZone.Size=UDim2.new(1,0,1,-22); contentZone.BorderSizePixel=0
Track.WindowBG(contentZone)

leftPane=Instance.new("Frame",contentZone)
leftPane.Name="LeftPane"; leftPane.Size=UDim2.new(0,Nav.leftW,1,0)
leftPane.BorderSizePixel=0; leftPane.ClipsDescendants=true
Track.WindowBG(leftPane)
activeLeftPane = leftPane -- по умолчанию активна системная левая панель

local leftDivLine=Instance.new("Frame",contentZone)
leftDivLine.Position=UDim2.fromOffset(Nav.leftW,0); leftDivLine.Size=UDim2.new(0,1,1,0)
leftDivLine.BackgroundColor3=Color3.fromRGB(20,20,21); leftDivLine.BorderSizePixel=0

for _,name in ipairs(SIDE_TABS) do
    local btn=label(sidePanel,"TextButton",{Size=UDim2.new(1,0,0,SIZES.rowH), BackgroundColor3=Color3.fromRGB(17,17,18),Text="",Font=Enum.Font.Gotham, AutoButtonColor=false,TextColor3=COLORS.white,Visible=false})
    corner(btn,4)
    local inactiveStroke=stroke(btn,COLORS.lineLight,1,.2)
    local activeStroke=stroke(btn,COLORS.accent,1,0)
    activeStroke.Transparency=1
    table.insert(Acc.strokes,activeStroke)
    local gr=gradient(btn,Color3.fromRGB(23,23,24),Color3.fromRGB(9,9,10),90)
    local fillGrad=Instance.new("UIGradient",btn)
    fillGrad.Color=ColorSequence.new({ ColorSequenceKeypoint.new(0, COLORS.accentDk), ColorSequenceKeypoint.new(1, COLORS.accentDk), })
    fillGrad.Transparency=NumberSequence.new({ NumberSequenceKeypoint.new(0,.3), NumberSequenceKeypoint.new(0.6,.75), NumberSequenceKeypoint.new(1,1), })
    fillGrad.Rotation=0
    fillGrad.Enabled=false
    table.insert(Acc.grads,fillGrad)
    bubble(btn,8,true)
    local lbl3=label(btn,"TextLabel",{Name="SideTabText",Size=UDim2.new(1,0,1,0),Text=name,TextSize=TSIZES.sideTab, Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Center,TextColor3=COLORS.text, Category="SideTabs"})
    lbl3.TextScaled=true; lbl3.ZIndex=10; pad(lbl3,4,4)
    bindCursorHover(btn)
    local uiScaleSideBtn = Instance.new("UIScale", btn)
    btn.MouseEnter:Connect(function() TweenService:Create(uiScaleSideBtn,TweenInfo.new(.15),{Scale=1.02}):Play() end)
    btn.MouseLeave:Connect(function() TweenService:Create(uiScaleSideBtn,TweenInfo.new(.15),{Scale=1}):Play() end)

    local page=Instance.new("ScrollingFrame",leftPane)
    page.Name=name.."Page"; page.Size=UDim2.new(1,0,1,0)
    page.BorderSizePixel=0
    Track.WindowBG(page)
    page.ScrollBarThickness=3; Track.Scrollbar(page)
    page.CanvasSize=UDim2.fromOffset(0,0); page.AutomaticCanvasSize=Enum.AutomaticSize.Y;
    page.Visible=false
    pad(page,6,2,2)
    local pLL=Instance.new("UIListLayout",page); pLL.SortOrder=Enum.SortOrder.LayoutOrder; pLL.Padding=UDim.new(0,0)

    Nav.tabPages[name]=page
    local entry={button=btn,gradient=gr,fillGrad=fillGrad,activeStroke=activeStroke,inactiveStroke=inactiveStroke,name=name,page=page}
    table.insert(Nav.sideButtons,entry)
    btn.MouseButton1Click:Connect(function() 
        playsfx("click")
        selectSide(btn,gr,name,page) 
    end)
end

