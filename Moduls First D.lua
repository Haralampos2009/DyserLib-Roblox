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
