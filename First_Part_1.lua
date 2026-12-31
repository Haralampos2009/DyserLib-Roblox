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

