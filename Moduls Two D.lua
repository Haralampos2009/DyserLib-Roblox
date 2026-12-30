-- ===================== DYSER LOADER (second module) =====================
-- Loads the menu from a link and adds the right-hand tabs and all the extras to it.
-- The library itself (the first module) is hosted on GitHub. The third module loads THIS file and builds the left tabs.
--   * (the left tabs Main / Misc and the player window are in the third module, which loads this one)
--   * Info        = the right-hand Info tab (player, game and device information)
--   * Settings    = the right-hand Settings tab (hotkey, menu size, off-screen drag, rejoin, stats window, HINTS on/off, sound)
--   * History     = the right-hand History tab (every action the menu records, with revert buttons)
--   * Cursor      = the right-hand Cursor tab (settings of the custom cursor)
--   * Search      = the search box under the right-hand tabs (the first module has no search): finds any function,
--                   section or tab, also one you moved to another tab, and opens it
--   * Smooth sections = the ^ arrow of a section folds / opens its functions with an animation; the same for the arrows
--                   next to General / Preview (whole panels) and for dropdown arrows
--   Both are built here so that the first module stays small
--   * Draggable tabs / movable functions / hints = at the very end: drag tabs along their bar, hold Left Shift and drag a
--     function to move it, and rest the mouse on a tab or function to see what it does

-- ── Quiet console and "generations" ────────────────────────────────────
-- Nothing is written to the F9 console unless getgenv().DyserVerbose (or _G.DyserVerbose) is true: Settings > Console switches
-- it, and you can set it to true before running the script to see what happens while the menu starts.
-- Every start of this file raises the "generation". Listeners on the game's own services (keys, frames) disconnect
-- themselves when a newer generation exists, so restarting the menu (the factory reset of the third module) leaves
-- nothing running from the old menu.
local rawPrint, rawWarn = print, warn
local function verbose()
    if rawget(_G, "DyserVerbose") then return true end
    local ok, env = pcall(function() return getgenv and getgenv() end)
    return (ok and env and env.DyserVerbose) == true
end
local function print(...) if verbose() then rawPrint(...) end end
local function warn(...) if verbose() then rawWarn(...) end end
_G.DyserGeneration = (rawget(_G, "DyserGeneration") or 0) + 1
local generation = _G.DyserGeneration
local function gconnect(signal, fn)
    local connection
    connection = signal:Connect(function(...)
        if rawget(_G, "DyserGeneration") ~= generation then connection:Disconnect(); return end
        return fn(...)
    end)
    return connection
end

-- The first module (the library) is loaded from GitHub. The file name in the link is URL-encoded: "First%20Models.txt"
-- is the file "First Models.txt".
local BASE = "https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/refs/heads/main/"
local VERSIONS = {
    { name = "Moduls First D", url = BASE .. "Moduls%20First%20D.lua" },
}

-- ── 1. Load the library ────────────────────────────────────────────────
-- Every step is checked on its own, so the message tells you exactly what went wrong
-- (a plain loadstring(game:HttpGet(URL))() would hide the real reason behind "attempt to call a nil value").
if type(loadstring) ~= "function" then
    warn("[Dyser] loadstring is not available here. Run this script in an executor, or enable LoadStringEnabled.")
    return
end

local source, Dyser
for _, version in ipairs(VERSIONS) do
    local okGet, body = pcall(function() return game:HttpGet(version.url) end)
    if not okGet then
        warn("[Dyser] Download of the " .. version.name .. " first module failed (link or connection): " .. tostring(body))
    elseif type(body) ~= "string" or #body < 2000 then
        warn("[Dyser] The link of the " .. version.name .. " first module did not return it. It returned: " .. tostring(body):sub(1, 150))
    else
        local chunk, compileError = loadstring(body)
        if not chunk then
            warn("[Dyser] The " .. version.name .. " first module has an error and cannot start: " .. tostring(compileError))
        else
            local ok, library = pcall(chunk)
            if ok and type(library) == "table" then
                source, Dyser = body, library
                print("[Dyser] First module loaded (" .. version.name .. ", " .. #body .. " bytes).")
                break
            end
            warn("[Dyser] The " .. version.name .. " first module crashed while starting: " .. tostring(library))
        end
    end
end
if not Dyser then return end

local Window = Dyser:GetWindow()

-- ── 2. Left tabs ───────────────────────────────────────────────────────
-- The tabs with your own functions (Main, Misc, ...) are not here: they live in the THIRD module, which loads this one and
-- builds them on top of it (see what this file returns at the very end).

-- ── 3. Right-hand tabs: Info, Settings, History, Cursor ────────────────
-- The first module only provides the building blocks (Window:AddRightTab, the Dyser.UI toolkit, the history log, the sound / hotkey API).
if not Window.AddRightTab or not Dyser.UI then
    warn("[Dyser] The first module on GitHub is outdated (no AddRightTab): upload the new first module to GitHub. Info, Settings, History and Cursor tabs skipped.")
    return
end

local UI = Dyser.UI
local label, corner, stroke = UI.label, UI.corner, UI.stroke
local bindCursorHover, addTT, playsfx = UI.bindCursorHover, UI.addTT, UI.playsfx
local Acc, COLORS, FONTS, RS, Nav = UI.Acc, UI.COLORS, UI.FONTS, UI.RS, UI.Nav

-- ── Registry of controls ───────────────────────────────────────────────
-- Dropdowns, text boxes and key rebinds of the tab API cannot be read back or set from outside, so every one that is created
-- (here, or by the third module) is written down with the function that applies its value: Nav.controls = { { kind, name,
-- options, default, apply }, ... }. The third module uses it to copy the whole menu into a preset link and to load one.
local controls = {}
Nav.controls = controls
local function wrapTab(tab)
    if type(tab) ~= "table" or rawget(tab, "DyserWrapped") then return tab end
    rawset(tab, "DyserWrapped", true)
    for _, method in ipairs({ "AddDropdown", "AddInput", "AddRebind" }) do
        local original = tab[method]
        if type(original) == "function" then
            tab[method] = function(self, opts, ...)
                opts = opts or {}
                local callback = opts.Callback
                opts.Callback = function(...) if callback then return callback(...) end end   -- the same function, kept
                controls[#controls + 1] = { kind = method, name = opts.Text, options = opts.Options, default = opts.Default, apply = opts.Callback }
                return original(self, opts, ...)
            end
        end
    end
    local rawSubTabs = tab.AddSubTabs
    if type(rawSubTabs) == "function" then
        tab.AddSubTabs = function(self, ...)
            local subs = { rawSubTabs(self, ...) }
            for _, s in ipairs(subs) do wrapTab(s) end
            return table.unpack(subs)
        end
    end
    return tab
end
local rawAddRightTab, rawAddTopTab = Window.AddRightTab, Window.AddTopTab
Window.AddRightTab = function(self, ...) return wrapTab(rawAddRightTab(self, ...)) end
Window.AddTopTab = function(self, ...)
    local top = rawAddTopTab(self, ...)
    if type(top) == "table" and top.AddSideTab and not rawget(top, "DyserWrapped") then
        rawset(top, "DyserWrapped", true)
        local rawAddSideTab = top.AddSideTab
        top.AddSideTab = function(s, ...) return wrapTab(rawAddSideTab(s, ...)) end
    end
    return top
end
local screenGui, uiScale = UI.screenGui, UI.uiScale
local Track, gradient = UI.Track, UI.gradient
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local function AddLog(text, color) Dyser:AddLog(text, color) end

-- Runs one part of the setup. If it fails, the error is printed with the name of the part and the other parts still run.
local function safe(name, fn)
    local ok, err = pcall(fn)
    if not ok then warn("[Dyser] " .. name .. " failed: " .. tostring(err)) end
end

-- ── Hint system ────────────────────────────────────────────────────────
-- A small box that appears when the mouse rests on a tab or function for a moment. It is built here (instead of using
-- the library's addTT) so that Settings > Hints > Show Hints can switch every hint of this module on and off.
-- Nav.hintsEnabled = the switch; Nav.hideHint() = hide the box at once.
Nav.hintsEnabled = true
safe("Hint system", function()
    local RunService = game:GetService("RunService")
    local box = Instance.new("TextLabel")
    box.Name = "DyserHint"; box.Visible = false; box.Active = false; box.ZIndex = 10000
    box.AutomaticSize = Enum.AutomaticSize.XY; box.Size = UDim2.fromOffset(0, 0)
    box.BackgroundColor3 = Color3.fromRGB(12, 12, 13); box.BackgroundTransparency = 0.05; box.BorderSizePixel = 0
    box.TextColor3 = COLORS.text; box.Font = FONTS.default; box.TextSize = 12; box.Text = ""
    box.TextWrapped = true; box.TextXAlignment = Enum.TextXAlignment.Left; box.TextYAlignment = Enum.TextYAlignment.Center
    corner(box, 4); Track.Stroke(stroke(box, COLORS.accent, 1, 0.2))
    local padding = Instance.new("UIPadding", box)
    padding.PaddingLeft = UDim.new(0, 8); padding.PaddingRight = UDim.new(0, 8)
    padding.PaddingTop = UDim.new(0, 5); padding.PaddingBottom = UDim.new(0, 5)
    local limit = Instance.new("UISizeConstraint", box); limit.MaxSize = Vector2.new(300, 1000)   -- longer hints wrap
    box.Parent = screenGui

    local current, token = nil, 0   -- the element the mouse is on now; a counter that cancels a pending show
    local function hide() token += 1; current = nil; box.Visible = false end
    Nav.hideHint = hide

    -- keeps the box next to the mouse and inside the screen
    local function place()
        local mp, size, screen = UserInputService:GetMouseLocation(), box.AbsoluteSize, screenGui.AbsoluteSize
        local x = math.min(mp.X + 16, screen.X - size.X - 4)
        local y = mp.Y + 20
        if y + size.Y > screen.Y - 4 then y = mp.Y - size.Y - 12 end   -- no room below: show it above the mouse
        box.Position = UDim2.fromOffset(math.max(4, x), math.max(4, y))
    end
    gconnect(RunService.RenderStepped, function()
        if not box.Visible then return end
        local win = screenGui:FindFirstChild("MenuWindow")
        if not Nav.hintsEnabled or not win or not win.Visible then hide(); return end
        place()
    end)

    -- replaces the library's addTT for everything in this module
    addTT = function(inst, text)
        inst.MouseEnter:Connect(function()
            if not Nav.hintsEnabled then return end
            token += 1
            local mine = token
            current = inst
            task.delay(0.4, function()   -- the mouse has to rest for a moment first
                if mine ~= token or current ~= inst or not Nav.hintsEnabled then return end
                local win = screenGui:FindFirstChild("MenuWindow")
                if not win or not win.Visible then return end
                box.Text = Nav.tr and Nav.tr(text) or text   -- in the chosen language
                box.TextSize = math.clamp(math.floor(12 * uiScale.Scale + 0.5), 11, 26)
                box.Visible = true
                place()
            end)
        end)
        inst.MouseLeave:Connect(function() if current == inst then hide() end end)
    end
end)

-- ── Language ───────────────────────────────────────────────────────────
-- English is the language of the menu. Settings > Language > Русский shows every text that has a translation in Russian:
-- tab, section and function names, buttons, hints, notes. It works on the finished menu: a text object whose text is a known
-- English text is switched to Russian (its English text is kept in the attribute "DyserEN"), and back when you choose English.
-- Texts that are made up while the menu runs (numbers, names of players, log lines) stay as they are.
-- Nav.textOf(label) is the English text of a label: the code that looks things up by name uses it, so a translated menu works
-- exactly like the English one. Other modules add their own words with Nav.addTranslations({ ["English"] = "Русский" }).
local PACKS = { ru = {}, el = {}, zh = {} }   -- one English -> translation table per language
local TRANSLATIONS, REVERSE = PACKS.ru, {}     -- the table of the chosen language and its reverse
Nav.language = "en"
local TEXT_CLASSES = { TextLabel = true, TextButton = true, TextBox = true }

Nav.textOf = function(obj) return obj:GetAttribute("DyserEN") or obj.Text end
Nav.en = function(text) return REVERSE[text] or text end
Nav.tr = function(text) if Nav.language ~= "en" then return TRANSLATIONS[text] or text end return text end

local function translateObject(obj)   -- shows one text object in Russian when its text is a known English text
    local en, text = obj:GetAttribute("DyserEN"), obj.Text
    if en and TRANSLATIONS[en] == text then
        -- already shown in Russian
    elseif TRANSLATIONS[text] then
        obj:SetAttribute("DyserEN", text); obj.Text = TRANSLATIONS[text]
    elseif en then
        obj:SetAttribute("DyserEN", nil)   -- the code wrote a new text meanwhile: the old English one is forgotten
    end
    if obj:IsA("TextBox") then   -- the grey hint text of a box
        local enHolder, holder = obj:GetAttribute("DyserENPH"), obj.PlaceholderText
        if enHolder and TRANSLATIONS[enHolder] == holder then
        elseif TRANSLATIONS[holder] then obj:SetAttribute("DyserENPH", holder); obj.PlaceholderText = TRANSLATIONS[holder]
        elseif enHolder then obj:SetAttribute("DyserENPH", nil) end
    end
end
local function untranslateObject(obj)   -- back to English
    local en = obj:GetAttribute("DyserEN")
    if en then
        if TRANSLATIONS[en] == obj.Text then obj.Text = en end
        obj:SetAttribute("DyserEN", nil)
    end
    if obj:IsA("TextBox") then
        local enHolder = obj:GetAttribute("DyserENPH")
        if enHolder then
            if TRANSLATIONS[enHolder] == obj.PlaceholderText then obj.PlaceholderText = enHolder end
            obj:SetAttribute("DyserENPH", nil)
        end
    end
end
local function scanLanguage(toEnglish)
    for _, d in ipairs(screenGui:GetDescendants()) do
        if TEXT_CLASSES[d.ClassName] then
            if toEnglish then untranslateObject(d) else translateObject(d) end
        end
    end
end

Nav.setLanguage = function(lang)
    if not PACKS[lang] then lang = "en" end
    scanLanguage(true)   -- back to English first, while the old table is still the current one
    Nav.language = lang
    TRANSLATIONS, REVERSE = PACKS[lang] or PACKS.ru, {}
    for en, word in pairs(TRANSLATIONS) do REVERSE[word] = en end
    if lang ~= "en" then scanLanguage(false) end
end
Nav.addPack = function(lang, words)   -- adds words to one language
    for en, word in pairs(words) do
        PACKS[lang][en] = word
        if PACKS[lang] == TRANSLATIONS then REVERSE[word] = en end
    end
    if Nav.language == lang then scanLanguage(false) end
end
Nav.addTranslations = function(words) Nav.addPack("ru", words) end   -- the other modules call this with Russian words

task.spawn(function()   -- texts that the menu changes while it runs (the library rewrites some labels) are caught here
    while screenGui.Parent do
        task.wait(0.5)
        if Nav.language ~= "en" and screenGui.Enabled then pcall(scanLanguage, false) end
    end
end)
screenGui.DescendantAdded:Connect(function(d)   -- things that appear later (lists, windows, notes)
    if Nav.language ~= "en" and TEXT_CLASSES[d.ClassName] then task.defer(translateObject, d) end
end)

Nav.addPack("el", {
    ["Interface Style"] = "Στυλ διεπαφής",
    ["Rainbow Mode"] = "Λειτουργία ουράνιου τόξου",
    ["TopBar"] = "Επάνω μπάρα",
    ["Tab Size"] = "Μέγεθος καρτελών",
    ["Element Size"] = "Μέγεθος στοιχείων",
    ["Info"] = "Πληροφορίες",
    ["Settings"] = "Ρυθμίσεις",
    ["Menu"] = "Μενού",
    ["System"] = "Σύστημα",
    ["Tab 4"] = "Καρτέλα 4",
    ["Tab 5"] = "Καρτέλα 5",
    ["Tab 6"] = "Καρτέλα 6",
    ["History"] = "Ιστορικό",
    ["Themes"] = "Θέματα",
    ["Cursor"] = "Δείκτης",
    ["Cursor Style"] = "Στυλ δείκτη",
    ["Trash"] = "Κάδος",
    ["General"] = "Γενικά",
    ["Main"] = "Κύρια",
    ["Window"] = "Παράθυρο",
    ["Server"] = "Διακομιστής",
    ["Layout"] = "Διάταξη",
    ["Hints"] = "Υποδείξεις",
    ["Sound Feedback"] = "Ήχοι",
    ["Player"] = "Παίκτης",
    ["Character"] = "Χαρακτήρας",
    ["Game"] = "Παιχνίδι",
    ["Device"] = "Συσκευή",
    ["Preview"] = "Προεπισκόπηση",
    ["Colors"] = "Χρώματα",
    ["Hotkeys"] = "Συντομεύσεις",
    ["Console"] = "Κονσόλα",
    ["Language"] = "Γλώσσα",
    ["Unwanted functions"] = "Περιττές λειτουργίες",
    ["Palettes"] = "Παλέτες",
    ["UI Styling"] = "Εμφάνιση",
    ["Element Scaling"] = "Κλίμακα στοιχείων",
    ["Tab Scaling"] = "Κλίμακα καρτελών",
    ["Stats"] = "Στατιστικά",
    ["Display Name"] = "Εμφανιζόμενο όνομα",
    ["Username"] = "Όνομα χρήστη",
    ["User ID"] = "ID χρήστη",
    ["Account Created"] = "Ημ. δημιουργίας λογαριασμού",
    ["Account Age"] = "Ηλικία λογαριασμού",
    ["Membership"] = "Συνδρομή",
    ["Team"] = "Ομάδα",
    ["Health"] = "Υγεία",
    ["Walk Speed"] = "Ταχύτητα βάδισης",
    ["Jump"] = "Άλμα",
    ["Position"] = "Θέση",
    ["Rig Type"] = "Τύπος σκελετού",
    ["Name"] = "Όνομα",
    ["Place ID"] = "ID τοποθεσίας",
    ["Universe ID"] = "ID σύμπαντος",
    ["Server (Job) ID"] = "ID διακομιστή",
    ["Creator"] = "Δημιουργός",
    ["Creator ID"] = "ID δημιουργού",
    ["Creator Type"] = "Τύπος δημιουργού",
    ["Place Version"] = "Έκδοση",
    ["Created"] = "Δημιουργήθηκε",
    ["Updated"] = "Ενημερώθηκε",
    ["Players"] = "Παίκτες",
    ["Server Age"] = "Ηλικία διακομιστή",
    ["Private Server"] = "Ιδιωτικός διακομιστής",
    ["Your Country"] = "Η χώρα σας",
    ["Input"] = "Είσοδος",
    ["Screen (px)"] = "Οθόνη (px)",
    ["Click to copy"] = "Κλικ για αντιγραφή",
    ["Yes"] = "Ναι",
    ["No"] = "Όχι",
    ["None"] = "Κανένα",
    ["Premium"] = "Premium",
    ["none"] = "κανένα",
    ["loading..."] = "φόρτωση...",
    ["not found"] = "δεν βρέθηκε",
    ["none (Studio)"] = "κανένα (Studio)",
    ["Open / Close Menu"] = "Άνοιγμα / Κλείσιμο μενού",
    ["Menu Size"] = "Μέγεθος μενού",
    ["Menu Scale"] = "Κλίμακα μενού",
    ["Allow Off-Screen Drag"] = "Σύρσιμο εκτός οθόνης",
    ["Rejoin"] = "Επανασύνδεση",
    ["Server Hop"] = "Αλλαγή διακομιστή",
    ["Hop To"] = "Μετάβαση σε",
    ["Random server"] = "Τυχαίος διακομιστής",
    ["Fewest players"] = "Λιγότεροι παίκτες",
    ["Most players"] = "Περισσότεροι παίκτες",
    ["Stats Window"] = "Παράθυρο στατιστικών",
    ["Show Hints"] = "Εμφάνιση υποδείξεων",
    ["Move Functions"] = "Μετακίνηση λειτουργιών",
    ["Sound Enabled"] = "Ήχος ενεργός",
    ["Volume"] = "Ένταση",
    ["Auto (x1)"] = "Αυτόματο (x1)",
    ["Small (x0.75)"] = "Μικρό (x0.75)",
    ["Large (x1.25)"] = "Μεγάλο (x1.25)",
    ["Extra Large (x1.5)"] = "Πολύ μεγάλο (x1.5)",
    ["Huge (x1.75)"] = "Τεράστιο (x1.75)",
    ["Maximum (x2)"] = "Μέγιστο (x2)",
    ["Console Output (F9)"] = "Έξοδος κονσόλας (F9)",
    ["Overlay"] = "Επικάλυψη",
    ["Accent Color (Buttons, etc.)"] = "Χρώμα έμφασης (κουμπιά κ.λπ.)",
    ["Rainbow Speed"] = "Ταχύτητα ουράνιου τόξου",
    ["Rainbow"] = "Ουράνιο τόξο",
    ["Panel Color"] = "Χρώμα πίνακα",
    ["Panel2 Color"] = "Χρώμα πίνακα 2",
    ["Text Color (Global)"] = "Χρώμα κειμένου",
    ["Scrollbar Color"] = "Χρώμα μπάρας κύλισης",
    ["Transparency"] = "Διαφάνεια",
    ["Side Panel"] = "Πλαϊνός πίνακας",
    ["Window Background"] = "Φόντο παραθύρου",
    ["Window BG"] = "Φόντο παραθύρου",
    ["Bubble Theme"] = "Θέμα με φυσαλίδες",
    ["Solid Theme"] = "Απλό θέμα",
    ["Top Tabs Size"] = "Μέγεθος επάνω καρτελών",
    ["Side Tabs Size"] = "Μέγεθος πλαϊνών καρτελών",
    ["Regular Buttons Size"] = "Μέγεθος κουμπιών",
    ["Copy / Save Buttons Size"] = "Μέγεθος κουμπιών αντιγραφής",
    ["Input Fields Size"] = "Μέγεθος πεδίων εισόδου",
    ["Slider Text Size"] = "Μέγεθος κειμένου ρυθμιστικών",
    ["Palette Text Size"] = "Μέγεθος κειμένου παλέτας",
    ["Other Text Size"] = "Μέγεθος άλλου κειμένου",
    ["Enable Cursor"] = "Ενεργοποίηση δείκτη",
    ["Cursor Color"] = "Χρώμα δείκτη",
    ["Cursor Rainbow Speed"] = "Ταχύτητα χρωμάτων δείκτη",
    ["Spin"] = "Περιστροφή",
    ["Spin Speed"] = "Ταχύτητα περιστροφής",
    ["Ring Size"] = "Μέγεθος δακτυλίου",
    ["Dot Size"] = "Μέγεθος κουκκίδας",
    ["Cross Size"] = "Μέγεθος σταυρού",
    ["Glow Size"] = "Μέγεθος λάμψης",
    ["Glow Alpha"] = "Διαφάνεια λάμψης",
    ["Ring Alpha"] = "Διαφάνεια δακτυλίου",
    ["Put a function away"] = "Απόκρυψη λειτουργίας",
    ["Put a tab away"] = "Απόκρυψη καρτέλας",
    ["Choose..."] = "Επιλέξτε...",
    ["Restore"] = "Επαναφορά",
    ["Type to filter..."] = "Πληκτρολογήστε για φίλτρο...",
    ["  nothing to put away"] = "  τίποτα για απόκρυψη",
    ["Search anything..."] = "Αναζήτηση...",
    ["Search elements..."] = "Αναζήτηση στοιχείων...",
    ["  Nothing found"] = "  Δεν βρέθηκε τίποτα",
    ["top tab (all its tabs)"] = "επάνω καρτέλα (όλες οι καρτέλες)",
    ["Clear"] = "Εκκαθάριση",
    ["Join our Discord!"] = "Μπείτε στο Discord μας!",
    ["Join"] = "Είσοδος",
    ["Factory Reset"] = "Εργοστασιακή επαναφορά",
    ["Reset to Factory Settings"] = "Επαναφορά εργοστασιακών ρυθμίσεων",
    ["Config Link"] = "Σύνδεσμος ρυθμίσεων",
    ["Copy Preset Link"] = "Αντιγραφή συνδέσμου",
    ["Paste Link"] = "Επικόλληση συνδέσμου",
    ["Load From Link"] = "Φόρτωση από σύνδεσμο",
    ["Account"] = "Λογαριασμός",
    ["New Year"] = "Πρωτοχρονιά",
    ["New Year Theme"] = "Πρωτοχρονιάτικο θέμα",
    ["Launch Fireworks"] = "Πυροτεχνήματα",
})
Nav.addPack("zh", {
    ["Interface Style"] = "界面风格",
    ["Rainbow Mode"] = "彩虹模式",
    ["TopBar"] = "顶栏",
    ["Tab Size"] = "标签大小",
    ["Element Size"] = "元素大小",
    ["Info"] = "信息",
    ["Settings"] = "设置",
    ["Menu"] = "菜单",
    ["System"] = "系统",
    ["Tab 4"] = "标签 4",
    ["Tab 5"] = "标签 5",
    ["Tab 6"] = "标签 6",
    ["History"] = "历史",
    ["Themes"] = "主题",
    ["Cursor"] = "光标",
    ["Cursor Style"] = "光标样式",
    ["Trash"] = "回收站",
    ["General"] = "常规",
    ["Main"] = "主页",
    ["Window"] = "窗口",
    ["Server"] = "服务器",
    ["Layout"] = "布局",
    ["Hints"] = "提示",
    ["Sound Feedback"] = "声音反馈",
    ["Player"] = "玩家",
    ["Character"] = "角色",
    ["Game"] = "游戏",
    ["Device"] = "设备",
    ["Preview"] = "预览",
    ["Colors"] = "颜色",
    ["Hotkeys"] = "快捷键",
    ["Console"] = "控制台",
    ["Language"] = "语言",
    ["Unwanted functions"] = "不需要的功能",
    ["Palettes"] = "调色板",
    ["UI Styling"] = "界面样式",
    ["Element Scaling"] = "元素缩放",
    ["Tab Scaling"] = "标签缩放",
    ["Stats"] = "统计",
    ["Display Name"] = "显示名称",
    ["Username"] = "用户名",
    ["User ID"] = "用户ID",
    ["Account Created"] = "账号创建日期",
    ["Account Age"] = "账号年龄",
    ["Membership"] = "会员",
    ["Team"] = "队伍",
    ["Health"] = "生命值",
    ["Walk Speed"] = "行走速度",
    ["Jump"] = "跳跃",
    ["Position"] = "位置",
    ["Rig Type"] = "骨骼类型",
    ["Name"] = "名称",
    ["Place ID"] = "场景ID",
    ["Universe ID"] = "宇宙ID",
    ["Server (Job) ID"] = "服务器ID",
    ["Creator"] = "创作者",
    ["Creator ID"] = "创作者ID",
    ["Creator Type"] = "创作者类型",
    ["Place Version"] = "场景版本",
    ["Created"] = "创建时间",
    ["Updated"] = "更新时间",
    ["Players"] = "玩家",
    ["Server Age"] = "服务器时长",
    ["Private Server"] = "私人服务器",
    ["Your Country"] = "你的国家",
    ["Input"] = "输入方式",
    ["Screen (px)"] = "屏幕（像素）",
    ["Click to copy"] = "点击复制",
    ["Yes"] = "是",
    ["No"] = "否",
    ["None"] = "无",
    ["Premium"] = "高级会员",
    ["none"] = "无",
    ["loading..."] = "加载中...",
    ["not found"] = "未找到",
    ["none (Studio)"] = "无 (Studio)",
    ["Open / Close Menu"] = "打开/关闭菜单",
    ["Menu Size"] = "菜单大小",
    ["Menu Scale"] = "菜单缩放",
    ["Allow Off-Screen Drag"] = "允许拖出屏幕",
    ["Rejoin"] = "重新加入",
    ["Server Hop"] = "切换服务器",
    ["Hop To"] = "跳转到",
    ["Random server"] = "随机服务器",
    ["Fewest players"] = "玩家最少",
    ["Most players"] = "玩家最多",
    ["Stats Window"] = "统计窗口",
    ["Show Hints"] = "显示提示",
    ["Move Functions"] = "移动功能",
    ["Sound Enabled"] = "启用声音",
    ["Volume"] = "音量",
    ["Auto (x1)"] = "自动 (x1)",
    ["Small (x0.75)"] = "小 (x0.75)",
    ["Large (x1.25)"] = "大 (x1.25)",
    ["Extra Large (x1.5)"] = "特大 (x1.5)",
    ["Huge (x1.75)"] = "超大 (x1.75)",
    ["Maximum (x2)"] = "最大 (x2)",
    ["Console Output (F9)"] = "控制台输出 (F9)",
    ["Overlay"] = "叠加层",
    ["Accent Color (Buttons, etc.)"] = "强调色（按钮等）",
    ["Rainbow Speed"] = "彩虹速度",
    ["Rainbow"] = "彩虹",
    ["Panel Color"] = "面板颜色",
    ["Panel2 Color"] = "面板颜色 2",
    ["Text Color (Global)"] = "文字颜色（全局）",
    ["Scrollbar Color"] = "滚动条颜色",
    ["Transparency"] = "透明度",
    ["Side Panel"] = "侧边栏",
    ["Window Background"] = "窗口背景",
    ["Window BG"] = "窗口背景",
    ["Bubble Theme"] = "气泡主题",
    ["Solid Theme"] = "纯色主题",
    ["Top Tabs Size"] = "顶部标签大小",
    ["Side Tabs Size"] = "侧边标签大小",
    ["Regular Buttons Size"] = "普通按钮大小",
    ["Copy / Save Buttons Size"] = "复制/保存按钮大小",
    ["Input Fields Size"] = "输入框大小",
    ["Slider Text Size"] = "滑块文字大小",
    ["Palette Text Size"] = "调色板文字大小",
    ["Other Text Size"] = "其他文字大小",
    ["Enable Cursor"] = "启用光标",
    ["Cursor Color"] = "光标颜色",
    ["Cursor Rainbow Speed"] = "光标彩虹速度",
    ["Spin"] = "旋转",
    ["Spin Speed"] = "旋转速度",
    ["Ring Size"] = "圆环大小",
    ["Dot Size"] = "圆点大小",
    ["Cross Size"] = "十字大小",
    ["Glow Size"] = "光晕大小",
    ["Glow Alpha"] = "光晕透明度",
    ["Ring Alpha"] = "圆环透明度",
    ["Put a function away"] = "收起功能",
    ["Put a tab away"] = "收起标签",
    ["Choose..."] = "选择...",
    ["Restore"] = "恢复",
    ["Type to filter..."] = "输入以筛选...",
    ["  nothing to put away"] = "  没有可收起的内容",
    ["Search anything..."] = "搜索任何内容...",
    ["Search elements..."] = "搜索元素...",
    ["  Nothing found"] = "  未找到任何内容",
    ["top tab (all its tabs)"] = "顶部标签（含全部子标签）",
    ["Clear"] = "清除",
    ["Join our Discord!"] = "加入我们的 Discord！",
    ["Join"] = "加入",
    ["Factory Reset"] = "恢复出厂",
    ["Reset to Factory Settings"] = "恢复出厂设置",
    ["Config Link"] = "配置链接",
    ["Copy Preset Link"] = "复制预设链接",
    ["Paste Link"] = "粘贴链接",
    ["Load From Link"] = "从链接加载",
    ["Account"] = "账号",
    ["New Year"] = "新年",
    ["New Year Theme"] = "新年主题",
    ["Launch Fireworks"] = "燃放烟花",
})

Nav.addTranslations({
    ["New Year"] = "Новый год",
    ["New Year Theme"] = "Новогодняя тема",
    ["Launch Fireworks"] = "Запустить фейерверк",
    ["Interface Style"] = "Оформление интерфейса",
    ["Snow: click it on the menu to shake it off"] = "Снег: нажми на него на меню, чтобы он осыпался",
    ["Show Menu Snow"] = "Показать снег на меню",
    ["Hide Menu Snow"] = "Скрыть снег на меню",
    ["Rainbow Mode"] = "Радужный режим",
    ["TopBar"] = "Верхняя панель",
    ["Tab Size"] = "Размер вкладок",
    ["Element Size"] = "Размер элементов",
    ["Info"] = "Инфо",
    ["Settings"] = "Настройки",
    ["Menu"] = "Меню",
    ["System"] = "Система",
    ["Tab 4"] = "Вкладка 4",
    ["Tab 5"] = "Вкладка 5",
    ["Tab 6"] = "Вкладка 6",
    ["History"] = "История",
    ["Themes"] = "Темы",
    ["Cursor"] = "Курсор",
    ["Cursor Style"] = "Стиль курсора",
    ["Trash"] = "Корзина",
    ["General"] = "Основное",
    ["Main"] = "Главная",
    ["Window"] = "Окно",
    ["Server"] = "Сервер",
    ["Layout"] = "Расположение",
    ["Hints"] = "Подсказки",
    ["Sound Feedback"] = "Звуки",
    ["Player"] = "Игрок",
    ["Character"] = "Персонаж",
    ["Game"] = "Игра",
    ["Device"] = "Устройство",
    ["Preview"] = "Предпросмотр",
    ["Colors"] = "Цвета",
    ["Hotkeys"] = "Горячие клавиши",
    ["Console"] = "Консоль",
    ["Language"] = "Язык",
    ["Unwanted functions"] = "Ненужные функции",
    ["Palettes"] = "Палитры",
    ["UI Styling"] = "Оформление интерфейса",
    ["Element Scaling"] = "Масштаб элементов",
    ["Tab Scaling"] = "Масштаб вкладок",
    ["Stats"] = "Статистика",
    ["Display Name"] = "Отображаемое имя",
    ["Username"] = "Ник",
    ["User ID"] = "ID игрока",
    ["Account Created"] = "Аккаунт создан",
    ["Account Age"] = "Возраст аккаунта",
    ["Membership"] = "Подписка",
    ["Team"] = "Команда",
    ["Health"] = "Здоровье",
    ["Walk Speed"] = "Скорость ходьбы",
    ["Jump"] = "Прыжок",
    ["Position"] = "Позиция",
    ["Rig Type"] = "Тип модели",
    ["Name"] = "Название",
    ["Place ID"] = "ID места",
    ["Universe ID"] = "ID вселенной",
    ["Server (Job) ID"] = "ID сервера (Job)",
    ["Creator"] = "Создатель",
    ["Creator ID"] = "ID создателя",
    ["Creator Type"] = "Тип создателя",
    ["Place Version"] = "Версия места",
    ["Created"] = "Создано",
    ["Updated"] = "Обновлено",
    ["Players"] = "Игроки",
    ["Server Age"] = "Возраст сервера",
    ["Private Server"] = "Приватный сервер",
    ["Your Country"] = "Ваша страна",
    ["Input"] = "Ввод",
    ["Screen (px)"] = "Экран (px)",
    ["Click to copy"] = "Нажмите, чтобы скопировать",
    ["Yes"] = "Да",
    ["No"] = "Нет",
    ["None"] = "Нет",
    ["Premium"] = "Премиум",
    ["none"] = "нет",
    ["loading..."] = "загрузка...",
    ["not found"] = "не найдено",
    ["none (Studio)"] = "нет (Studio)",
    ["info unavailable (unpublished place?)"] = "информация недоступна (неопубликованное место?)",
    ["Open / Close Menu"] = "Открыть / закрыть меню",
    ["Menu Size"] = "Размер меню",
    ["Menu Scale"] = "Масштаб меню",
    ["Allow Off-Screen Drag"] = "Разрешить выход за экран",
    ["Rejoin"] = "Перезайти",
    ["Server Hop"] = "Сменить сервер",
    ["Hop To"] = "Куда перейти",
    ["Random server"] = "Случайный сервер",
    ["Fewest players"] = "Меньше всего игроков",
    ["Most players"] = "Больше всего игроков",
    ["Stats Window"] = "Окно статистики",
    ["Show Hints"] = "Показывать подсказки",
    ["Move Functions"] = "Перемещение функций",
    ["Sound Enabled"] = "Звук включён",
    ["Volume"] = "Громкость",
    ["Auto (x1)"] = "Авто (x1)",
    ["Small (x0.75)"] = "Маленький (x0.75)",
    ["Large (x1.25)"] = "Большой (x1.25)",
    ["Extra Large (x1.5)"] = "Очень большой (x1.5)",
    ["Huge (x1.75)"] = "Огромный (x1.75)",
    ["Maximum (x2)"] = "Максимум (x2)",
    ["Console Output (F9)"] = "Вывод в консоль (F9)",
    ["Overlay"] = "Оверлей",
    ["Accent Color (Buttons, etc.)"] = "Цвет акцента (кнопки и др.)",
    ["Rainbow Accent (title, buttons, etc.)"] = "Радужный акцент (заголовок, кнопки и др.)",
    ["Rainbow Speed"] = "Скорость радуги",
    ["Rainbow"] = "Радуга",
    ["Panel Color"] = "Цвет панели",
    ["Panel2 Color"] = "Цвет панели 2",
    ["Text Color (Global)"] = "Цвет текста (общий)",
    ["Scrollbar Color"] = "Цвет полосы прокрутки",
    ["Transparency"] = "Прозрачность",
    ["Side Panel"] = "Боковая панель",
    ["Window Background"] = "Фон окна",
    ["Window BG"] = "Фон окна",
    ["Bubble Theme"] = "Тема «пузыри»",
    ["Solid Theme"] = "Тема «сплошная»",
    ["Top Tabs Size"] = "Размер верхних вкладок",
    ["Side Tabs Size"] = "Размер боковых вкладок",
    ["Regular Buttons Size"] = "Размер обычных кнопок",
    ["Copy / Save Buttons Size"] = "Размер кнопок копирования",
    ["Input Fields Size"] = "Размер полей ввода",
    ["Slider Text Size"] = "Размер текста слайдеров",
    ["Palette Text Size"] = "Размер текста палитр",
    ["Other Text Size"] = "Размер остального текста",
    ["Enable Cursor"] = "Включить курсор",
    ["Cursor Color"] = "Цвет курсора",
    ["Cursor Rainbow Speed"] = "Скорость радуги курсора",
    ["Spin"] = "Вращение",
    ["Spin Speed"] = "Скорость вращения",
    ["Ring Size"] = "Размер кольца",
    ["Dot Size"] = "Размер точки",
    ["Cross Size"] = "Размер креста",
    ["Glow Size"] = "Размер свечения",
    ["Glow Alpha"] = "Прозрачность свечения",
    ["Ring Alpha"] = "Прозрачность кольца",
    ["Put a function away"] = "Убрать функцию",
    ["Put a tab away"] = "Убрать вкладку",
    ["Choose..."] = "Выбрать...",
    ["Restore"] = "Вернуть",
    ["Type to filter..."] = "Введите для фильтра...",
    ["  nothing to put away"] = "  нечего убирать",
    ["Search anything..."] = "Искать что угодно...",
    ["Search elements..."] = "Искать элементы...",
    ["  Nothing found"] = "  Ничего не найдено",
    ["top tab (all its tabs)"] = "верхняя вкладка (все её вкладки)",
    ["Reconnects you to this server"] = "Переподключает вас к этому серверу",
    ["Joins another public server"] = "Заходит на другой публичный сервер",
    ["Decorative bubbles on buttons and tabs"] = "Декоративные пузыри на кнопках и вкладках",
    ["Flat look without bubbles"] = "Плоский вид без пузырей",
    ["A place for functions and tabs you do not like: pick them from the lists in this tab, or drag them onto it (functions with Left Shift held)."] = "Место для функций и вкладок, которые вам не нравятся: выберите их из списков в этой вкладке или перетащите на неё (функции с зажатым левым Shift).",
    ["Background color of the menu window."] = "Цвет фона окна меню.",
    ["Click the button, then press the key that should open and close the menu. Escape or Backspace clears it."] = "Нажмите на кнопку, затем на клавишу, которая будет открывать и закрывать меню. Escape или Backspace очищают клавишу.",
    ["Color of most of the text in the menu."] = "Цвет большей части текста в меню.",
    ["Color of the cursor (not used while Rainbow is on)."] = "Цвет курсора (не используется при включённой радуге).",
    ["Color of the scrollbars."] = "Цвет полос прокрутки.",
    ["Color of the side panel."] = "Цвет боковой панели.",
    ["Color of the top bar and other secondary panels."] = "Цвет верхней панели и других второстепенных панелей.",
    ["Colors, transparency, rainbow and text sizes of the menu."] = "Цвета, прозрачность, радуга и размеры текста меню.",
    ["Everything you changed in the menu. Press Revert next to an entry to undo it."] = "Всё, что вы изменили в меню. Нажмите Revert рядом с записью, чтобы отменить.",
    ["How fast the rainbow colors change."] = "Как быстро меняются цвета радуги.",
    ["How fast the rainbow colors of the cursor change."] = "Как быстро меняются цвета радуги у курсора.",
    ["Information about you, your character, this game and server, and your device."] = "Информация о вас, вашем персонаже, этой игре и сервере, и вашем устройстве.",
    ["Leaves this server and joins another public server of this game that is not full."] = "Покидает этот сервер и заходит на другой публичный сервер этой игры, где есть место.",
    ["Length of the cross lines."] = "Длина линий креста.",
    ["Makes the cursor cycle through all colors."] = "Курсор плавно проходит через все цвета.",
    ["Makes the cursor ring and cross rotate."] = "Кольцо и крест курсора вращаются.",
    ["Makes the main menu color cycle through all colors."] = "Главный цвет меню плавно проходит через все цвета.",
    ["Makes the whole menu bigger or smaller, on top of the automatic scale for your screen."] = "Делает всё меню больше или меньше поверх автоматического масштаба под ваш экран.",
    ["Menu hotkey, size, window behavior, rejoin, server hop, stats window, hints, moving functions and sound."] = "Горячая клавиша меню, размер, поведение окна, перезаход, смена сервера, окно статистики, подсказки, перемещение функций и звук.",
    ["On: hold Left Shift and drag a function to move it, or drop it on a tab. Off: nothing can be moved."] = "Вкл: зажмите левый Shift и перетащите функцию, чтобы переместить её или бросить на вкладку. Выкл: ничего нельзя перемещать.",
    ["On: resting the mouse on a tab or function shows what it does. Off: all hints are hidden."] = "Вкл: если задержать мышь на вкладке или функции, покажется, что она делает. Выкл: все подсказки скрыты.",
    ["On: the menu can be dragged partly outside the screen. Off: it always stays fully inside."] = "Вкл: меню можно частично вытаскивать за экран. Выкл: оно всегда остаётся целиком на экране.",
    ["Rejoins this game: the same server if other players are in it, otherwise a fresh server."] = "Перезаходит в эту игру: на тот же сервер, если на нём есть другие игроки, иначе на новый.",
    ["Rotation speed of the cursor, in degrees per second."] = "Скорость вращения курсора в градусах в секунду.",
    ["Settings of the custom cursor that is shown over the menu."] = "Настройки своего курсора, который показывается над меню.",
    ["Shows FPS, ping, time and session time in the top-left corner."] = "Показывает FPS, пинг, время и время сессии в левом верхнем углу.",
    ["Shows the custom cursor while the mouse is over the menu."] = "Показывает свой курсор, пока мышь над меню.",
    ["Size of the dot in the middle."] = "Размер точки в середине.",
    ["Size of the ring around the cursor."] = "Размер кольца вокруг курсора.",
    ["Size of the soft glow behind the cursor."] = "Размер мягкого свечения за курсором.",
    ["Text size inside color pickers."] = "Размер текста внутри палитр цвета.",
    ["Text size of all other labels."] = "Размер текста всех остальных надписей.",
    ["Text size of copy / save buttons."] = "Размер текста кнопок копирования и сохранения.",
    ["Text size of regular buttons."] = "Размер текста обычных кнопок.",
    ["Text size of slider names and values."] = "Размер текста названий и значений слайдеров.",
    ["Text size of text boxes."] = "Размер текста в полях ввода.",
    ["Text size of the side tabs."] = "Размер текста боковых вкладок.",
    ["Text size of the top tabs."] = "Размер текста верхних вкладок.",
    ["The main color of the menu: buttons, tabs, borders and effects."] = "Главный цвет меню: кнопки, вкладки, рамки и эффекты.",
    ["Transparency of the glow (right = more see-through)."] = "Прозрачность свечения (вправо = прозрачнее).",
    ["Transparency of the ring (right = more see-through)."] = "Прозрачность кольца (вправо = прозрачнее).",
    ["Transparency of the side panel."] = "Прозрачность боковой панели.",
    ["Transparency of the top bar."] = "Прозрачность верхней панели.",
    ["Transparency of the window background (right = more see-through)."] = "Прозрачность фона окна (вправо = прозрачнее).",
    ["Turns on the decorative bubbles on buttons and tabs."] = "Включает декоративные пузыри на кнопках и вкладках.",
    ["Turns the bubbles off for a flat, solid look."] = "Выключает пузыри для плоского сплошного вида.",
    ["Turns the menu sounds on or off."] = "Включает и выключает звуки меню.",
    ["Volume of the menu sounds."] = "Громкость звуков меню.",
    ["Which free server Server Hop picks: a random one, the emptiest or the fullest."] = "Какой свободный сервер выберет «Сменить сервер»: случайный, самый пустой или самый полный.",
    ["A place for functions and tabs you do not like: drag a function (hold Left Shift) or a tab button onto this tab to put it away."] = "Место для функций и вкладок, которые вам не нравятся: перетащите функцию (с зажатым левым Shift) или кнопку вкладки на эту вкладку.",
    ["Use the two rows below to pick what to put away: any function or any tab of the whole menu. You can also hold Left Shift and drag a function (or drag a tab's button) onto the Trash tab. To take something out, drag a function onto any other tab, or press Restore on a tab's banner."] = "Две строки ниже позволяют выбрать, что убрать: любую функцию или любую вкладку всего меню. Ещё можно зажать левый Shift и перетащить функцию (или кнопку вкладки) на вкладку «Корзина». Чтобы достать что-то обратно, перетащите функцию на любую другую вкладку или нажмите «Вернуть» на плашке вкладки.",
    ["Show console messages: errors and notes of the menu are printed to the F9 console. Off = the console stays quiet."] = "Показывать сообщения в консоли: ошибки и заметки меню выводятся в консоль F9. Выкл = консоль молчит.",
    ["Language of all the texts of the menu."] = "Язык всех надписей меню.",
    ["Clear"] = "Очистить",
    ["Join our Discord!"] = "Заходите в наш Discord!",
    ["Join"] = "Войти",
    ["Clipboard is not available here"] = "Буфер обмена здесь недоступен",
    ["No other free server was found"] = "Другой свободный сервер не найден",
})

-- ── Info tab (player + game + device information) ──────────────────────
-- Player: avatar headshot, display name, username, user ID, account creation date and age.
-- Game: icon, name, place ID, universe ID, server (job) ID.
-- Click any ID / name value to copy it (needs setclipboard from your executor). Wrapped in a function to save locals.
safe("Info tab", function()
    local Info = Window:AddRightTab("Info", { Order = 10, Select = true })   -- Order 10 = first in the tab bar; Select = opens first
    local page = Info:GetPage()
    local Players = game:GetService("Players")
    local MarketplaceService = game:GetService("MarketplaceService")
    local lp = Players.LocalPlayer
    local order = 0
    local function nextOrder() order = order + 1; return order end

    -- section header
    local function header(text)
        local f = Instance.new("Frame", page)
        f.Size = UDim2.new(1,0,0,RS.f(22)); f.BackgroundColor3 = Color3.fromRGB(10,10,13)
        f.BorderSizePixel = 0; f.LayoutOrder = nextOrder(); corner(f,3)
        local l = label(f,"TextLabel",{Size=UDim2.new(1,-8,1,0),Position=UDim2.fromOffset(6,0),Text=text,
            TextSize=RS.f(11),Font=FONTS.bold,TextColor3=COLORS.accent,TextXAlignment=Enum.TextXAlignment.Left,Category="Labels"})
        table.insert(Acc.texts, l)
        return f
    end

    -- big card: picture on the left, title + subtitle on the right
    local function card(imageUrl, title, subtitle)
        local f = Instance.new("Frame", page)
        f.Size = UDim2.new(1,0,0,RS.f(72)); f.BackgroundColor3 = Color3.fromRGB(8,8,10); f.BackgroundTransparency = .1
        f.BorderSizePixel = 0; f.LayoutOrder = nextOrder(); corner(f,4)
        local size = RS.f(56)
        local img = Instance.new("ImageLabel", f)
        img.AnchorPoint = Vector2.new(0,.5); img.Position = UDim2.new(0,8,.5,0); img.Size = UDim2.fromOffset(size,size)
        img.BackgroundColor3 = Color3.fromRGB(16,16,18); img.BorderSizePixel = 0
        img.ScaleType = Enum.ScaleType.Crop; img.Image = imageUrl or ""
        corner(img,6); stroke(img,COLORS.lineLight,1,.2)
        local t = label(f,"TextLabel",{Position=UDim2.new(0,size+16,0,RS.f(10)),Size=UDim2.new(1,-(size+24),0,RS.f(20)),
            Text=title,TextSize=RS.f(13),Font=FONTS.bold,TextColor3=COLORS.text,TextXAlignment=Enum.TextXAlignment.Left,
            TextTruncate=Enum.TextTruncate.AtEnd,Category="Labels"})
        local sub = label(f,"TextLabel",{Position=UDim2.new(0,size+16,0,RS.f(34)),Size=UDim2.new(1,-(size+24),0,RS.f(18)),
            Text=subtitle,TextSize=RS.f(10),Font=Enum.Font.Code,TextColor3=COLORS.muted,TextXAlignment=Enum.TextXAlignment.Left,
            TextTruncate=Enum.TextTruncate.AtEnd,Category="Labels"})
        return {frame=f, img=img, title=t, sub=sub}
    end

    -- one "key  value" row; copyable rows copy their value on click. Returns the value label (so it can be updated later)
    local function row(key, value, copyable)
        local f = Instance.new("Frame", page)
        f.Size = UDim2.new(1,0,0,RS.f(24)); f.BackgroundColor3 = Color3.fromRGB(8,8,10); f.BackgroundTransparency = .1
        f.BorderSizePixel = 0; f.LayoutOrder = nextOrder(); corner(f,3)
        label(f,"TextLabel",{Position=UDim2.fromOffset(8,0),Size=UDim2.new(.36,0,1,0),Text=key,TextSize=RS.f(10),
            Font=FONTS.default,TextColor3=COLORS.text,TextXAlignment=Enum.TextXAlignment.Left,
            TextTruncate=Enum.TextTruncate.AtEnd,Category="Labels"})
        local v = label(f,"TextButton",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-8,0,0),Size=UDim2.new(.62,-8,1,0),
            Text=tostring(value),TextSize=RS.f(10),Font=Enum.Font.Code,TextColor3=COLORS.accent,
            TextXAlignment=Enum.TextXAlignment.Right,TextTruncate=Enum.TextTruncate.AtEnd,AutoButtonColor=false,Category="Labels"})
        table.insert(Acc.texts, v)
        if copyable then
            bindCursorHover(v)
            addTT(v, "Click to copy")
            v.MouseButton1Click:Connect(function()
                playsfx("click")
                local copy = (typeof(setclipboard) == "function" and setclipboard) or (typeof(toclipboard) == "function" and toclipboard)
                if copy then
                    pcall(copy, v.Text)
                    AddLog("Copied: "..v.Text, COLORS.accent)
                else
                    AddLog("Clipboard is not available here", COLORS.pink)
                end
            end)
        end
        return v
    end

    -- ---------- Player ----------
    local teamValue
    header("Player")
    if lp then
        local uid = lp.UserId
        card("rbxthumb://type=AvatarHeadShot&id="..tostring(uid).."&w=150&h=150", lp.DisplayName, "@"..lp.Name)
        row("Display Name", lp.DisplayName, true)
        row("Username", lp.Name, true)
        row("User ID", uid, true)
        local days = lp.AccountAge   -- whole days since the account was created
        row("Account Created", os.date("!%d %B %Y", os.time() - days * 86400))
        row("Account Age", string.format("%d days (%.1f years)", days, days / 365.25))
        row("Membership", lp.MembershipType == Enum.MembershipType.Premium and "Premium" or "None")
        row("Language", lp.LocaleId, true)
        teamValue = row("Team", "-")
    else
        row("Player", "not found")
    end

    -- ---------- Character (updates live) ----------
    header("Character")
    local healthValue = row("Health", "-")
    local speedValue = row("Walk Speed", "-")
    local jumpValue = row("Jump", "-")
    local posValue = row("Position", "-", true)
    local rigValue = row("Rig Type", "-")

    -- ---------- Game ----------
    header("Game")
    local gameCard = card("rbxthumb://type=GameIcon&id="..tostring(game.GameId).."&w=150&h=150", game.Name, "loading...")
    local nameValue = row("Name", game.Name, true)
    row("Place ID", game.PlaceId, true)
    row("Universe ID", game.GameId, true)
    row("Server (Job) ID", game.JobId ~= "" and game.JobId or "none (Studio)", true)
    local creatorValue = row("Creator", "-")
    row("Creator ID", game.CreatorId, true)
    local okType, creatorType = pcall(function() return game.CreatorType.Name end)
    row("Creator Type", okType and creatorType or "?")
    row("Place Version", game.PlaceVersion)
    local createdValue = row("Created", "-")
    local updatedValue = row("Updated", "-")

    -- ---------- Server (updates live) ----------
    header("Server")
    local playersValue = row("Players", "-")
    local serverAgeValue = row("Server Age", "-")
    row("Private Server", (game.PrivateServerId ~= "") and "Yes" or "No")
    local countryValue = row("Your Country", "-")

    -- ---------- Device (detected automatically, refreshed when the screen changes) ----------
    header("Device")
    local devValue = row("Device", "-")
    local inputValue = row("Input", "-")
    local screenValue = row("Screen (px)", "-")
    local scaleValue = row("Menu Scale", "-")
    Nav.refreshDevice = function()
        local d = Nav.device
        local sz = screenGui.AbsoluteSize
        devValue.Text = d and d.kind or "?"
        inputValue.Text = d and d.input or "?"
        screenValue.Text = string.format("%d x %d", sz.X, sz.Y)
        scaleValue.Text = string.format("x%.2f", uiScale.Scale)
    end
    Nav.refreshDevice()
    screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() task.delay(0.2, Nav.refreshDevice) end)

    -- the real place name and creator come from MarketplaceService (it yields, so it runs in its own thread)
    task.spawn(function()
        local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
        if not ok or type(info) ~= "table" then
            gameCard.sub.Text = "info unavailable (unpublished place?)"
            return
        end
        if info.Name then gameCard.title.Text = info.Name; nameValue.Text = info.Name end
        gameCard.sub.Text = info.Creator and ("by "..tostring(info.Creator.Name)) or ""
        if info.Creator and info.Creator.Name then creatorValue.Text = tostring(info.Creator.Name) end
        if info.Created then createdValue.Text = tostring(info.Created):sub(1, 10) end    -- date only: 2024-05-31
        if info.Updated then updatedValue.Text = tostring(info.Updated):sub(1, 10) end
        -- fallback: if the thumbnail has not loaded after a few seconds, try the place icon asset instead
        task.delay(3, function()
            if gameCard.img.Parent and not gameCard.img.IsLoaded and info.IconImageAssetId and info.IconImageAssetId ~= 0 then
                gameCard.img.Image = "rbxassetid://"..tostring(info.IconImageAssetId)
            end
        end)
    end)

    -- the country Roblox has on record for you (it yields, so it runs in its own thread)
    task.spawn(function()
        local ok, country = pcall(function() return game:GetService("LocalizationService"):GetCountryRegionForPlayerAsync(lp) end)
        countryValue.Text = (ok and country) and tostring(country) or "unavailable"
    end)

    -- live values: refreshed twice a second, and only while the Info tab is open
    local function clock(seconds)
        seconds = math.max(0, math.floor(seconds))
        return string.format("%02d:%02d:%02d", math.floor(seconds / 3600), math.floor((seconds % 3600) / 60), seconds % 60)
    end
    local function refreshLive()
        local character = lp and lp.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        healthValue.Text = humanoid and string.format("%d / %d", math.floor(humanoid.Health + 0.5), math.floor(humanoid.MaxHealth + 0.5)) or "-"
        speedValue.Text = humanoid and string.format("%.1f", humanoid.WalkSpeed) or "-"
        jumpValue.Text = humanoid and (humanoid.UseJumpPower and string.format("%.1f (power)", humanoid.JumpPower)
            or string.format("%.1f (height)", humanoid.JumpHeight)) or "-"
        posValue.Text = root and string.format("%.0f, %.0f, %.0f", root.Position.X, root.Position.Y, root.Position.Z) or "-"
        rigValue.Text = humanoid and humanoid.RigType.Name or "-"
        if teamValue then teamValue.Text = (lp.Team and lp.Team.Name) or "none" end
        playersValue.Text = string.format("%d / %d", #Players:GetPlayers(), Players.MaxPlayers)
        serverAgeValue.Text = clock(workspace.DistributedGameTime)
    end
    task.spawn(function()
        while page.Parent do
            if page.Visible and screenGui.Enabled then pcall(refreshLive) end
            task.wait(0.5)
        end
    end)
end)

-- ── Settings tab ───────────────────────────────────────────────────────
-- Hotkey, menu size, rejoin, stats window and sound controls. The features themselves stay in the library
-- (Nav.setMenuSize, Nav.rejoin, Nav.setStats, the sound system); this tab only gives you the controls for them.
safe("Settings tab", function()
    local Settings = Window:AddRightTab("Settings", { Order = 20 })
    Nav.settingsTab = Settings   -- the third module adds its own controls to this tab
    local page = Settings:GetPage()
    local HttpService = game:GetService("HttpService")
    local TeleportService = game:GetService("TeleportService")
    local Players = game:GetService("Players")

    -- Server Hop: asks Roblox for a list of public servers of this game (up to 300) and joins another one that is not full.
    -- Nav.hopMode: 1 = random server, 2 = the one with the fewest players, 3 = the one with the most players (not full)
    Nav.hopMode = 1
    Nav.serverHop = function()
        if Nav.hopping then return end
        Nav.hopping = true
        task.spawn(function()
            local function fail(text) AddLog(text, COLORS.pink); Nav.hopping = false end
            AddLog("Looking for another server...", COLORS.accent)
            local servers, cursor = {}, nil
            for _ = 1, 3 do
                local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s",
                    game.PlaceId, cursor and ("&cursor=" .. cursor) or "")
                local okGet, body = pcall(function() return game:HttpGet(url) end)
                if not okGet then return fail("Server Hop failed: " .. tostring(body)) end
                local okJson, data = pcall(function() return HttpService:JSONDecode(body) end)
                if not okJson or type(data) ~= "table" then return fail("Server Hop failed: unexpected answer from Roblox") end
                for _, s in ipairs(data.data or {}) do
                    if type(s) == "table" and s.id ~= game.JobId and s.playing and s.maxPlayers and s.playing < s.maxPlayers then
                        table.insert(servers, s)
                    end
                end
                cursor = data.nextPageCursor
                if not cursor then break end
            end
            if #servers == 0 then return fail("No other free server was found") end
            local pick
            if Nav.hopMode == 2 then
                table.sort(servers, function(a, b) return a.playing < b.playing end); pick = servers[1]
            elseif Nav.hopMode == 3 then
                table.sort(servers, function(a, b) return a.playing > b.playing end); pick = servers[1]
            else
                pick = servers[math.random(#servers)]
            end
            AddLog(string.format("Joining a server with %d / %d players...", pick.playing, pick.maxPlayers), COLORS.accent)
            local okTp, err = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pick.id, Players.LocalPlayer) end)
            if not okTp then return fail("Server Hop failed: " .. tostring(err)) end
            task.delay(10, function() Nav.hopping = false end)
        end)
    end

    -- Move Functions: on = Shift + drag moves functions inside their group and onto other tabs; off = nothing can be moved
    Nav.movingEnabled = true

    -- three mini tabs (an older first module has no AddSubTabs: then everything stays on one page)
    local MenuTab, ServerTab, SystemTab = Settings, Settings, Settings
    local ThemesTab, Tab5, Tab6   -- Themes + spare mini tabs for future settings
    if Settings.AddSubTabs then
        MenuTab, ServerTab, SystemTab, ThemesTab, Tab5, Tab6 =
            Settings:AddSubTabs({ "Menu", "Server", "System", "Themes", "Tab 5", "Tab 6" })
        -- add your functions here, for example: Tab5:AddToggle({ Text = "Name", Callback = function(on) end })
        if ThemesTab.AddThemes then ThemesTab:AddThemes() end
        Tab6:AddSection("Tab 6")
    end

    -- ── Menu ──
    MenuTab:AddSection("Hotkeys")
    MenuTab:AddRebind({ Text = "Open / Close Menu", Default = Dyser:GetToggleKey(), Callback = function(keyCode)
        Dyser:SetToggleKey(keyCode)
    end })

    MenuTab:AddSection("Menu Size")
    -- click the row to open the list of sizes; the number is a multiplier on top of the automatic screen scale
    MenuTab:AddDropdown({ Text = "Size", Default = 2,
        Options = { "Small (x0.75)", "Auto (x1)", "Large (x1.25)", "Extra Large (x1.5)", "Huge (x1.75)", "Maximum (x2)" },
        Callback = function(i) Nav.setMenuSize(({ 0.75, 1, 1.25, 1.5, 1.75, 2 })[i]) end })

    MenuTab:AddSection("Window")
    -- on: the menu can be dragged partly outside the screen (a strip of it always stays visible so you can grab it back)
    -- off: the menu always stays fully inside the screen
    MenuTab:AddToggle({ Text = "Allow Off-Screen Drag", Default = true, Callback = function(on)
        Nav.allowOffscreen = on
        if not on and Nav.keepOnScreen then Nav.keepOnScreen() end   -- pull the menu back in at once
    end })

    MenuTab:AddSection("Layout")
    -- on: hold Left Shift and drag a function to move it (inside its group, or onto another tab). off: functions cannot be moved
    MenuTab:AddToggle({ Text = "Move Functions", Default = true, Callback = function(on)
        Nav.movingEnabled = on
        if not on and Nav.hideMoveCovers then Nav.hideMoveCovers() end
    end })

    -- ── Server ──
    ServerTab:AddSection("Server")
    ServerTab:AddButton({ Text = "Rejoin", Callback = function() Nav.rejoin() end })
    -- which server "Server Hop" picks among the free public servers of this game
    ServerTab:AddDropdown({ Text = "Hop To", Default = 1,
        Options = { "Random server", "Fewest players", "Most players" },
        Callback = function(i) Nav.hopMode = i end })
    ServerTab:AddButton({ Text = "Server Hop", Callback = function() Nav.serverHop() end })

    -- ── System ──
    SystemTab:AddSection("Language")
    -- the language of all the texts of the menu (see "Language" above): English or Russian
    local codes = { "en", "ru", "el", "zh" }
    SystemTab:AddDropdown({ Text = "Language", Default = table.find(codes, Nav.language) or 1,
        Options = { "English", "Русский", "Ελληνικά", "中文" },
        Callback = function(i) Nav.setLanguage(codes[i]) end })

    SystemTab:AddSection("Console")
    -- off (the default): the menu writes nothing to the F9 console. on: errors and notes of the menu are printed there
    SystemTab:AddToggle({ Text = "Console Output (F9)", Default = verbose(), Callback = function(on)
        _G.DyserVerbose = on and true or false
        pcall(function() getgenv().DyserVerbose = on and true or false end)
    end })

    SystemTab:AddSection("Hints")
    -- on: resting the mouse on a tab or function shows what it does. off: no hints are shown anywhere in the menu
    SystemTab:AddToggle({ Text = "Show Hints", Default = true, Callback = function(on)
        Nav.hintsEnabled = on
        if not on and Nav.hideHint then Nav.hideHint() end   -- hide the one that is on screen right now
    end })

    SystemTab:AddSection("Sound Feedback")
    SystemTab:AddToggle({ Text = "Sound Enabled", Default = Dyser:GetSoundEnabled(), Callback = function(on)
        Dyser:SetSoundEnabled(on)
    end })
    -- a normal slider: the Callback gets 0..1, which is exactly the volume
    SystemTab:AddSlider({ Text = "Volume", Min = 0, Max = 100, Default = 50, Callback = function(a)
        Dyser:SetSoundVolume(a)
    end })
    Dyser:SetSoundVolume(0.5)

local function __initDyserCameraTab(cameraTab)
--============================================================
-- DYSERREALM CAMERA SYSTEM
-- PRO CAMERA: place on a surface by clicking
-- NORMAL CAMERA: spawn in front of your character
-- Multiple cameras + room sections in one menu
-- LocalScript: StarterPlayer > StarterPlayerScripts
--============================================================

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer

--============================================================
-- CONFIG
--============================================================

local MAX_DISTANCE = 35
local NORMAL_DISTANCE = 5
local NORMAL_HEIGHT = 2
local MAX_HORIZONTAL_ANGLE = 60
local MAX_VERTICAL_ANGLE = 70
local SENSITIVITY = 0.25

--============================================================
-- DATA
--============================================================

local sections = {}
local selectedSection = 1
local selectedCamera = 0
local sectionSerial = 0
local fullyDeleted = false

local viewingCamera = false
local placingProCamera = false
local rotating = false
local modelDragging = false
local MODEL_ROTATION_SENSITIVITY = 0.35

-- Custom camera navigation keys (changeable in Settings)
local PREVIOUS_CAMERA_KEY = Enum.KeyCode.Q
local NEXT_CAMERA_KEY = Enum.KeyCode.E

local savedCameraType
local savedCameraSubject
local savedCameraFov
local savedListenerType
local savedListenerObject
local savedDefaultListenerLocation
local savedAudioListener
local savedAudioListenerParent
local savedMouseBehavior
local savedMouseIconEnabled
local savedTransparency = {}

local camera = workspace.CurrentCamera

local function getCharacter()
    return player.Character
end

local function getRoot()
    local character = getCharacter()
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function activeSection()
    return sections[selectedSection]
end

local function activeCamera()
    local section = activeSection()
    if not section or selectedCamera < 1 then return nil end
    return section.cameras[selectedCamera]
end

local function totalCameras()
    local count = 0
    for _, section in ipairs(sections) do
        count += #section.cameras
    end
    return count
end

--============================================================
-- MODEL HELPERS
--============================================================

local function makePart(parent, name, size, cf, color, material, shape)
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.CFrame = cf
    part.Color = color
    part.Material = material or Enum.Material.Metal
    part.Anchored = true
    part.CanCollide = false
    part.CanTouch = false
    part.CanQuery = false
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    if shape then part.Shape = shape end
    part.Parent = parent
    return part
end

local function addCylinder(parent, name, diameter, depth, cf, color, material)
    return makePart(
        parent, name, Vector3.new(depth, diameter, diameter),
        cf * CFrame.Angles(0, 0, math.rad(90)),
        color, material, Enum.PartType.Cylinder
    )
end

-- PRO camera: realistic wall/floor mounted model
local function createProCameraModel(hitPosition, normal, target)
    local model = Instance.new("Model")
    model.Name = "DyserrealmProSecurityCamera"

    local isWall = math.abs(normal.Y) < 0.65
    local cf

    if isWall then
        cf = CFrame.lookAt(
            hitPosition + normal * 0.99,
            hitPosition + normal * 1.99,
            Vector3.yAxis
        )
    else
        local position = hitPosition + normal * 1.15
        cf = CFrame.lookAt(position, target, normal)
    end

    model.Parent = workspace

    local dark = Color3.fromRGB(17, 22, 32)
    local metal = Color3.fromRGB(43, 52, 68)
    local blue = Color3.fromRGB(0, 155, 255)

    local body = makePart(
        model, "MainHousing", Vector3.new(2.15, 1.35, 1.65),
        cf, dark, Enum.Material.Metal
    )
    model.PrimaryPart = body

    makePart(model, "UpperArmor", Vector3.new(1.75, 0.08, 1.2),
        cf * CFrame.new(0, 0.72, 0), metal)
    makePart(model, "LowerArmor", Vector3.new(1.7, 0.07, 1.15),
        cf * CFrame.new(0, -0.7, 0), Color3.fromRGB(25, 31, 43))

    makePart(model, "LensHousing", Vector3.new(1.05, 1.05, 0.5),
        cf * CFrame.new(0, 0, -1.02), Color3.fromRGB(8, 12, 20))

    addCylinder(model, "OuterLensRing", 0.94, 0.2,
        cf * CFrame.new(0, 0, -1.34),
        Color3.fromRGB(65, 75, 95), Enum.Material.Metal)
    addCylinder(model, "InnerLensRing", 0.76, 0.12,
        cf * CFrame.new(0, 0, -1.47),
        Color3.fromRGB(8, 18, 30), Enum.Material.Metal)

    local glass = addCylinder(model, "OpticalGlass", 0.65, 0.08,
        cf * CFrame.new(0, 0, -1.56),
        Color3.fromRGB(5, 75, 125), Enum.Material.Glass)
    glass.Transparency = 0.15
    glass.Reflectance = 0.2

    local optic = addCylinder(model, "InnerOptic", 0.29, 0.025,
        cf * CFrame.new(0, 0, -1.61),
        Color3.fromRGB(0, 175, 255), Enum.Material.Neon)
    optic.Transparency = 0.2

    local lensLight = Instance.new("PointLight")
    lensLight.Color = blue
    lensLight.Brightness = 0.65
    lensLight.Range = 4
    lensLight.Parent = optic

    for _, side in ipairs({-1, 1}) do
        makePart(model, "SideArmor", Vector3.new(0.09, 0.95, 1.1),
            cf * CFrame.new(side * 1.08, 0, 0), metal)
        makePart(model, "SideBlueStrip", Vector3.new(0.035, 0.55, 0.045),
            cf * CFrame.new(side * 1.13, 0, -0.1),
            blue, Enum.Material.Neon)
    end

    for i = 1, 5 do
        makePart(model, "CoolingVent", Vector3.new(0.19, 0.025, 0.045),
            cf * CFrame.new(-0.4 + (i - 1) * 0.2, 0.69, 0.25),
            Color3.fromRGB(5, 8, 14), Enum.Material.SmoothPlastic)
    end

    for i = 1, 3 do
        makePart(model, "ControlButton", Vector3.new(0.11, 0.055, 0.11),
            cf * CFrame.new(0.55 + (i - 1) * 0.18, 0.74, 0.3),
            i == 1 and blue or metal,
            i == 1 and Enum.Material.Neon or Enum.Material.Metal)
    end

    local status = makePart(model, "RecordingIndicator",
        Vector3.new(0.13, 0.13, 0.06),
        cf * CFrame.new(0.75, 0.42, -0.85),
        Color3.fromRGB(0, 255, 120), Enum.Material.Neon)

    local statusLight = Instance.new("PointLight")
    statusLight.Color = status.Color
    statusLight.Brightness = 0.7
    statusLight.Range = 4
    statusLight.Parent = status

    if isWall then
        makePart(model, "WallMountPlate", Vector3.new(1.5, 1.05, 0.12),
            cf * CFrame.new(0, 0, 0.88), Color3.fromRGB(35, 42, 55))
        makePart(model, "WallBracketArm", Vector3.new(0.32, 0.3, 0.5),
            cf * CFrame.new(0, -0.45, 0.93), metal)

        for _, x in ipairs({-0.58, 0.58}) do
            for _, y in ipairs({-0.38, 0.38}) do
                addCylinder(model, "MountingScrew", 0.09, 0.025,
                    cf * CFrame.new(x, y, 0.955),
                    Color3.fromRGB(130, 140, 155), Enum.Material.Metal)
            end
        end

        makePart(model, "BracketBlueDetail", Vector3.new(0.85, 0.045, 0.04),
            cf * CFrame.new(0, 0.43, 0.95), blue, Enum.Material.Neon)
    else
        makePart(model, "TripodMount", Vector3.new(0.65, 0.2, 0.65),
            cf * CFrame.new(0, -0.8, 0), metal)
        makePart(model, "TripodColumn", Vector3.new(0.2, 1.35, 0.2),
            cf * CFrame.new(0, -1.55, 0), Color3.fromRGB(65, 75, 90))

        for i = 0, 2 do
            local angle = math.rad(i * 120)
            local x = math.cos(angle) * 0.75
            local z = math.sin(angle) * 0.75
            local legPosition = cf.Position
                + cf.UpVector * -2.05
                + cf.RightVector * x
                + cf.LookVector * z

            makePart(model, "TripodLeg", Vector3.new(0.14, 2.1, 0.14),
                CFrame.lookAt(
                    legPosition,
                    legPosition + cf.UpVector * -1
                        + cf.RightVector * x * 0.4
                        + cf.LookVector * z * 0.4
                ), Color3.fromRGB(42, 50, 64))

            makePart(model, "RubberFoot", Vector3.new(0.2, 0.12, 0.2),
                CFrame.new(legPosition + cf.UpVector * -1.03),
                Color3.fromRGB(12, 14, 18), Enum.Material.Rubber)
        end
    end

    return model, cf
end

-- NORMAL camera: a smaller camera spawned in front of the player
local function createNormalCameraModel()
    local root = getRoot()
    if not root then return nil, nil end

    local position = root.Position
        + root.CFrame.LookVector * NORMAL_DISTANCE
        + Vector3.new(0, NORMAL_HEIGHT, 0)

    local cf = CFrame.lookAt(position, position + root.CFrame.LookVector)

    local model = Instance.new("Model")
    model.Name = "DyserrealmNormalCamera"
    model.Parent = workspace

    local body = makePart(model, "CameraBody",
        Vector3.new(0.9, 0.65, 0.8), cf,
        Color3.fromRGB(25, 30, 42), Enum.Material.Metal)
    model.PrimaryPart = body

    makePart(model, "CameraTop", Vector3.new(0.72, 0.07, 0.62),
        cf * CFrame.new(0, 0.36, 0), Color3.fromRGB(55, 65, 82))

    addCylinder(model, "LensRing", 0.42, 0.14,
        cf * CFrame.new(0, 0, -0.46),
        Color3.fromRGB(70, 85, 105), Enum.Material.Metal)

    local lens = addCylinder(model, "Lens", 0.3, 0.06,
        cf * CFrame.new(0, 0, -0.55),
        Color3.fromRGB(0, 160, 255), Enum.Material.Glass)
    lens.Transparency = 0.12

    local glow = Instance.new("PointLight")
    glow.Color = Color3.fromRGB(0, 170, 255)
    glow.Brightness = 0.8
    glow.Range = 3
    glow.Parent = lens

    local stand = makePart(model, "Stand", Vector3.new(0.25, 0.28, 0.25),
        cf * CFrame.new(0, -0.45, 0.08),
        Color3.fromRGB(50, 60, 75), Enum.Material.Metal)

    return model, cf
end

--============================================================
-- DYSER MENU INTEGRATION
-- All functional controls use the existing TAB API so they inherit the
-- same sections, buttons, sliders, dropdowns, inputs and keybind styling.
-- Only the live room/camera inventory is custom, and it lives inside TAB 5.
--============================================================

local page = cameraTab:GetPage()
local placementMode = "PRO"
local pendingRoomName = "Main Room"
local keepCharacterVisible = true
local ZOOM_STEP = 5
local addSection, deleteSelectedCamera, enterView, exitView, toggleProPlacement
local createNormalCamera, deleteEverything, cycleCamera, forceCharacterVisible, restoreCharacterVisibility
local statusLabel

cameraTab:AddSection("Camera Management")
cameraTab:AddInput({ Text = "Room name", Default = "Main Room", Callback = function(value)
    pendingRoomName = tostring(value or "")
end })
cameraTab:AddButton({ Text = "Create Room", Callback = function()
    if addSection then addSection(pendingRoomName) end
end })
cameraTab:AddDropdown({ Text = "Camera Placement", Default = 1,
    Options = { "PRO — mount on clicked surface", "NORMAL — place in front" },
    Callback = function(index)
        placementMode = index == 2 and "NORMAL" or "PRO"
        if statusLabel then statusLabel.Text = "PLACEMENT MODE: " .. placementMode end
    end })
cameraTab:AddButton({ Text = "Create Camera", Callback = function()
    if placementMode == "PRO" then
        if toggleProPlacement then toggleProPlacement() end
    elseif createNormalCamera then
        createNormalCamera()
    end
end })
cameraTab:AddButton({ Text = "View Selected Camera", Callback = function()
    if enterView then enterView() end
end })
cameraTab:AddButton({ Text = "Exit Camera View", Callback = function()
    if viewingCamera then exitView() else statusLabel.Text = "NOT CURRENTLY VIEWING A CAMERA" end
end })
cameraTab:AddButton({ Text = "Delete Selected Camera", Callback = function()
    if deleteSelectedCamera then deleteSelectedCamera() end
end })
cameraTab:AddButton({ Text = "Delete All Cameras", Callback = function()
    if deleteEverything then deleteEverything() end
end })
cameraTab:AddButton({ Text = "Previous Camera", Callback = function()
    if cycleCamera then cycleCamera(-1) end
end })
cameraTab:AddButton({ Text = "Next Camera", Callback = function()
    if cycleCamera then cycleCamera(1) end
end })

cameraTab:AddSection("Camera Controls")
cameraTab:AddSlider({ Text = "Horizontal Rotation Limit", Min = 15, Max = 150, Default = 60, Callback = function(alpha)
    MAX_HORIZONTAL_ANGLE = 15 + math.clamp(tonumber(alpha) or 0.333, 0, 1) * 135
    for _, section in ipairs(sections) do
        for _, data in ipairs(section.cameras) do
            data.yaw = math.clamp(data.yaw, -math.rad(MAX_HORIZONTAL_ANGLE), math.rad(MAX_HORIZONTAL_ANGLE))
        end
    end
end })
cameraTab:AddSlider({ Text = "Mouse Sensitivity", Min = 0.05, Max = 1, Default = 0.25, Callback = function(alpha)
    SENSITIVITY = 0.05 + math.clamp(tonumber(alpha) or 0.211, 0, 1) * 0.95
end })
cameraTab:AddSlider({ Text = "Zoom Step", Min = 1, Max = 10, Default = 5, Callback = function(alpha)
    ZOOM_STEP = 1 + math.floor(math.clamp(tonumber(alpha) or 0.444, 0, 1) * 9 + 0.5)
end })
cameraTab:AddToggle({ Text = "Keep Character Visible While Viewing", Default = true, Callback = function(on)
    keepCharacterVisible = on == true
    if viewingCamera then
        if keepCharacterVisible then forceCharacterVisible() else restoreCharacterVisibility() end
    end
end })
cameraTab:AddRebind({ Text = "Previous Camera Key", Default = Enum.KeyCode.Q, Callback = function(keyCode)
    if keyCode and keyCode ~= Enum.KeyCode.Unknown then
        PREVIOUS_CAMERA_KEY = keyCode
        if NEXT_CAMERA_KEY == PREVIOUS_CAMERA_KEY then NEXT_CAMERA_KEY = Enum.KeyCode.E end
    end
end })
cameraTab:AddRebind({ Text = "Next Camera Key", Default = Enum.KeyCode.E, Callback = function(keyCode)
    if keyCode and keyCode ~= Enum.KeyCode.Unknown then
        NEXT_CAMERA_KEY = keyCode
        if PREVIOUS_CAMERA_KEY == NEXT_CAMERA_KEY then PREVIOUS_CAMERA_KEY = Enum.KeyCode.Q end
    end
end })

statusLabel = label(page, "TextLabel", {
    Name = "CameraStatus", Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 9998,
    BackgroundColor3 = Color3.fromRGB(9, 12, 16), BackgroundTransparency = 0.05,
    Text = "CAMERAS: 0  |  ROOMS: 0", TextColor3 = COLORS.accent,
    TextSize = 11, Font = FONTS.bold, TextXAlignment = Enum.TextXAlignment.Left,
    Category = "Labels"
})
corner(statusLabel, 5); stroke(statusLabel, COLORS.line, 1, 0.2)

local inventory = Instance.new("Frame")
inventory.Name = "CameraInventory"
inventory.Size = UDim2.new(1, 0, 0, 226)
inventory.LayoutOrder = 9999
inventory.BackgroundTransparency = 1
inventory.Parent = page
local inventoryLayout = Instance.new("UIListLayout")
inventoryLayout.SortOrder = Enum.SortOrder.LayoutOrder
inventoryLayout.Padding = UDim.new(0, 5)
inventoryLayout.Parent = inventory

local function inventoryHeader(text)
    return label(inventory, "TextLabel", {
        Size = UDim2.new(1, 0, 0, 17), BackgroundTransparency = 1,
        Text = text, TextColor3 = COLORS.muted, TextSize = 10,
        Font = FONTS.bold, TextXAlignment = Enum.TextXAlignment.Left,
        Category = "Labels"
    })
end
inventoryHeader("ROOMS — SELECT A ROOM")
local sectionList = Instance.new("ScrollingFrame")
sectionList.Name = "RoomInventory"
sectionList.Size = UDim2.new(1, 0, 0, 72)
sectionList.BackgroundColor3 = Color3.fromRGB(8, 10, 13)
sectionList.BackgroundTransparency = 0.12
sectionList.BorderSizePixel = 0
sectionList.ScrollBarThickness = 3
sectionList.ScrollBarImageColor3 = COLORS.accent
sectionList.CanvasSize = UDim2.new()
sectionList.Parent = inventory
corner(sectionList, 5); stroke(sectionList, COLORS.line, 1, 0.35)
local sectionLayout = Instance.new("UIListLayout")
sectionLayout.Padding = UDim.new(0, 3)
sectionLayout.SortOrder = Enum.SortOrder.LayoutOrder
sectionLayout.Parent = sectionList
local sectionPadding = Instance.new("UIPadding")
sectionPadding.PaddingTop = UDim.new(0, 4); sectionPadding.PaddingBottom = UDim.new(0, 4)
sectionPadding.PaddingLeft = UDim.new(0, 4); sectionPadding.PaddingRight = UDim.new(0, 4)
sectionPadding.Parent = sectionList

inventoryHeader("CAMERAS IN SELECTED ROOM — CLICK TO SELECT")
local cameraList = Instance.new("ScrollingFrame")
cameraList.Name = "CameraInventoryList"
cameraList.Size = UDim2.new(1, 0, 0, 92)
cameraList.BackgroundColor3 = Color3.fromRGB(8, 10, 13)
cameraList.BackgroundTransparency = 0.12
cameraList.BorderSizePixel = 0
cameraList.ScrollBarThickness = 3
cameraList.ScrollBarImageColor3 = COLORS.accent
cameraList.CanvasSize = UDim2.new()
cameraList.Parent = inventory
corner(cameraList, 5); stroke(cameraList, COLORS.line, 1, 0.35)
local cameraLayout = Instance.new("UIListLayout")
cameraLayout.Padding = UDim.new(0, 3)
cameraLayout.SortOrder = Enum.SortOrder.LayoutOrder
cameraLayout.Parent = cameraList
local cameraPadding = Instance.new("UIPadding")
cameraPadding.PaddingTop = UDim.new(0, 4); cameraPadding.PaddingBottom = UDim.new(0, 4)
cameraPadding.PaddingLeft = UDim.new(0, 4); cameraPadding.PaddingRight = UDim.new(0, 4)
cameraPadding.Parent = cameraList

local function makeInventoryButton(parent, text, selected, order)
    local item = label(parent, "TextButton", {
        Size = UDim2.new(1, -2, 0, 25), LayoutOrder = order,
        BackgroundColor3 = selected and COLORS.accent or Color3.fromRGB(18, 21, 26),
        BackgroundTransparency = selected and 0.68 or 0.08,
        BorderSizePixel = 0, Text = text,
        TextColor3 = selected and COLORS.white or COLORS.text,
        TextSize = 11, Font = FONTS.bold, TextXAlignment = Enum.TextXAlignment.Left,
        AutoButtonColor = false, Category = "Buttons"
    })
    corner(item, 4); stroke(item, selected and COLORS.accent or COLORS.line, 1, selected and 0.12 or 0.55)
    bindCursorHover(item)
    return item
end

local function clearInventoryList(list)
    for _, child in ipairs(list:GetChildren()) do
        if child:IsA("GuiObject") and child ~= sectionLayout and child ~= sectionPadding
            and child ~= cameraLayout and child ~= cameraPadding then
            child:Destroy()
        end
    end
end

--============================================================
-- CHARACTER VISIBILITY
--============================================================

forceCharacterVisible = function()
    local character = getCharacter()
    if not character then return end

    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("BasePart") then
            if savedTransparency[object] == nil then
                savedTransparency[object] = object.LocalTransparencyModifier
            end
            object.LocalTransparencyModifier = 0
        end
    end
end

restoreCharacterVisibility = function()
    for part, value in pairs(savedTransparency) do
        if part and part.Parent then
            part.LocalTransparencyModifier = value
        end
    end
    table.clear(savedTransparency)
end

--============================================================
-- AUDIO LISTENER HELPERS
--============================================================

local function findAudioListener()
    -- Prefer the existing character listener: it is the one that otherwise
    -- keeps hearing from the player's body instead of the remote camera.
    local character = getCharacter()
    if character then
        for _, object in ipairs(character:GetDescendants()) do
            if object:IsA("AudioListener") then
                return object
            end
        end
    end

    local currentCamera = workspace.CurrentCamera
    if currentCamera then
        for _, object in ipairs(currentCamera:GetDescendants()) do
            if object:IsA("AudioListener") then
                return object
            end
        end
    end

    return nil
end

local function moveAdvancedAudioListenerToCamera()
    local currentCamera = workspace.CurrentCamera
    if not currentCamera then return end

    -- The advanced audio listener may have been created at spawn under
    -- the character. Changing DefaultListenerLocation alone does not
    -- reliably move an already-created listener, so move that instance.
    local listener = findAudioListener()
    if listener and listener.Parent ~= currentCamera then
        if not savedAudioListener then
            savedAudioListener = listener
            savedAudioListenerParent = listener.Parent
        end
        listener.Parent = currentCamera
    end
end

local function restoreAdvancedAudioListener()
    if savedAudioListener and savedAudioListener.Parent then
        local originalParent = savedAudioListenerParent
        if originalParent and originalParent.Parent then
            pcall(function()
                savedAudioListener.Parent = originalParent
            end)
        end
    end
    savedAudioListener = nil
    savedAudioListenerParent = nil
end

--============================================================
-- VIEW CONTROL
--============================================================

exitView = function()
    if not viewingCamera then return end

    viewingCamera = false
    rotating = false

    camera = workspace.CurrentCamera
    if camera then
        camera.CameraType = savedCameraType or Enum.CameraType.Custom
        local character = getCharacter()
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        camera.CameraSubject = humanoid or savedCameraSubject
        camera.FieldOfView = savedCameraFov or 70
    end

    -- Restore the listener that was active before entering the security camera.
    if savedListenerType then
        pcall(function()
            SoundService:SetListener(savedListenerType, savedListenerObject)
        end)
        savedListenerType = nil
        savedListenerObject = nil
    end

    -- Restore the advanced AudioListener to the character/camera parent it had before viewing.
    restoreAdvancedAudioListener()
    if savedDefaultListenerLocation ~= nil then
        pcall(function()
            SoundService.DefaultListenerLocation = savedDefaultListenerLocation
        end)
        savedDefaultListenerLocation = nil
    end

    UIS.MouseBehavior = Enum.MouseBehavior.Default
    UIS.MouseIconEnabled = true
    restoreCharacterVisibility()
    statusLabel.Text = "STATUS: READY"
end

enterView = function()
    local data = activeCamera()
    if not data or not data.model or not data.model.Parent then
        statusLabel.Text = "STATUS: SELECT A CAMERA"
        return
    end

    if viewingCamera then
        exitView()
        return
    end

    camera = workspace.CurrentCamera
    if not camera then return end

    savedCameraType = camera.CameraType
    savedCameraSubject = camera.CameraSubject
    savedCameraFov = camera.FieldOfView
    data.zoomFov = data.zoomFov or savedCameraFov or 70
    camera.FieldOfView = data.zoomFov

    -- Move the 3D audio listening point to the active camera.
    -- This affects positional Sound objects in the world (environmental audio).
    local listenerOK, listenerType, listenerObject = pcall(function()
        return SoundService:GetListener()
    end)
    if listenerOK then
        savedListenerType = listenerType
        savedListenerObject = listenerObject
    end
    pcall(function()
        SoundService:SetListener(Enum.ListenerType.Camera, nil)
    end)

    -- Advanced Audio API: ask Roblox to use the camera, then explicitly
    -- re-parent an already-created AudioListener if it was created on the character.
    pcall(function()
        savedDefaultListenerLocation = SoundService.DefaultListenerLocation
        SoundService.DefaultListenerLocation = Enum.ListenerLocation.Camera
    end)
    task.spawn(function()
        -- Allow Roblox a moment to create/move its default listener.
        for _ = 1, 10 do
            if not viewingCamera then return end
            moveAdvancedAudioListenerToCamera()
            if savedAudioListener or (workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChildWhichIsA("AudioListener", true)) then
                return
            end
            task.wait(0.1)
        end
    end)

    savedMouseBehavior = UIS.MouseBehavior
    savedMouseIconEnabled = UIS.MouseIconEnabled

    viewingCamera = true
    -- Keep the pointer free while viewing. Camera rotation is handled from
    -- mouse movement deltas, so locking the cursor is not necessary.
    UIS.MouseBehavior = Enum.MouseBehavior.Default
    UIS.MouseIconEnabled = true
    camera.CameraType = Enum.CameraType.Scriptable
    if keepCharacterVisible then forceCharacterVisible() end
    statusLabel.Text = "VIEWING " .. data.kind .. " CAMERA"
end

-- Camera model drag rotation and per-camera optical zoom.
gconnect(UIS.InputChanged, function(input)
    if modelDragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local data = activeCamera()
        if not data or not data.model or not data.model.Parent then
            modelDragging = false
            return
        end
        local yaw = math.rad(-input.Delta.X * MODEL_ROTATION_SENSITIVITY)
        local pitch = math.rad(-input.Delta.Y * MODEL_ROTATION_SENSITIVITY)
        local rotation = CFrame.Angles(pitch, yaw, 0)
        data.model:PivotTo(data.model:GetPivot() * rotation)
        data.baseCFrame = data.baseCFrame * rotation
        return
    end

    if fullyDeleted or not viewingCamera or input.UserInputType ~= Enum.UserInputType.MouseWheel then return end
    local data = activeCamera()
    local currentCamera = workspace.CurrentCamera
    if not data or not currentCamera then return end
    local wheel = input.Position.Z
    if wheel == 0 then return end
    local currentFov = data.zoomFov or currentCamera.FieldOfView or savedCameraFov or 70
    data.zoomFov = math.clamp(currentFov - wheel * ZOOM_STEP, 15, 90)
    currentCamera.FieldOfView = data.zoomFov
end)

--============================================================
-- LIVE ROOM / CAMERA INVENTORY
--============================================================

local function refreshLists()
    clearInventoryList(sectionList)
    clearInventoryList(cameraList)

    for index, section in ipairs(sections) do
        local item = makeInventoryButton(sectionList,
            string.format("%s    [%d camera%s]", section.name, #section.cameras, #section.cameras == 1 and "" or "s"),
            index == selectedSection, index)
        item.Activated:Connect(function()
            if viewingCamera then exitView() end
            selectedSection = index
            selectedCamera = #section.cameras > 0 and 1 or 0
            refreshLists()
            statusLabel.Text = "ROOM SELECTED: " .. section.name
        end)
    end

    local section = activeSection()
    if section then
        for index, data in ipairs(section.cameras) do
            local typeLabel = data.kind == "PRO" and "PRO / SURFACE" or "NORMAL / STAND"
            local item = makeInventoryButton(cameraList,
                string.format("CAM %02d   ·   %s", index, typeLabel), index == selectedCamera, index)
            item.Activated:Connect(function()
                if viewingCamera then exitView() end
                selectedCamera = index
                refreshLists()
                statusLabel.Text = "SELECTED " .. typeLabel .. " CAMERA " .. index
            end)
        end
    end

    sectionList.CanvasSize = UDim2.fromOffset(0, sectionLayout.AbsoluteContentSize.Y + 10)
    cameraList.CanvasSize = UDim2.fromOffset(0, cameraLayout.AbsoluteContentSize.Y + 10)
    statusLabel.Text = string.format("ROOMS: %d    |    CAMERAS: %d", #sections, totalCameras())
end

cycleCamera = function(direction)
    local entries = {}
    for sectionIndex, section in ipairs(sections) do
        for cameraIndex, data in ipairs(section.cameras) do
            if data.model and data.model.Parent then
                entries[#entries + 1] = { sectionIndex = sectionIndex, cameraIndex = cameraIndex, data = data }
            end
        end
    end
    if #entries == 0 then
        statusLabel.Text = "NO CAMERAS AVAILABLE"
        return
    end

    local current = 0
    for index, entry in ipairs(entries) do
        if entry.sectionIndex == selectedSection and entry.cameraIndex == selectedCamera then
            current = index
            break
        end
    end
    local nextIndex = current == 0
        and (direction > 0 and 1 or #entries)
        or (((current - 1 + direction) % #entries) + 1)
    local chosen = entries[nextIndex]
    selectedSection = chosen.sectionIndex
    selectedCamera = chosen.cameraIndex
    refreshLists()

    if viewingCamera then
        camera = workspace.CurrentCamera
        if camera then
            chosen.data.zoomFov = chosen.data.zoomFov or savedCameraFov or 70
            camera.FieldOfView = chosen.data.zoomFov
        end
        rotating = false
        UIS.MouseBehavior = Enum.MouseBehavior.Default
        UIS.MouseIconEnabled = true
        statusLabel.Text = "SWITCHED TO " .. chosen.data.kind .. " CAMERA " .. chosen.cameraIndex
    else
        statusLabel.Text = "SELECTED " .. chosen.data.kind .. " CAMERA " .. chosen.cameraIndex
    end
end

--============================================================
-- SECTION MANAGEMENT
--============================================================

addSection = function(name)
    sectionSerial += 1
    local cleanName = tostring(name or ""):match("^%s*(.-)%s*$")
    if cleanName == "" then cleanName = "Room " .. sectionSerial end
    table.insert(sections, {
        name = cleanName,
        cameras = {}
    })
    selectedSection = #sections
    selectedCamera = 0
    refreshLists()
end


--============================================================
-- CAMERA MANAGEMENT
--============================================================

local function addCamera(kind, model, cf)
    local section = activeSection()
    if not section then
        model:Destroy()
        statusLabel.Text = "CREATE A ROOM SECTION FIRST"
        return
    end

    table.insert(section.cameras, {
        kind = kind,
        model = model,
        baseCFrame = cf,
        yaw = 0,
        pitch = 0,
        zoomLevel = 0,
        zoomFov = nil
    })

    selectedCamera = #section.cameras
    refreshLists()
    statusLabel.Text = kind .. " CAMERA ADDED TO " .. section.name
end

-- DELETE ALL: remove every camera and close/destroy the complete camera menu.
deleteEverything = function()
    if fullyDeleted then return end
    fullyDeleted = true

    -- Leave camera view first so camera, audio listener and mouse are restored.
    if viewingCamera then
        exitView()
    else
        rotating = false
        modelDragging = false
        placingProCamera = false
        UIS.MouseBehavior = Enum.MouseBehavior.Default
        UIS.MouseIconEnabled = true
        restoreAdvancedAudioListener()
        if savedDefaultListenerLocation ~= nil then
            pcall(function()
                SoundService.DefaultListenerLocation = savedDefaultListenerLocation
            end)
            savedDefaultListenerLocation = nil
        end
    end

    -- Destroy every camera in every room, not just the selected one.
    for _, section in ipairs(sections) do
        for _, data in ipairs(section.cameras) do
            if data.model then
                pcall(function() data.model:Destroy() end)
                data.model = nil
            end
        end
        table.clear(section.cameras)
    end
    table.clear(sections)
    selectedCamera = 0
    selectedSection = 0

    -- Clear camera data only. The DYSERREALM menu and TAB 5 stay alive.
    selectedSection = 0
    selectedCamera = 0
    fullyDeleted = false
    refreshLists()
    statusLabel.Text = "ALL CAMERAS DELETED — TAB 5 READY"
    Dyser:AddLog(statusLabel.Text, COLORS.accent)
end

-- DELETE CAMERA button removes only the currently selected camera.
deleteSelectedCamera = function()
    if fullyDeleted then return end
    local section = activeSection()
    if not section or selectedCamera < 1 or selectedCamera > #section.cameras then
        statusLabel.Text = "SELECT A CAMERA TO DELETE"
        return
    end

    local deletingViewedCamera = viewingCamera
    local data = section.cameras[selectedCamera]
    if deletingViewedCamera then
        exitView()
    end

    if data and data.model then
        pcall(function() data.model:Destroy() end)
    end
    table.remove(section.cameras, selectedCamera)

    if #section.cameras == 0 then
        selectedCamera = 0
    else
        selectedCamera = math.clamp(selectedCamera, 1, #section.cameras)
    end
    refreshLists()
    statusLabel.Text = "SELECTED CAMERA DELETED"
end

-- PRO CAMERA placement: click a surface
local function placeProCamera()
    local root = getRoot()
    if not root then return end

    camera = workspace.CurrentCamera
    if not camera then return end

    local mousePosition = UIS:GetMouseLocation()
    local ray = camera:ViewportPointToRay(mousePosition.X, mousePosition.Y)

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.IgnoreWater = true

    local exclude = {getCharacter()}
    for _, section in ipairs(sections) do
        for _, data in ipairs(section.cameras) do
            if data.model then
                table.insert(exclude, data.model)
            end
        end
    end
    params.FilterDescendantsInstances = exclude

    local result = workspace:Raycast(
        ray.Origin, ray.Direction * MAX_DISTANCE, params)

    if not result then
        statusLabel.Text = "STATUS: NO SURFACE FOUND"
        return
    end

    if (result.Position - root.Position).Magnitude > MAX_DISTANCE then
        statusLabel.Text = "STATUS: TOO FAR"
        return
    end

    local target = root.Position + Vector3.new(0, 1, 0)
    local model, cf = createProCameraModel(
        result.Position, result.Normal.Unit, target)

    addCamera("PRO", model, cf)
    placingProCamera = false
end

toggleProPlacement = function()
    if not activeSection() then
        statusLabel.Text = "CREATE A ROOM SECTION FIRST"
        return
    end

    placingProCamera = not placingProCamera
    if placingProCamera then
        statusLabel.Text = "PRO MODE: CLICK A WALL OR FLOOR"
    else
            statusLabel.Text = "PRO PLACEMENT CANCELLED"
    end
end

-- NORMAL CAMERA: spawn in front of character immediately
createNormalCamera = function()
    if not activeSection() then
        statusLabel.Text = "CREATE A ROOM SECTION FIRST"
        return
    end

    local model, cf = createNormalCameraModel()
    if model and cf then
        addCamera("NORMAL", model, cf)
    else
        statusLabel.Text = "STATUS: CHARACTER NOT READY"
    end
end

-- Camera settings are bound directly to the menu sliders, dropdown and keybind controls above.

--============================================================
-- INPUT
--============================================================

gconnect(UIS.InputBegan, function(input, processed)
    if fullyDeleted then return end

    if input.UserInputType == Enum.UserInputType.MouseButton1
        and placingProCamera and not processed then
        placeProCamera()
        return
    end

    if input.UserInputType == Enum.UserInputType.MouseButton2
        and placingProCamera then
        placingProCamera = false
        statusLabel.Text = "PRO PLACEMENT CANCELLED"
        return
    end

    if input.UserInputType == Enum.UserInputType.MouseButton1
        and not processed and not placingProCamera and not viewingCamera then
        local data = activeCamera()
        if data and data.model and data.model.Parent then
            modelDragging = true
            statusLabel.Text = "ROTATING SELECTED CAMERA — RELEASE TO FINISH"
            return
        end
    end

    if processed then return end

    -- Physical Delete removes all camera models but leaves the DYSERREALM menu open.
    if input.UserInputType == Enum.UserInputType.Keyboard
        and input.KeyCode == Enum.KeyCode.Delete then
        deleteEverything()
        return
    end

    if input.KeyCode == PREVIOUS_CAMERA_KEY then
        cycleCamera(-1)
        return
    elseif input.KeyCode == NEXT_CAMERA_KEY then
        cycleCamera(1)
        return
    end

    if input.KeyCode == Enum.KeyCode.C then
        enterView()
        return
    end

    if viewingCamera
        and input.UserInputType == Enum.UserInputType.MouseButton2 then
        rotating = true
        -- Lock the pointer only while the right mouse button is held.
        -- GetMouseDelta() needs a locked pointer to provide reliable relative movement.
        -- InputEnded releases it again, so the cursor is never left stuck.
        UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
        UIS.MouseIconEnabled = false
    end
end)

gconnect(UIS.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        if modelDragging then
            modelDragging = false
            statusLabel.Text = "CAMERA MODEL ROTATION COMPLETE"
        end
    end

    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        rotating = false
        if viewingCamera then
            UIS.MouseBehavior = Enum.MouseBehavior.Default
            UIS.MouseIconEnabled = true
        end
    end
end)

-- If the player alt-tabs while holding the right mouse button, stop rotating
-- so the input state cannot remain stuck after returning to the game.
gconnect(UIS.WindowFocusReleased, function()
    if fullyDeleted then return end
    rotating = false
    if viewingCamera then
        UIS.MouseBehavior = Enum.MouseBehavior.Default
        UIS.MouseIconEnabled = true
    end
end)

--============================================================
-- CAMERA UPDATE
--============================================================

gconnect(RunService.RenderStepped, function()
    if fullyDeleted or not viewingCamera then return end

    local data = activeCamera()
    if not data or not data.model or not data.model.Parent then
        exitView()
        return
    end

    if keepCharacterVisible then forceCharacterVisible() end

    if rotating then
        local delta = UIS:GetMouseDelta()
        data.yaw = math.clamp(
            data.yaw - math.rad(delta.X * SENSITIVITY),
            -math.rad(MAX_HORIZONTAL_ANGLE),
            math.rad(MAX_HORIZONTAL_ANGLE))
        data.pitch = math.clamp(
            data.pitch - math.rad(delta.Y * SENSITIVITY),
            -math.rad(MAX_VERTICAL_ANGLE),
            math.rad(MAX_VERTICAL_ANGLE))
    end

    local rotation = CFrame.Angles(0, data.yaw, 0)
        * CFrame.Angles(data.pitch, 0, 0)
    local direction = data.baseCFrame.Rotation * rotation

    local bodyPosition = data.model.PrimaryPart.Position
    local lensOffset = data.kind == "PRO" and 2.15 or 0.58
    local viewPosition = bodyPosition + direction.LookVector * lensOffset

    camera = workspace.CurrentCamera
    if camera then
        camera.CameraType = Enum.CameraType.Scriptable
        camera.CFrame = CFrame.lookAt(
            viewPosition, viewPosition + direction.LookVector)
        -- Keep the advanced audio listener attached to the active camera.
        if savedAudioListener and savedAudioListener.Parent ~= camera then
            savedAudioListener.Parent = camera
        end
    end
end)

--============================================================
-- RESPAWN / CLEANUP
--============================================================

gconnect(player.CharacterAdded, function()
    if fullyDeleted then return end
    if viewingCamera then exitView() end
    placingProCamera = false
end)

page.Destroying:Connect(function()
    if viewingCamera then exitView() end
    for _, section in ipairs(sections) do
        for _, data in ipairs(section.cameras) do
            if data.model then pcall(function() data.model:Destroy() end) end
        end
    end
end)

--============================================================
-- INITIAL ROOM
--============================================================

addSection("Main Room")
selectedCamera = 0
refreshLists()

end

__initDyserCameraTab(Tab5)
end)

-- ── History tab ────────────────────────────────────────────────────────
-- Every action the menu records (toggles, sliders, colors, ...) with a revert button. The library keeps the log;
-- this tab only draws it (Dyser:SetHistorySink replays everything recorded before the tab existed).
safe("History tab", function()
    local History = Window:AddRightTab("History", { Order = 30 })
    local histPage = History:GetPage()
    local histCount = 0

    local histDateHdr = Instance.new("Frame", histPage)
    histDateHdr.Size = UDim2.new(1,0,0,RS.f(30)); histDateHdr.BackgroundColor3 = Color3.fromRGB(8,8,10)
    histDateHdr.BackgroundTransparency = 0; histDateHdr.BorderSizePixel = 0; histDateHdr.LayoutOrder = -999
    local histDateLbl = label(histDateHdr,"TextLabel",{ Size=UDim2.new(1,-60,1,0), Position=UDim2.fromOffset(8,0), Text="📅  ".. (os.date and os.date("%d %B %Y") or "Session"), TextSize=RS.f(12), Font=FONTS.bold, TextColor3=COLORS.text, TextXAlignment=Enum.TextXAlignment.Left, Category="Labels"})
    local histClearBtn2 = label(histDateHdr,"TextButton",{ AnchorPoint=Vector2.new(1,.5), Position=UDim2.new(1,-4,.5,0), Size=UDim2.fromOffset(52,20), BackgroundColor3=Color3.fromRGB(18,6,6), Text="Clear", TextSize=10, Font=FONTS.bold, TextColor3=COLORS.pink, AutoButtonColor=false, Category="Buttons"})
    corner(histClearBtn2,3); stroke(histClearBtn2,Color3.fromRGB(60,15,15),1,.2); bindCursorHover(histClearBtn2)
    histClearBtn2.MouseButton1Click:Connect(function()
        playsfx("click")
        for _,c in ipairs(histPage:GetChildren()) do
            if c:IsA("Frame") and c~=histDateHdr then c:Destroy() end
        end
        histCount=0
        Dyser:ClearHistory()   -- also forget the log, so a re-opened tab does not bring the entries back
    end)

    local function drawEntry(entry)   -- draws one recorded action
        local txt, col, revertFn = entry.text, entry.color, entry.revert
        if not histPage or not histPage.Parent then return end
        histCount = histCount + 1
        local ts = (entry.time ~= "" and entry.time) or ("+"..histCount)

        local row = Instance.new("Frame", histPage)
        row.Size = UDim2.new(1,0,0,46); row.BackgroundColor3 = Color3.fromRGB(7,7,9)
        row.BackgroundTransparency = histCount%2==0 and .05 or .12
        row.BorderSizePixel = 0; row.LayoutOrder = histCount

        local sep = Instance.new("Frame",row)
        sep.Size=UDim2.new(0,3,1,-4); sep.Position=UDim2.fromOffset(0,2)
        sep.BackgroundColor3 = col or COLORS.accent; sep.BorderSizePixel=0; corner(sep,2)

        local textW = revertFn and UDim2.new(1,-82,0,22) or UDim2.new(1,-40,0,22)

        local tl = label(row,"TextLabel",{ Position=UDim2.fromOffset(10,3), Size=textW, Text=txt, TextSize=15, Font=Enum.Font.GothamBold, TextColor3=col or COLORS.text, TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd, Category="Labels"})
        local tsl = label(row,"TextLabel",{ Position=UDim2.fromOffset(10,26), Size=UDim2.new(1,-82,0,16), Text="⏱  "..ts, TextSize=12, Font=Enum.Font.Code, TextColor3=COLORS.muted, TextXAlignment=Enum.TextXAlignment.Left, Category="Labels"})
        local numLbl = label(row,"TextLabel",{ AnchorPoint=Vector2.new(1,1), Position=UDim2.new(1,-4,1,-2), Size=UDim2.fromOffset(28,12), Text="#"..histCount, TextSize=9, Font=Enum.Font.Code, TextColor3=Color3.fromRGB(45,45,50), TextXAlignment=Enum.TextXAlignment.Right, Category="Labels"})

        if revertFn then
            local reverted = false
            local revertBtn = label(row,"TextButton",{ AnchorPoint=Vector2.new(1,.5), Position=UDim2.new(1,-4,.5,0), Size=UDim2.fromOffset(38,26), BackgroundColor3=Color3.fromRGB(10,18,10), Text="↩ ", TextSize=13, Font=FONTS.bold, TextColor3=Color3.fromRGB(90,220,110), AutoButtonColor=false, Category="Buttons"})
            corner(revertBtn,4); stroke(revertBtn,Color3.fromRGB(30,60,30),1,.2); bindCursorHover(revertBtn)
            revertBtn.MouseEnter:Connect(function() if not reverted then TweenService:Create(revertBtn,TweenInfo.new(.12),{BackgroundColor3=Color3.fromRGB(20,50,20)}):Play() end end)
            revertBtn.MouseLeave:Connect(function() if not reverted then TweenService:Create(revertBtn,TweenInfo.new(.12),{BackgroundColor3=Color3.fromRGB(10,18,10)}):Play() end end)
            revertBtn.MouseButton1Click:Connect(function()
                if reverted then return end
                reverted = true
                playsfx("click")
                pcall(revertFn)
                revertBtn.Text="✓"
                revertBtn.TextColor3=COLORS.muted
                TweenService:Create(revertBtn,TweenInfo.new(.2),{BackgroundColor3=Color3.fromRGB(6,10,6)}):Play()
                stroke(revertBtn,Color3.fromRGB(15,30,15),1,.4)
                TweenService:Create(sep,TweenInfo.new(.2),{BackgroundColor3=COLORS.muted}):Play()
                TweenService:Create(tl,TweenInfo.new(.2),{TextColor3=COLORS.muted}):Play()
                Dyser:AddHistory("↩ Reverted: "..txt, COLORS.muted)   -- logged like any other action
            end)
        end
        task.defer(function() if histPage and histPage.Parent then histPage.CanvasPosition = Vector2.new(0, math.max(0, histPage.AbsoluteCanvasSize.Y - histPage.AbsoluteSize.Y)) end end)
    end

    Dyser:SetHistorySink(drawEntry)
end)

-- ── Custom cursor engine (moved out of Module 1) ───────────────────────
-- All cursor drawing, styles, animation and mouse capture are owned here.
local cur = UI.cur or {}
UI.cur = cur
local CursorRunService = game:GetService("RunService")
local CursorGuiService = game:GetService("GuiService")
-- Use a separate overlay so the game cursor can remain visible even while the menu ScreenGui is hidden.
local cursorParent = screenGui and screenGui.Parent
local previousCursorGui = cursorParent and cursorParent:FindFirstChild("DyserCursorOverlay")
if previousCursorGui then previousCursorGui:Destroy() end
local cursorGui = Instance.new("ScreenGui")
cursorGui.Name = "DyserCursorOverlay"
cursorGui.IgnoreGuiInset = true
cursorGui.ResetOnSpawn = false
-- Use three explicit display layers. Module 1 gives both the menu and its
-- reopen-dock the maximum DisplayOrder; if either keeps that value, the cursor
-- can be drawn underneath it. Lower both existing GUIs before creating the
-- dedicated cursor overlay at the topmost order.
local playerGui = cursorParent
if screenGui then
    screenGui.DisplayOrder = 2147483645
end
if playerGui then
    local dockGui = playerGui:FindFirstChild("DyserDock")
    if dockGui and dockGui:IsA("ScreenGui") then
        dockGui.DisplayOrder = 2147483646
    end
end
cursorGui.DisplayOrder = 2147483647
-- Sibling ordering keeps the cursor's own layers ordered normally; the
-- ScreenGui DisplayOrder, not an extreme ZIndex, puts the whole cursor above
-- the menu and dock.
cursorGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
cursorGui.Parent = cursorParent or screenGui

local cursorRoot = Instance.new("Frame")
cursorRoot.Name = "DyserCustomCursor"
cursorRoot.Size = UDim2.fromOffset(1, 1)
cursorRoot.Position = UDim2.fromOffset(0, 0)
cursorRoot.BackgroundTransparency = 1
cursorRoot.BorderSizePixel = 0
cursorRoot.Active = false
cursorRoot.Visible = false
cursorRoot.ZIndex = 1000
cursorRoot.Parent = cursorGui
local cursorScale = Instance.new("UIScale")
cursorScale.Name = "CursorSizeScale"
cursorScale.Scale = 1
cursorScale.Parent = cursorRoot
cur.frame = cursorRoot
cur.overlay = cursorGui
cur.enabled = cur.enabled ~= false
cur.menuEnabled = true
cur.gameEnabled = false
cur.sizeScale = 1
cur.inside = false
cur.hovering = false
cur.clickAnim = false
cur.spinEnabled = false
cur.spinSpeed = 120
cur.spinDirection = 1
cur.angle = 0
cur.rainbow = false
cur.rainbowHue = 0
cur.rainbowSpeed = 0.8
cur.color = COLORS.accent
cur.userColor = COLORS.accent
cur.glowSize = 44
cur.ringSize = 22
cur.dotSize = 4
cur.crossSize = 16
cur.glowAlpha = 0.8
cur.ringAlpha = 0

local function cursorFrame(name, size, pos, color, transparency, z, rotation)
    local obj = Instance.new("Frame")
    obj.Name = name
    obj.AnchorPoint = Vector2.new(0.5, 0.5)
    obj.Size = UDim2.fromOffset(size.X, size.Y)
    obj.Position = UDim2.fromOffset(pos.X, pos.Y)
    obj.BackgroundColor3 = color or COLORS.accent
    obj.BackgroundTransparency = transparency == nil and 0 or transparency
    obj.BorderSizePixel = 0
    obj.ZIndex = z or 10001
    obj.Rotation = rotation or 0
    obj.Visible = false
    obj.Parent = cursorRoot
    return obj
end
local function cursorStroke(obj, thickness, transparency)
    local st = Instance.new("UIStroke")
    st.Thickness = thickness or 1.5
    st.Color = cur.color
    st.Transparency = transparency or 0
    st.Parent = obj
    return st
end
local function cursorCircle(name, size, filled)
    local obj = cursorFrame(name, Vector2.new(size, size), Vector2.new(0, 0), cur.color, filled and 0 or 1, 10002)
    Instance.new("UICorner", obj).CornerRadius = UDim.new(1, 0)
    if not filled then cursorStroke(obj, 1.5, 0) end
    return obj
end
local function cursorLine(name, length, thickness, angle, x, y)
    return cursorFrame(name, Vector2.new(length, thickness), Vector2.new(x or 0, y or 0), cur.color, 0, 10003, angle or 0)
end
local function cursorOutline(name, size, rotation)
    local obj = cursorFrame(name, Vector2.new(size, size), Vector2.new(0, 0), cur.color, 1, 10002, rotation or 0)
    cursorStroke(obj, 1.5, 0)
    return obj
end

cur.glow = cursorCircle("Glow", 44, true)
cur.glow.BackgroundTransparency = cur.glowAlpha
cur.ring = cursorCircle("Ring", 22, false)
cur.stroke = cur.ring:FindFirstChildOfClass("UIStroke")
cur.dot = cursorCircle("CenterDot", 4, true)
cur.ch = cursorLine("CrossHorizontal", 16, 2, 0)
cur.cv = cursorLine("CrossVertical", 16, 2, 90)
local parts = {
    ring = cur.ring, dot = cur.dot, h = cur.ch, v = cur.cv,
    outer = cursorCircle("OuterOrbit", 34, false),
    inner = cursorCircle("InnerOrbit", 12, false),
    diamond = cursorOutline("Diamond", 22, 45),
    square = cursorOutline("Square", 22, 0),
    diagA = cursorLine("DiagonalA", 22, 2, 45),
    diagB = cursorLine("DiagonalB", 22, 2, -45),
    radar = cursorLine("RadarSweep", 24, 2, -90, 0, 0),
}
local function makeSet(prefix, specs)
    local out = {}
    for i, spec in ipairs(specs) do
        out[i] = cursorLine(prefix .. i, spec[1], spec[2], spec[3], spec[4], spec[5])
    end
    return out
end
parts.brackets = makeSet("Corner", {
    {8,2,0,-10,-10},{8,2,90,-10,-10},{8,2,0,10,-10},{8,2,90,10,-10},
    {8,2,0,-10,10},{8,2,90,-10,10},{8,2,0,10,10},{8,2,90,10,10},
})
parts.orbit = {}
for i=1,4 do
    local a = math.rad((i-1)*90)
    local d = cursorCircle("OrbitDot"..i, 4, true)
    d.Position = UDim2.fromOffset(math.cos(a)*17, math.sin(a)*17)
    parts.orbit[i] = d
end
parts.ticks = makeSet("CompassTick", {
    {8,2,0,0,-15},{8,2,90,15,0},{8,2,0,0,15},{8,2,90,-15,0},
})
parts.arrow = makeSet("Arrow", {{19,2,-45,0,0},{10,2,45,5,-5},{10,2,-135,5,5}})
parts.petals = {}
for i=1,4 do
    local a = math.rad((i-1)*90+45)
    local d = cursorCircle("Petal"..i, 7, false)
    d.Position = UDim2.fromOffset(math.cos(a)*8, math.sin(a)*8)
    parts.petals[i] = d
end
parts.starburst = makeSet("StarRay", {
    {30,2,0,0,0},{30,2,45,0,0},{30,2,90,0,0},{30,2,135,0,0},
})
parts.micro = makeSet("MicroTick", {
    {4,2,0,0,-8},{4,2,90,8,0},{4,2,0,0,8},{4,2,90,-8,0},
})
parts.hex = makeSet("HexSide", {
    {12,2,0,0,-10},{12,2,60,9,-5},{12,2,120,9,5},
    {12,2,0,0,10},{12,2,60,-9,5},{12,2,120,-9,-5},
})

-- Every preset has a distinct silhouette/component combination.
local CURSOR_STYLES = {
    {"Classic Reticle", {"ring","dot","h","v"}},
    {"Minimal Point", {"dot","micro"}},
    {"Double Orbit", {"outer","inner","orbit"}},
    {"Diamond Lock", {"diamond","dot","diagA","diagB"}},
    {"Corner Brackets", {"brackets","dot"}},
    {"Starburst", {"dot","starburst"}},
    {"Halo Pulse", {"outer","dot"}},
    {"Precision Cross", {"outer","h","v","micro"}},
    {"Square Target", {"square","dot","brackets"}},
    {"Orbit Four", {"dot","orbit","outer"}},
    {"Compass", {"ticks","diamond","dot"}},
    {"Hex Lock", {"hex","dot"}},
    {"Arrowhead", {"arrow"}},
    {"Four Petal", {"petals","dot"}},
    {"Radar Sweep", {"outer","radar","dot"}},
    {"X-Focus", {"diagA","diagB","dot"}},
    {"Triple Ring", {"outer","inner","ring","dot"}},
    {"Micro Grid", {"micro","ticks","dot"}},
    {"Diamond Orbit", {"diamond","orbit","outer"}},
    {"Crosshair Plus", {"h","v","ring"}},
}
local styleNames = {}
local allParts = {}
for key, obj in pairs(parts) do
    if typeof(obj) == "Instance" then allParts[#allParts+1] = obj
    elseif type(obj) == "table" then for _, child in ipairs(obj) do allParts[#allParts+1] = child end end
end
for _, obj in ipairs({cur.glow}) do allParts[#allParts+1] = obj end
-- Rotate the complete design around the mouse point as one rigid cursor.
-- Per-element rotation made some presets wobble and spin around their own centers.
local cursorSpinLayer = Instance.new("Frame")
cursorSpinLayer.Name = "CursorSpinLayer"
cursorSpinLayer.AnchorPoint = Vector2.new(0.5, 0.5)
cursorSpinLayer.Position = UDim2.fromOffset(0, 0)
cursorSpinLayer.Size = UDim2.fromOffset(1, 1)
cursorSpinLayer.BackgroundTransparency = 1
cursorSpinLayer.BorderSizePixel = 0
cursorSpinLayer.ZIndex = 10000
cursorSpinLayer.Parent = cursorRoot
for _, obj in ipairs(allParts) do
    obj.Parent = cursorSpinLayer
    obj:SetAttribute("CursorBaseRotation", obj.Rotation)
end
local function setPartVisible(key, visible)
    local obj = parts[key]
    if typeof(obj) == "Instance" then obj.Visible = visible
    elseif type(obj) == "table" then for _, child in ipairs(obj) do child.Visible = visible end end
end
local function applyCursorStyle(index)
    index = math.clamp(math.floor(tonumber(index) or 1), 1, #CURSOR_STYLES)
    cur.styleIndex = index
    for key in pairs(parts) do setPartVisible(key, false) end
    for _, key in ipairs(CURSOR_STYLES[index][2]) do setPartVisible(key, true) end
    cur.styleName = CURSOR_STYLES[index][1]
end
for i, style in ipairs(CURSOR_STYLES) do styleNames[i] = style[1] end
cur.setStyle = applyCursorStyle
applyCursorStyle(1)

local function setCursorColor(color)
    cur.color = color
    for _, obj in ipairs(cursorRoot:GetDescendants()) do
        if obj:IsA("Frame") and obj ~= cur.glow then obj.BackgroundColor3 = color end
        if obj:IsA("UIStroke") then obj.Color = color end
    end
    cur.glow.BackgroundColor3 = color
end
cur.setColor = setCursorColor
local cursorOriginalMouseIconEnabled = nil
cur.setHover = function(on)
    cur.hovering = on and true or false
    if cur.clickAnim then return end
    local target = cur.hovering and math.max(28, cur.ringSize) or cur.ringSize
    TweenService:Create(cur.ring, TweenInfo.new(0.12, Enum.EasingStyle.Sine), {Size=UDim2.fromOffset(target,target)}):Play()
    if cur.stroke then TweenService:Create(cur.stroke, TweenInfo.new(0.12), {Transparency=cur.hovering and 0.35 or cur.ringAlpha}):Play() end
end
cur.pulse = function()
    if cur.clickAnim then return end
    cur.clickAnim = true
    TweenService:Create(cur.ring, TweenInfo.new(0.07), {Size=UDim2.fromOffset(cur.ringSize+8,cur.ringSize+8)}):Play()
    TweenService:Create(cur.glow, TweenInfo.new(0.07), {BackgroundTransparency=math.max(0.25,cur.glowAlpha-0.25)}):Play()
    TweenService:Create(cur.dot, TweenInfo.new(0.07), {Size=UDim2.fromOffset(cur.dotSize+3,cur.dotSize+3)}):Play()
    task.delay(0.1, function()
        if not cursorRoot.Parent then return end
        cur.clickAnim = false
        cur.ring.Size = UDim2.fromOffset(cur.ringSize,cur.ringSize)
        cur.glow.BackgroundTransparency = cur.glowAlpha
        cur.dot.Size = UDim2.fromOffset(cur.dotSize,cur.dotSize)
    end)
end
cur.hide = function()
    cur.inside = false
    cursorRoot.Visible = false
    -- When the custom cursor is inactive, never leave the player without
    -- any pointer: restore Roblox's native mouse icon.
    UserInputService.MouseIconEnabled = true
    cursorOriginalMouseIconEnabled = nil
end

local function updateCursorSize()
    cur.glow.Size = UDim2.fromOffset(cur.glowSize,cur.glowSize)
    cur.ring.Size = UDim2.fromOffset(cur.ringSize,cur.ringSize)
    cur.dot.Size = UDim2.fromOffset(cur.dotSize,cur.dotSize)
    cur.ch.Size = UDim2.fromOffset(cur.crossSize,2)
    cur.cv.Size = UDim2.fromOffset(2,cur.crossSize)
end
cur.setGlowSize = function(v) cur.glowSize=math.clamp(v,0,100); updateCursorSize(); cur.glow.Visible=cur.glowSize>0 end
cur.setRingSize = function(v) cur.ringSize=math.clamp(v,0,100); updateCursorSize() end
cur.setDotSize = function(v) cur.dotSize=math.clamp(v,1,100); updateCursorSize() end
cur.setCrossSize = function(v) cur.crossSize=math.clamp(v,1,100); updateCursorSize() end
cur.setGlowAlpha = function(v) cur.glowAlpha=math.clamp(v,0,1); cur.glow.BackgroundTransparency=cur.glowAlpha end
cur.setRingAlpha = function(v) cur.ringAlpha=math.clamp(v,0,1); if cur.stroke then cur.stroke.Transparency=cur.ringAlpha end end
updateCursorSize()
cur.glow.Visible = cur.glowSize > 0
cur.setSizeScale = function(v)
    cur.sizeScale = math.clamp(tonumber(v) or 100, 50, 200) / 100
    cursorScale.Scale = cur.sizeScale
end

local radarSweepAngle = -90
local cursorConnection = gconnect(CursorRunService.RenderStepped, function(dt)
    if not cursorRoot.Parent or not cursorGui.Enabled then
        if cur.inside then cur.hide() end
        return
    end
    if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
        if cur.inside then cur.hide() end
        return
    end
    local ok, mouse = pcall(function() return UserInputService:GetMouseLocation() end)
    if not ok then return end

    local win = screenGui and screenGui:FindFirstChild("MenuWindow")
    local menuVisible = screenGui and screenGui.Enabled and win and win.Visible
    local menuHit = false
    if menuVisible then
        local inset = CursorGuiService:GetGuiInset()
        local pos = win.AbsolutePosition
        local size = win.AbsoluteSize
        local top = pos.Y + inset.Y
        menuHit = mouse.X >= pos.X and mouse.X <= pos.X + size.X
            and mouse.Y >= top and mouse.Y <= top + size.Y
    end

    -- The menu region belongs to the menu toggle; everything outside it belongs to the game toggle.
    local active = false
    if menuVisible and menuHit then
        active = cur.enabled and cur.menuEnabled
    else
        active = cur.enabled and cur.gameEnabled
    end
    if not active then
        if cur.inside then
            cur.hide()
        else
            cursorRoot.Visible = false
            -- Game Cursor disabled means the normal Roblox pointer remains visible.
            UserInputService.MouseIconEnabled = true
        end
        return
    end

    cursorRoot.Position = UDim2.fromOffset(mouse.X, mouse.Y)
    cursorRoot.Visible = true
    if not cur.inside then
        cur.inside = true
        cursorOriginalMouseIconEnabled = UserInputService.MouseIconEnabled
        UserInputService.MouseIconEnabled = false
    end
    if cur.styleName == "Radar Sweep" and parts.radar then
        radarSweepAngle = (radarSweepAngle + 210 * dt) % 360
        parts.radar.Rotation = radarSweepAngle
    elseif parts.radar then
        parts.radar.Rotation = -90
    end
    if cur.spinEnabled then
        cur.angle = (cur.angle + cur.spinSpeed * dt) % 360
        local direction = cur.spinDirection == -1 and -1 or 1
        cursorSpinLayer.Rotation = cur.angle * direction
    else
        cursorSpinLayer.Rotation = 0
    end
    if cur.rainbow then
        cur.rainbowHue = (cur.rainbowHue + dt * cur.rainbowSpeed) % 1
        setCursorColor(Color3.fromHSV(cur.rainbowHue, 1, 1))
    end
end)

-- ── Cursor tab ─────────────────────────────────────────────────────────
safe("Cursor tab", function()
    local Cursor = Window:AddRightTab("Cursor", { Order = 50 })
    Cursor:AddSection("Cursor Style")
    Cursor:AddDropdown({ Text = "Cursor Style", Default = 1, Options = styleNames, Callback = function(i)
        applyCursorStyle(i)
    end })
    Cursor:AddToggle({ Text = "Menu Cursor", Default = true, Callback = function(v)
        cur.menuEnabled = v
        if not v and cur.inside then cur.hide() end
    end })
    Cursor:AddToggle({ Text = "Game Cursor", Default = false, Callback = function(v)
        cur.gameEnabled = v
        if not v and cur.inside then cur.hide() end
    end })
    -- AddSlider callbacks are normalized to 0..1 (see the Volume slider above).
    Cursor:AddSlider({ Text = "Cursor Size", Min = 50, Max = 200, Default = 100, Callback = function(v)
        local normalized = math.clamp(tonumber(v) or (1 / 3), 0, 1)
        cur.setSizeScale(50 + normalized * 150)
    end })
    Cursor:AddSection("Motion")
    Cursor:AddToggle({ Text = "Spin", Default = false, Callback = function(v)
        cur.spinEnabled = v
        if not v then
            cur.angle = 0
            cursorSpinLayer.Rotation = 0
        end
    end })
    Cursor:AddDropdown({ Text = "Spin Direction", Default = 1,
        Options = {"Clockwise", "Counter-clockwise"},
        Callback = function(i)
            cur.spinDirection = (i == 2) and -1 or 1
        end
    })
    Cursor:AddSlider({ Text = "Spin Speed", Min = 0, Max = 360, Default = 120, Callback = function(a)
        cur.spinSpeed = math.clamp(tonumber(a) or (1 / 3), 0, 1) * 360
    end })
    Cursor:AddToggle({ Text = "Rainbow", Default = false, Callback = function(v)
        cur.rainbow = v
        if not v then setCursorColor(cur.userColor) end
    end })
    Cursor:AddSlider({ Text = "Rainbow Speed", Min = 0, Max = 100, Default = 40, Callback = function(a)
        cur.rainbowSpeed = math.clamp(tonumber(a) or 0.4, 0, 1) * 2
    end })
    Cursor:AddSection("Color")
    Cursor:AddColorPicker({ Text = "Cursor Color", Default = COLORS.accent, Callback = function(c)
        cur.userColor = c
        if not cur.rainbow then cur.setColor(c) end
    end })

end)

-- ── Slider typing (every slider in the menu) ───────────────────────────
-- Puts an invisible box over the number of each slider. Click the number, type a value, press Enter: the slider moves,
-- its number changes and its Callback runs, exactly as if you had dragged it (a value outside the range is clamped,
-- text that is not a number is ignored). It also works for sliders added later: Nav.makeSliderTypable(valueLabel).
-- The library finds a slider by its NAME, so two sliders in the menu must not share a name (typing then does nothing).
safe("Slider typing", function()
    local win = screenGui:FindFirstChild("MenuWindow")
    if not win then return end
    local done = setmetatable({}, { __mode = "k" })

    -- how many sliders in the menu have this name
    local function countNamed(name)
        local n = 0
        for _, d in ipairs(win:GetDescendants()) do
            if d.Name == "Label" and d:IsA("TextLabel") and Nav.textOf(d) == name and d.Parent:FindFirstChild("NumberInput") then n = n + 1 end
        end
        return n
    end

    -- valueLabel = the number label of a library slider row
    local function attach(valueLabel)
        local row = valueLabel.Parent
        if not row or not row:IsA("Frame") or done[row] then return end
        local nameLabel = row:FindFirstChild("Label")
        if not (nameLabel and nameLabel:IsA("TextLabel")) then return end
        local fill
        for _, c in ipairs(row:GetChildren()) do
            if c:IsA("Frame") and c:FindFirstChildOfClass("UIGradient") then fill = c; break end
        end
        local shown = tonumber(valueLabel.Text)
        if not fill or not shown then return end   -- not a slider row
        done[row] = true
        -- the number shown is (top x fraction): work out "top" from the starting state, as the library does
        local a0 = fill.Size.X.Scale
        local top = (a0 > 0.001) and shown / a0 or 100

        local box = Instance.new("TextBox")
        box.Name = "NumberInput"
        box.AnchorPoint = valueLabel.AnchorPoint; box.Position = valueLabel.Position; box.Size = valueLabel.Size
        box.BackgroundTransparency = 1; box.BorderSizePixel = 0; box.BackgroundColor3 = Color3.fromRGB(15, 15, 16)
        box.Font = valueLabel.Font; box.TextSize = valueLabel.TextSize; box.TextColor3 = valueLabel.TextColor3
        box.TextXAlignment = Enum.TextXAlignment.Right; box.ClearTextOnFocus = false
        box.Text = ""; box.PlaceholderText = ""; box.ZIndex = valueLabel.ZIndex + 1
        local boxPad = Instance.new("UIPadding", box); boxPad.PaddingRight = UDim.new(0, 4)
        corner(box, 3)
        local outline = Track.Stroke(stroke(box, COLORS.accent, 1, 1))   -- shown only while you type
        bindCursorHover(box)
        valueLabel:GetPropertyChangedSignal("TextSize"):Connect(function() box.TextSize = valueLabel.TextSize end)
        box.Parent = row

        box.Focused:Connect(function()
            box.Text = valueLabel.Text; box.TextColor3 = valueLabel.TextColor3
            box.BackgroundTransparency = 0.1; outline.Transparency = 0.2
            valueLabel.TextTransparency = 1
        end)
        box.FocusLost:Connect(function()
            local n = tonumber(box.Text)
            box.Text = ""; box.BackgroundTransparency = 1; outline.Transparency = 1
            valueLabel.TextTransparency = 0
            if not n then return end
            local name = Nav.textOf(nameLabel)   -- the English name the library knows the slider by
            if countNamed(name) > 1 then warn("[Dyser] Slider typing: more than one slider is named '" .. name .. "'; rename one."); return end
            local before = fill.Size.X.Scale
            Dyser:SetSlider(name, math.clamp(n / top, 0, 1))   -- moves the slider, updates the number, runs the Callback
            Dyser:AddHistory("⟷ " .. name .. " → " .. valueLabel.Text, COLORS.muted, function() Dyser:SetSlider(name, before) end)
        end)
    end
    Nav.makeSliderTypable = attach

    -- the number of a slider is a right-aligned TextLabel next to the row's "Label"
    local function consider(d)
        if d:IsA("TextLabel") and d.Name ~= "Label" and d.AnchorPoint.X == 1 then task.defer(attach, d) end
    end
    for _, d in ipairs(win:GetDescendants()) do consider(d) end
    win.DescendantAdded:Connect(consider)   -- sliders created later
end)

-- ── Key buttons (every keybind) ────────────────────────────────────────
-- Restyles the key button of every keybind row in the menu as a small "keycap": an accent outline, a bright
-- edge at the bottom, a soft highlight on top, hover glow, a press animation, and a pulsing outline while it waits
-- for you to press a key. All colors follow the menu's accent color. To style a key button anywhere else call
-- Nav.styleKeyButton(button) (the button is the one that shows the key name).
safe("Key buttons", function()
    local function style(btn)
        btn.Font = FONTS.bold
        btn.BackgroundColor3 = Color3.fromRGB(22, 22, 25)
        local outline = btn:FindFirstChildOfClass("UIStroke") or stroke(btn, COLORS.accent, 1, 0.5)
        Track.Stroke(outline); outline.Thickness = 1; outline.Transparency = 0.5

        local edge = Instance.new("Frame", btn)   -- the bright bottom edge of the keycap
        edge.AnchorPoint = Vector2.new(0.5, 1); edge.Position = UDim2.new(0.5, 0, 1, -1); edge.Size = UDim2.new(1, -8, 0, 2)
        edge.BorderSizePixel = 0; edge.BackgroundTransparency = 0.35; edge.ZIndex = btn.ZIndex + 1
        corner(edge, 1); Track.BG(edge)
        local shine = Instance.new("Frame", btn)  -- a faint line of light on the top edge
        shine.AnchorPoint = Vector2.new(0.5, 0); shine.Position = UDim2.new(0.5, 0, 0, 1); shine.Size = UDim2.new(1, -8, 0, 1)
        shine.BorderSizePixel = 0; shine.BackgroundColor3 = Color3.new(1, 1, 1); shine.BackgroundTransparency = 0.88
        shine.ZIndex = btn.ZIndex + 1
        local press = Instance.new("UIScale", btn)

        local hovering, pulse = false, nil
        local fast = TweenInfo.new(0.12)
        local function rest()   -- the look when nothing is happening
            TweenService:Create(outline, fast, { Transparency = hovering and 0.1 or 0.5 }):Play()
            TweenService:Create(edge, fast, { BackgroundTransparency = hovering and 0 or 0.35 }):Play()
            TweenService:Create(btn, fast, { BackgroundColor3 = hovering and Color3.fromRGB(32, 32, 37) or Color3.fromRGB(22, 22, 25) }):Play()
        end
        btn.MouseEnter:Connect(function() hovering = true; if not pulse then rest() end end)
        btn.MouseLeave:Connect(function()
            hovering = false
            TweenService:Create(press, fast, { Scale = 1 }):Play()
            if not pulse then rest() end
        end)
        btn.MouseButton1Down:Connect(function() TweenService:Create(press, TweenInfo.new(0.07), { Scale = 0.93 }):Play() end)
        btn.MouseButton1Up:Connect(function() TweenService:Create(press, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play() end)

        -- the library writes "..." on the button while it waits for a key
        btn:GetPropertyChangedSignal("Text"):Connect(function()
            local waiting = btn.Text == "..."
            if waiting and not pulse then
                outline.Transparency = 0.1; edge.BackgroundTransparency = 0
                pulse = TweenService:Create(outline, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.85 })
                pulse:Play()
            elseif not waiting and pulse then
                pulse:Cancel(); pulse = nil
                rest()
            end
        end)
    end
    Nav.styleKeyButton = style

    -- a keybind row is a frame with two buttons: the key button and the small on/off box next to it
    local styled = setmetatable({}, { __mode = "k" })
    local function considerRow(row)
        if not row or not row:IsA("Frame") or styled[row] then return end
        local buttons = {}
        for _, c in ipairs(row:GetChildren()) do if c:IsA("TextButton") then buttons[#buttons + 1] = c end end
        if #buttons ~= 2 then return end
        local key, box = buttons[1], buttons[2]
        if key.Size.X.Offset < box.Size.X.Offset then key, box = box, key end
        if box.Text == "x" or box.Text == "\u{2713}" then styled[row] = true; style(key) end
    end
    local window = screenGui:FindFirstChild("MenuWindow")
    if not window then return end
    for _, d in ipairs(window:GetDescendants()) do
        if d:IsA("TextButton") and (d.Text == "x" or d.Text == "\u{2713}") then considerRow(d.Parent) end
    end
    window.DescendantAdded:Connect(function(d)   -- keybinds created later (by the third module, for example)
        if d:IsA("TextButton") and (d.Text == "x" or d.Text == "\u{2713}") then task.defer(considerRow, d.Parent) end
    end)
end)

-- ── Button style (every button in the menu) ─────────────────────────────
-- Every button of the menu (the ones the library draws as a wide colored bar) is restyled here as a compact pill on
-- the RIGHT of its row; if the button has an entry in BUTTON_INFO, that text is shown on the LEFT and says what it does.
-- The pill has a light outline, a soft shine on top, an accent glow on hover and a gentle press. Click sound, History
-- entry, search and Callback still come from the library. Buttons added later are restyled too. Colors follow the
-- menu's accent color. To restyle a button by hand: Nav.styleSmallButton(button, description), where button is the
-- colored TextButton inside the button's row.
safe("Button style", function()
    -- button text (what is written on the pill) = what it does (shown on the left). Buttons that are not listed here
    -- get only the pill.
    local BUTTON_INFO = {
        ["Rejoin"]        = "Reconnects you to this server",
        ["Server Hop"]    = "Joins another public server",
        ["Bubble Theme"]  = "Decorative bubbles on buttons and tabs",
        ["Solid Theme"]   = "Flat look without bubbles",
    }
    Nav.buttonInfo = BUTTON_INFO   -- the third module adds the descriptions of its own buttons here
    local TextService = game:GetService("TextService")
    local win = screenGui:FindFirstChild("MenuWindow")
    if not win then return end
    local done = setmetatable({}, { __mode = "k" })

    -- the library draws a button as: Frame row > TextButton (empty text, full width) > TextLabel with the name
    local function isLibraryButton(btn)
        return btn:IsA("TextButton") and btn.Text == "" and btn.Size.X.Scale == 1 and btn.Size.X.Offset == -12
            and btn.Parent and btn.Parent:IsA("Frame") and btn:FindFirstChildWhichIsA("TextLabel") ~= nil
    end

    local function style(btn, description)
        if done[btn] then return end
        done[btn] = true
        local name = btn:FindFirstChildWhichIsA("TextLabel")
        local width = 62
        if name then   -- as wide as its text needs
            local ok, size = pcall(function()
                return TextService:GetTextSize(name.Text, name.TextSize, name.Font, Vector2.new(10000, 10000))
            end)
            if ok then width = math.clamp(size.X + 26, 62, 170) end
        end
        btn.AnchorPoint = Vector2.new(1, 0.5); btn.Position = UDim2.new(1, -6, 0.5, 0)
        btn.Size = UDim2.fromOffset(width, 18)
        for _, c in ipairs(btn:GetChildren()) do
            if c:IsA("UICorner") then c.CornerRadius = UDim.new(0, 9) end   -- pill shape
        end
        local tint = Instance.new("UIGradient", btn)   -- lighter at the top, a little darker at the bottom
        tint.Rotation = 90
        tint.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(185, 185, 185))
        local outline = stroke(btn, Color3.new(1, 1, 1), 1, 0.8)
        local glow = Track.Stroke(stroke(btn, COLORS.accent, 3, 1))   -- invisible until hover
        local shine = Instance.new("Frame", btn)   -- a thin light line near the top edge
        shine.AnchorPoint = Vector2.new(0.5, 0); shine.Position = UDim2.new(0.5, 0, 0, 2); shine.Size = UDim2.new(1, -14, 0, 1)
        shine.BorderSizePixel = 0; shine.BackgroundColor3 = Color3.new(1, 1, 1); shine.BackgroundTransparency = 0.8
        shine.ZIndex = 9
        corner(shine, 1)
        local fast = TweenInfo.new(0.12)
        btn.MouseEnter:Connect(function()
            TweenService:Create(outline, fast, { Transparency = 0.35 }):Play()
            TweenService:Create(glow, fast, { Transparency = 0.6 }):Play()
            TweenService:Create(shine, fast, { BackgroundTransparency = 0.55 }):Play()
        end)
        btn.MouseLeave:Connect(function()
            TweenService:Create(outline, fast, { Transparency = 0.8 }):Play()
            TweenService:Create(glow, fast, { Transparency = 1 }):Play()
            TweenService:Create(shine, fast, { BackgroundTransparency = 0.8 }):Play()
        end)
        btn.MouseButton1Down:Connect(function()
            TweenService:Create(outline, TweenInfo.new(0.06), { Transparency = 0 }):Play()
            TweenService:Create(glow, TweenInfo.new(0.06), { Transparency = 0.3 }):Play()
        end)

        -- the text on the left: a small accent bar and what the button does
        local descLabel
        local row = btn.Parent
        if description and row then
            local bar = Instance.new("Frame", row)
            bar.AnchorPoint = Vector2.new(0, 0.5); bar.Position = UDim2.new(0, 6, 0.5, 0); bar.Size = UDim2.fromOffset(3, 12)
            bar.BorderSizePixel = 0; corner(bar, 2); Track.BG(bar)
            descLabel = label(row, "TextLabel", { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -(16 + width + 14), 1, 0),
                Text = description, TextSize = 13, Font = FONTS.default, TextColor3 = COLORS.text,
                TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Category = "Labels" })
        end

        -- the text of the button may change (language): the pill gets as wide as the new text needs
        if name then
            name:GetPropertyChangedSignal("Text"):Connect(function()
                local ok, size = pcall(function()
                    return TextService:GetTextSize(name.Text, name.TextSize, name.Font, Vector2.new(10000, 10000))
                end)
                if not ok then return end
                local w = math.clamp(size.X + 26, 62, 170)
                btn.Size = UDim2.fromOffset(w, 18)
                if descLabel then descLabel.Size = UDim2.new(1, -(16 + w + 14), 1, 0) end
            end)
        end
    end
    Nav.styleSmallButton = function(btn, description) if isLibraryButton(btn) then style(btn, description) end end

    local function consider(d)
        if d:IsA("TextButton") then
            task.defer(function()   -- wait until the library has finished drawing the button
                if isLibraryButton(d) then
                    local name = d:FindFirstChildWhichIsA("TextLabel")
                    style(d, name and BUTTON_INFO[Nav.textOf(name)])
                end
            end)
        end
    end
    for _, d in ipairs(win:GetDescendants()) do consider(d) end
    win.DescendantAdded:Connect(consider)   -- buttons created later
end)

-- ── Smooth sections (the ^ arrows) ──────────────────────────────────────
-- The small arrow on every section header folds the section's functions away. The library does that instantly; here the
-- arrow is replaced by an identical one that folds the section smoothly: the functions shrink to nothing one under another
-- (and grow back when it opens), the header text fades, and the arrow turns instead of changing its symbol. Nothing else
-- changes: a folded section looks as before (only the arrow stays). Sections that are added later are handled too.
-- Nav.expandSection(header, instant) / Nav.collapseSection(header, instant) open and close a section from code.
safe("Smooth sections", function()
    local window = screenGui:FindFirstChild("MenuWindow")
    if not window then return end
    local TIME = 0.24
    local states = setmetatable({}, { __mode = "k" })

    local function isHeader(f) return f:IsA("Frame") and f:GetAttribute("DyserSection") == true end

    -- the functions that belong to a header: everything under it up to the next header (so a function you moved here counts)
    local function groupOf(header)
        local list = {}
        for i, c in ipairs(header.Parent:GetChildren()) do
            if c:IsA("GuiObject") then list[#list + 1] = { obj = c, idx = i } end
        end
        table.sort(list, function(a, b)
            if a.obj.LayoutOrder ~= b.obj.LayoutOrder then return a.obj.LayoutOrder < b.obj.LayoutOrder end
            return a.idx < b.idx
        end)
        local rows, found = {}, false
        for _, e in ipairs(list) do
            if e.obj == header then found = true
            elseif found then
                if isHeader(e.obj) then break end
                rows[#rows + 1] = e.obj
            end
        end
        return rows
    end

    local function setCollapsed(header, collapse, instant)
        local st = states[header]
        if not st or st.collapsed == collapse or st.busy then return end
        st.collapsed = collapse
        local info = TweenInfo.new(TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        local function go(obj, props)
            if instant then
                for k, v in pairs(props) do obj[k] = v end
            else
                TweenService:Create(obj, info, props):Play()
            end
        end

        go(st.arrow, { Rotation = collapse and 90 or 0 })
        for _, part in ipairs(st.parts) do
            if not collapse then part.obj.Visible = true end
            go(part.obj, { [part.prop] = collapse and 1 or part.shown })
        end

        local moving = {}
        if collapse then
            st.hidden = {}
            for _, row in ipairs(groupOf(header)) do
                if row.Visible then
                    local entry = { row = row, size = row.Size, clip = row.ClipsDescendants }
                    st.hidden[#st.hidden + 1] = entry
                    row.ClipsDescendants = true
                    go(row, { Size = UDim2.new(entry.size.X.Scale, entry.size.X.Offset, 0, 0) })
                end
            end
        else
            for _, entry in ipairs(st.hidden or {}) do
                local row = entry.row
                if row.Parent then
                    row.ClipsDescendants = true
                    row.Size = UDim2.new(entry.size.X.Scale, entry.size.X.Offset, 0, 0)
                    row.Visible = true
                    go(row, { Size = entry.size })
                end
            end
        end

        local function finish()
            if collapse then
                for _, entry in ipairs(st.hidden) do
                    entry.row.Visible = false; entry.row.Size = entry.size; entry.row.ClipsDescendants = entry.clip
                end
                for _, part in ipairs(st.parts) do part.obj.Visible = false end
            else
                for _, entry in ipairs(st.hidden or {}) do entry.row.ClipsDescendants = entry.clip end
                st.hidden = {}
            end
            st.busy = false
        end
        if instant then finish()
        else st.busy = true; task.delay(TIME + 0.03, finish) end
    end

    Nav.expandSection = function(header, instant) setCollapsed(header, false, instant) end
    Nav.collapseSection = function(header, instant) setCollapsed(header, true, instant) end
    Nav.sectionCollapsed = function(header) local st = states[header]; return st ~= nil and st.collapsed == true end

    -- a section header is a plain frame with a label, two lines and a small square "^" button
    local function attach(header)
        if not header or not header:IsA("Frame") or header.Active or header:GetAttribute("DyserSection") then return end
        if not (header.Parent and header.Parent:IsA("ScrollingFrame")) then return end
        local arrow
        for _, c in ipairs(header:GetChildren()) do
            -- a small square button anchored at the right (16x16 on the left side; the library makes it bigger on the right-hand
            -- tabs, so the exact size is not compared)
            if c:IsA("TextButton") and c.Text == "^" and c.AnchorPoint == Vector2.new(1, 0)
                and c.Size.X.Scale == 0 and c.Size.Y.Scale == 0
                and c.Size.X.Offset == c.Size.Y.Offset and c.Size.X.Offset >= 10 and c.Size.X.Offset <= 40 then
                arrow = c; break
            end
        end
        if not arrow or not header:FindFirstChildWhichIsA("TextLabel") then return end
        header:SetAttribute("DyserSection", true)

        local mine = arrow:Clone()     -- looks exactly like the library's arrow
        mine.Text = "^"; mine.Rotation = 0
        arrow.Visible = false          -- the library's own arrow (and its instant folding) is put away
        mine.Visible = true
        mine.Parent = header
        bindCursorHover(mine)

        local st = { arrow = mine, parts = {}, collapsed = false, hidden = {} }
        for _, c in ipairs(header:GetChildren()) do
            if c:IsA("Frame") then st.parts[#st.parts + 1] = { obj = c, prop = "BackgroundTransparency", shown = c.BackgroundTransparency }
            elseif c:IsA("TextLabel") then st.parts[#st.parts + 1] = { obj = c, prop = "TextTransparency", shown = c.TextTransparency } end
        end
        states[header] = st
        mine.MouseButton1Click:Connect(function()
            playsfx("click")
            setCollapsed(header, not st.collapsed)
        end)
    end

    for _, page in ipairs(window:GetDescendants()) do
        if page:IsA("ScrollingFrame") and page.Name:sub(-4) == "Page" then
            for _, c in ipairs(page:GetChildren()) do attach(c) end
        end
    end
    window.DescendantAdded:Connect(function(d)   -- sections created later
        if d:IsA("TextButton") and d.Text == "^" then task.defer(attach, d.Parent) end
    end)
end)

-- ── Smooth panels and dropdown arrows ───────────────────────────────────
-- Every other place that opens and closes gets the same smooth animation as the sections:
--   * the "^" arrow next to "General" folds the whole left panel, the one next to "Preview" folds the right-hand panel:
--     the panel rolls up (and rolls down again) instead of vanishing. The arrow turns instead of changing its symbol.
--     The arrow looks at what is on the screen, so it also stays right after a top tab was switched or the search
--     opened a tab.
--   * the arrow of a dropdown list turns while the list opens and closes (the list itself already slides in the library).
-- (The library's own arrows are put away and replaced by identical ones, as for the sections.)
safe("Smooth panels", function()
    local window = screenGui:FindFirstChild("MenuWindow")
    if not window then return end
    local TIME = 0.24
    local content = window:FindFirstChild("Content", true)
    local rightPane = window:FindFirstChild("RightPane", true)
    if not content or not rightPane then warn("[Dyser] Smooth panels: the panels were not found."); return end

    local divider   -- the thin line between the two panels
    for _, c in ipairs(content:GetChildren()) do
        if c:IsA("Frame") and c.Size == UDim2.new(0, 1, 1, 0) then divider = c; break end
    end

    local function leftPanes()   -- the library's own pane and the pane of every top tab; one of them is on the screen
        local list = {}
        for _, c in ipairs(content:GetChildren()) do
            if c:IsA("GuiObject") and (c.Name == "LeftPane" or c.Name:sub(-9) == "_LeftPane") then list[#list + 1] = c end
        end
        return list
    end
    local function visibleLeftPane()
        for _, p in ipairs(leftPanes()) do if p.Visible then return p end end
    end
    local function paneOfSelectedTab()
        for _, e in ipairs(Nav.topTabBtns) do
            if e.button == Nav.selectedTop then
                return content:FindFirstChild(e.name .. "_LeftPane") or content:FindFirstChild("LeftPane")
            end
        end
        return content:FindFirstChild("LeftPane")
    end

    -- rolls a panel up (hide = true) or down (hide = false); its height goes to zero, it is clipped
    local fullSizes = setmetatable({}, { __mode = "k" })
    local function roll(pane, hide)
        if not pane then return end
        local info = TweenInfo.new(TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        if hide then
            fullSizes[pane] = pane.Size
            local full = pane.Size
            pane.ClipsDescendants = true
            TweenService:Create(pane, info, { Size = UDim2.new(full.X.Scale, full.X.Offset, 0, 0) }):Play()
            task.delay(TIME + 0.03, function() pane.Visible = false; pane.Size = full end)
        else
            local full = fullSizes[pane] or pane.Size
            pane.ClipsDescendants = true
            pane.Size = UDim2.new(full.X.Scale, full.X.Offset, 0, 0)
            pane.Visible = true
            TweenService:Create(pane, info, { Size = full }):Play()
        end
    end

    local function takeOver(titleText, onClick, isFolded)
        local holder, arrow
        for _, d in ipairs(window:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text == titleText then
                local b = d:FindFirstChildWhichIsA("TextButton")
                if b and b.Text == "^" then holder, arrow = d, b; break end
            end
        end
        if not arrow then warn("[Dyser] Smooth panels: the arrow next to '" .. titleText .. "' was not found."); return end
        local mine = arrow:Clone()
        mine.Text = "^"; mine.Rotation = 0; mine.Visible = true
        arrow.Visible = false
        mine.Parent = holder
        bindCursorHover(mine)
        local busy = false
        local function pointTo(folded)
            TweenService:Create(mine, TweenInfo.new(TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Rotation = folded and 90 or 0 }):Play()
        end
        mine.MouseButton1Click:Connect(function()
            if busy then return end
            busy = true
            playsfx("click")
            local folded = onClick()
            pointTo(folded)
            task.delay(TIME + 0.05, function() busy = false end)
        end)
        task.spawn(function()   -- keep the arrow right when the panel was changed by something else
            local last
            while mine.Parent do
                task.wait(0.25)
                if not busy then
                    local folded = isFolded()
                    if folded ~= last then last = folded; pointTo(folded) end
                end
            end
        end)
    end

    -- "General" folds the left panel (the one that is on the screen)
    takeOver("General", function()
        local pane = visibleLeftPane()
        if pane then
            roll(pane, true)
            if divider then TweenService:Create(divider, TweenInfo.new(TIME), { BackgroundTransparency = 1 }):Play() end
            return true
        end
        roll(paneOfSelectedTab(), false)
        if divider then TweenService:Create(divider, TweenInfo.new(TIME), { BackgroundTransparency = 0 }):Play() end
        return false
    end, function() return visibleLeftPane() == nil end)

    -- "Preview" folds the right-hand panel
    takeOver("Preview", function()
        if rightPane.Visible then roll(rightPane, true); return true end
        roll(rightPane, false)
        return false
    end, function() return not rightPane.Visible end)

    -- the state of the two panels and a way to fold / open them from code (used by the preset link of the third module)
    Nav.panelsFolded = function() return { left = visibleLeftPane() == nil, right = not rightPane.Visible } end
    Nav.foldPanel = function(which, fold)
        if which == "left" then
            local pane = visibleLeftPane()
            if fold and pane then
                roll(pane, true)
                if divider then TweenService:Create(divider, TweenInfo.new(TIME), { BackgroundTransparency = 1 }):Play() end
            elseif not fold and not pane then
                roll(paneOfSelectedTab(), false)
                if divider then TweenService:Create(divider, TweenInfo.new(TIME), { BackgroundTransparency = 0 }):Play() end
            end
        else
            if fold and rightPane.Visible then roll(rightPane, true)
            elseif not fold and not rightPane.Visible then roll(rightPane, false) end
        end
    end

    -- dropdown arrows: the library switches a small label between "v" and "^"; that label is hidden and a copy of the "v"
    -- turns instead
    local function attachDropdownArrow(lbl)
        if not lbl or lbl:GetAttribute("DyserArrow") or lbl.Text ~= "v" then return end
        local button = lbl.Parent
        if not (button and button:IsA("TextButton") and button.Parent and button.Parent:IsA("Frame")) then return end
        lbl:SetAttribute("DyserArrow", true)
        local mine = lbl:Clone()
        mine.Text = "v"; mine.Rotation = 0
        Track.TextElement(mine)   -- follows the accent color like the original
        mine.Parent = button
        lbl.TextTransparency = 1
        lbl:GetPropertyChangedSignal("Text"):Connect(function()
            TweenService:Create(mine, TweenInfo.new(TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                { Rotation = lbl.Text == "^" and 180 or 0 }):Play()
        end)
    end
    for _, d in ipairs(window:GetDescendants()) do
        if d:IsA("TextLabel") then attachDropdownArrow(d) end
    end
    window.DescendantAdded:Connect(function(d)   -- dropdowns created later
        if d:IsA("TextLabel") and d.Text == "v" then task.defer(attachDropdownArrow, d) end
    end)
end)

-- ── Trash tab: where functions and tabs you do not like are kept ───────
-- The last right-hand tab. To put something away:
--   * a FUNCTION (from a left tab or a right tab): hold Left Shift, drag it onto this tab's button and let go
--   * a whole TAB (a side tab like "Visuals" or a top tab like "Misc"): drag its button onto this tab's button and let go.
--     All its functions move here under a banner and the tab button disappears
-- Dragging is not needed: the two rows at the top of the tab ("Put a function away" / "Put a tab away") open a list of
-- EVERYTHING in the menu (all left and right tabs); type to filter it and click what you want to put away.
-- To take things out: drag a function onto any other tab, or press "Restore" on a tab's banner (everything goes back to
-- where it was and the tab comes back). Functions keep working while they are here, and the search still finds them.
safe("Trash tab", function()
    local window = screenGui:FindFirstChild("MenuWindow")
    local Trash = Window:AddRightTab("Trash", { Order = 100 })   -- 100 = after all the other right-hand tabs
    local page = Trash:GetPage()
    Trash:AddSection("Unwanted functions")
    local note = Instance.new("TextLabel", page)   -- a plain label (not a function), so it cannot be dragged away
    note.Name = "TrashNote"; note.Size = UDim2.new(1, 0, 0, 0); note.AutomaticSize = Enum.AutomaticSize.Y
    note.BackgroundTransparency = 1; note.TextWrapped = true; note.TextXAlignment = Enum.TextXAlignment.Left
    note.TextYAlignment = Enum.TextYAlignment.Top; note.Font = FONTS.default; note.TextSize = 12; note.TextColor3 = COLORS.muted
    note.Text = "Use the two rows below to pick what to put away: any function or any tab of the whole menu. You can also hold "
        .. "Left Shift and drag a function (or drag a tab's button) onto the Trash tab. To take something out, drag a function "
        .. "onto any other tab, or press Restore on a tab's banner."
    local notePad = Instance.new("UIPadding", note)
    notePad.PaddingLeft = UDim.new(0, 4); notePad.PaddingRight = UDim.new(0, 4); notePad.PaddingTop = UDim.new(0, 2); notePad.PaddingBottom = UDim.new(0, 4)

    for _, e in ipairs(Nav.rightTabBtns) do   -- the drag code needs to know where this tab's button is
        if e.name == "Trash" then Nav.trashButton = e.button end
    end

    local function sortedChildren(pg)   -- the things on a page in the order they are shown
        local list = {}
        for i, c in ipairs(pg:GetChildren()) do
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
    local function normalizePage(pg) for i, c in ipairs(sortedChildren(pg)) do c.LayoutOrder = i end end

    -- everything on the given pages goes to the Trash under a banner; the tab buttons are hidden; "Restore" undoes it
    local packages = {}   -- the tabs that are in the Trash as tabs: { title, kind, name, top, items, buttons, banner, restore }
    Nav.trashPackages = packages
    local function pack(title, pages, buttons, kind, tabName, topName)
        local items = {}
        for _, pg in ipairs(pages) do
            normalizePage(pg)
            for _, c in ipairs(sortedChildren(pg)) do items[#items + 1] = { obj = c, page = pg, order = c.LayoutOrder } end
        end
        normalizePage(page)
        local last = #sortedChildren(page)

        local banner = Instance.new("Frame", page)
        banner.Name = "TrashBanner"; banner.LayoutOrder = last + 1; banner.Size = UDim2.new(1, 0, 0, 26)
        banner.BackgroundColor3 = Color3.fromRGB(14, 14, 17); banner.BorderSizePixel = 0
        corner(banner, 4); Track.Stroke(stroke(banner, COLORS.accent, 1, 0.55))
        local text = Instance.new("TextLabel", banner)
        text.Position = UDim2.fromOffset(8, 0); text.Size = UDim2.new(1, -86, 1, 0); text.BackgroundTransparency = 1
        text.Font = FONTS.bold; text.TextSize = 12; text.TextColor3 = COLORS.text; text.TextXAlignment = Enum.TextXAlignment.Left
        text.TextTruncate = Enum.TextTruncate.AtEnd; text.Text = title
        local restore = Instance.new("TextButton", banner)
        restore.AnchorPoint = Vector2.new(1, 0.5); restore.Position = UDim2.new(1, -4, 0.5, 0); restore.Size = UDim2.fromOffset(72, 18)
        restore.AutoButtonColor = false; restore.BorderSizePixel = 0; restore.Text = "Restore"
        restore.Font = FONTS.bold; restore.TextSize = 11; restore.TextColor3 = COLORS.white
        corner(restore, 9); Track.BG(restore); bindCursorHover(restore)

        for i, it in ipairs(items) do
            it.obj.LayoutOrder = last + 1 + i
            it.obj.Parent = page
            if Nav.setRowPage then Nav.setRowPage(it.obj, page) end
        end
        for _, b in ipairs(buttons) do b.Visible = false end

        local package = { title = title, kind = kind, name = tabName, top = topName, items = items, buttons = buttons, banner = banner }
        local function restorePackage()
            for _, it in ipairs(items) do
                if it.obj.Parent == page then   -- things you already took out by hand stay where you put them
                    it.obj.LayoutOrder = it.order
                    it.obj.Parent = it.page
                    if Nav.setRowPage then Nav.setRowPage(it.obj, it.page) end
                end
            end
            for _, b in ipairs(buttons) do b.Visible = true end
            banner:Destroy()
            for i, other in ipairs(packages) do
                if other == package then table.remove(packages, i); break end
            end
        end
        package.restore = restorePackage
        packages[#packages + 1] = package
        restore.MouseButton1Click:Connect(function()
            playsfx("click")
            restorePackage()
            AddLog('Restored "' .. title .. '"', COLORS.accent)
        end)
        AddLog('Put "' .. title .. '" in the Trash', COLORS.accent)
    end
    Nav.restoreAllTrash = function()   -- every tab in the Trash goes back (used when a preset is loaded)
        for i = #packages, 1, -1 do pcall(packages[i].restore) end
    end

    -- ---------- the pick lists: put a function or a tab away without dragging ----------
    local function nameOf(row)
        local l = row:FindFirstChild("Label")
        if l and l:IsA("TextLabel") and l.Text ~= "" then return l.Text end
        for _, d in ipairs(row:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text ~= "" then return d.Text end
        end
    end

    -- one function goes to the end of the Trash tab; the History entry puts it back
    local function sendRow(row)
        local from = row.Parent
        if not from or from == page then return end
        local oldOrder = row.LayoutOrder
        normalizePage(from); normalizePage(page)
        local function put(toPage, order)
            row.LayoutOrder = order; row.Parent = toPage
            if Nav.setRowPage then Nav.setRowPage(row, toPage) end
        end
        oldOrder = row.LayoutOrder
        put(page, #sortedChildren(page) + 1)
        local name = nameOf(row) or "function"
        AddLog('Put "' .. name .. '" in the Trash', COLORS.accent)
        pcall(function()
            Dyser:AddHistory("↔ " .. name .. " → Trash", COLORS.text, function() put(from, oldOrder) end)
        end)
    end
    Nav.trashFunction = sendRow

    local function locationOf(pg)
        if pg.Parent and pg.Parent.Name:sub(-9) == "_LeftPane" then return pg.Parent.Name:sub(1, -10) .. " ▸ " .. pg.Name:sub(1, -5) end
        local info = Nav.subPages and Nav.subPages[pg]
        if info then return info.tab .. " ▸ " .. info.title end
        if pg.Parent and pg.Parent.Name == "RightPane" then return pg.Name:sub(1, -5) end
    end

    local function functionItems()   -- every function of the menu that is not in the Trash yet
        if Nav.scanRows then Nav.scanRows() end
        local items = {}
        for _, pg in ipairs(window:GetDescendants()) do
            if pg:IsA("ScrollingFrame") and pg.Name:sub(-4) == "Page" and pg ~= page and pg.Name ~= "InfoPage" and pg.Name ~= "HistoryPage" then
                local loc = locationOf(pg)
                if loc then
                    for _, row in ipairs(pg:GetChildren()) do
                        if row:IsA("Frame") and row.Active then
                            local name = nameOf(row)
                            if name then items[#items + 1] = { text = name, sub = loc, row = row } end
                        end
                    end
                end
            end
        end
        table.sort(items, function(a, b)
            if a.sub ~= b.sub then return a.sub < b.sub end
            return a.text < b.text
        end)
        return items
    end

    local function tabItems()   -- every top tab and side tab that is on the bar
        local items = {}
        for _, e in ipairs(Nav.topTabBtns) do
            if e.button.Visible then items[#items + 1] = { text = e.name, sub = "top tab (all its tabs)", button = e.button, kind = "top" } end
        end
        for _, d in ipairs(window:GetDescendants()) do
            if d:IsA("ScrollingFrame") and d.Name:sub(-10) == "_SidePanel" then
                for _, b in ipairs(d:GetChildren()) do
                    local l = b:IsA("TextButton") and b.Visible and b:FindFirstChildWhichIsA("TextLabel")
                    if l then items[#items + 1] = { text = l.Text, sub = "tab of " .. d.Name:sub(1, -11), button = b, kind = "side" } end
                end
            end
        end
        return items
    end

    -- the list: a filter box and the things to pick from; it closes when you pick, press Escape or click away
    local RunService = game:GetService("RunService")
    local popup, popupOwner, overPopup, watcher
    local function closePicker()
        if popup then popup:Destroy(); popup = nil end
        if watcher then watcher:Disconnect(); watcher = nil end
        popupOwner, overPopup = nil, false
    end
    local function openPicker(anchor, items, onPick)
        closePicker()
        popupOwner = anchor
        local scale = math.max(uiScale.Scale, 0.01)
        local ap, as = (anchor.AbsolutePosition - window.AbsolutePosition) / scale, anchor.AbsoluteSize / scale
        local width, height = math.max(250, as.X + 120), 260
        local winSize = window.AbsoluteSize / scale
        local y = ap.Y + as.Y + 3
        if y + height > winSize.Y - 6 then y = math.max(6, ap.Y - height - 3) end   -- no room below: open it above
        local x = math.max(6, math.min(ap.X + as.X - width, winSize.X - width - 6))

        popup = Instance.new("Frame")
        popup.Name = "DyserPicker"; popup.Active = true; popup.ZIndex = 260; popup.BorderSizePixel = 0
        popup.Position = UDim2.fromOffset(x, y); popup.Size = UDim2.fromOffset(width, height)
        popup.BackgroundColor3 = Color3.fromRGB(10, 10, 13)
        corner(popup, 6); Track.Stroke(stroke(popup, COLORS.accent, 1, 0.3))
        popup.MouseEnter:Connect(function() overPopup = true end)
        popup.MouseLeave:Connect(function() overPopup = false end)

        local filter = Instance.new("TextBox", popup)
        filter.Position = UDim2.fromOffset(6, 6); filter.Size = UDim2.new(1, -12, 0, 24); filter.BorderSizePixel = 0
        filter.BackgroundColor3 = Color3.fromRGB(18, 18, 21); filter.ZIndex = 261; filter.ClearTextOnFocus = false
        filter.Font = Enum.Font.Code; filter.TextSize = 12; filter.TextColor3 = COLORS.text; filter.Text = ""
        filter.PlaceholderText = "Type to filter..."; filter.PlaceholderColor3 = COLORS.muted
        filter.TextXAlignment = Enum.TextXAlignment.Left
        corner(filter, 4)
        local pad = Instance.new("UIPadding", filter); pad.PaddingLeft = UDim.new(0, 8)

        local list = Instance.new("ScrollingFrame", popup)
        list.Position = UDim2.fromOffset(6, 36); list.Size = UDim2.new(1, -12, 1, -42); list.BackgroundTransparency = 1
        list.BorderSizePixel = 0; list.ScrollBarThickness = 3; list.ScrollBarImageColor3 = COLORS.accent; list.ZIndex = 261
        list.CanvasSize = UDim2.new(); list.AutomaticCanvasSize = Enum.AutomaticSize.Y
        local layout = Instance.new("UIListLayout", list); layout.Padding = UDim.new(0, 2)

        local function render()
            for _, c in ipairs(list:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
            local q = filter.Text:lower():match("^%s*(.-)%s*$")
            local shown = 0
            for _, item in ipairs(items) do
                if q == "" or (item.text .. " " .. item.sub):lower():find(q, 1, true) then
                    shown = shown + 1
                    local b = Instance.new("TextButton", list)
                    b.Size = UDim2.new(1, 0, 0, 24); b.BorderSizePixel = 0; b.AutoButtonColor = false; b.Text = ""; b.ZIndex = 262
                    b.BackgroundColor3 = COLORS.accent; b.BackgroundTransparency = 1
                    local n = Instance.new("TextLabel", b)
                    n.Position = UDim2.fromOffset(6, 0); n.Size = UDim2.new(0.5, -6, 1, 0); n.BackgroundTransparency = 1; n.ZIndex = 263
                    n.Font = FONTS.bold; n.TextSize = 12; n.TextColor3 = COLORS.text; n.TextXAlignment = Enum.TextXAlignment.Left
                    n.TextTruncate = Enum.TextTruncate.AtEnd; n.Text = item.text
                    local w = Instance.new("TextLabel", b)
                    w.AnchorPoint = Vector2.new(1, 0); w.Position = UDim2.new(1, -6, 0, 0); w.Size = UDim2.new(0.5, -6, 1, 0)
                    w.BackgroundTransparency = 1; w.ZIndex = 263; w.Font = Enum.Font.Code; w.TextSize = 10; w.TextColor3 = COLORS.muted
                    w.TextXAlignment = Enum.TextXAlignment.Right; w.TextTruncate = Enum.TextTruncate.AtEnd; w.Text = item.sub
                    b.MouseEnter:Connect(function() b.BackgroundTransparency = 0.75 end)
                    b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
                    b.MouseButton1Click:Connect(function()
                        playsfx("click")
                        closePicker()
                        pcall(onPick, item)
                    end)
                end
            end
            if shown == 0 then
                local none = Instance.new("TextLabel", list)
                none.Size = UDim2.new(1, 0, 0, 24); none.BackgroundTransparency = 1; none.ZIndex = 262; none.Font = Enum.Font.Code
                none.TextSize = 11; none.TextColor3 = COLORS.muted; none.Text = "  nothing to put away"; none.TextXAlignment = Enum.TextXAlignment.Left
            end
        end
        filter:GetPropertyChangedSignal("Text"):Connect(render)
        render()
        popup.Parent = window
        filter:CaptureFocus()

        watcher = gconnect(RunService.Heartbeat, function()   -- closes when the Trash tab or the menu is no longer on the screen
            if not (page.Visible and window.Visible and screenGui.Enabled) then closePicker() end
        end)
    end
    gconnect(UserInputService.InputBegan, function(input)
        if not popup then return end
        if input.KeyCode == Enum.KeyCode.Escape then closePicker()
        elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not overPopup then
            task.defer(function() if popup and not overPopup and popupOwner and not popupOwner:GetAttribute("Over") then closePicker() end end)
        end
    end)

    local function addPickerRow(title, items, onPick)
        local row = Instance.new("Frame", page)
        row.Name = "TrashPicker"; row.Size = UDim2.new(1, 0, 0, 26); row.BorderSizePixel = 0
        row.BackgroundColor3 = Color3.fromRGB(8, 8, 10); row.BackgroundTransparency = 0.1; corner(row, 4)
        local text = Instance.new("TextLabel", row)
        text.Position = UDim2.fromOffset(8, 0); text.Size = UDim2.new(1, -92, 1, 0); text.BackgroundTransparency = 1
        text.Font = FONTS.default; text.TextSize = 12; text.TextColor3 = COLORS.text; text.TextXAlignment = Enum.TextXAlignment.Left
        text.TextTruncate = Enum.TextTruncate.AtEnd; text.Text = title
        local choose = Instance.new("TextButton", row)
        choose.AnchorPoint = Vector2.new(1, 0.5); choose.Position = UDim2.new(1, -4, 0.5, 0); choose.Size = UDim2.fromOffset(80, 18)
        choose.AutoButtonColor = false; choose.BorderSizePixel = 0; choose.Text = "Choose..."
        choose.Font = FONTS.bold; choose.TextSize = 11; choose.TextColor3 = COLORS.white
        corner(choose, 9); Track.BG(choose); bindCursorHover(choose)
        choose.MouseEnter:Connect(function() choose:SetAttribute("Over", true) end)
        choose.MouseLeave:Connect(function() choose:SetAttribute("Over", nil) end)
        choose.MouseButton1Click:Connect(function()
            playsfx("click")
            if popupOwner == choose then closePicker() else openPicker(choose, items(), onPick) end
        end)
    end
    addPickerRow("Put a function away", functionItems, function(item) sendRow(item.row) end)
    addPickerRow("Put a tab away", tabItems, function(item) Nav.putTabInTrash(item.button, item.kind) end)

    -- kind = "side" (a side tab) or "top" (a top tab); called by the tab drag code when a tab is dropped on the Trash tab
    Nav.putTabInTrash = function(btn, kind)
        if kind == "side" then
            local panel = btn.Parent
            local top = panel.Name:sub(1, -11)
            local label = btn:FindFirstChildWhichIsA("TextLabel")
            local pane = window:FindFirstChild(top .. "_LeftPane", true)
            local pg = label and pane and pane:FindFirstChild(Nav.textOf(label) .. "Page")
            if not pg then return end
            local wasOpen = pg.Visible
            pack(label.Text .. "  ·  from " .. top, { pg }, { btn }, "side", Nav.textOf(label), top)
            if wasOpen and Nav.selectSideTab then   -- open another tab of the same top tab instead
                for _, b in ipairs(panel:GetChildren()) do
                    local l2 = b:IsA("TextButton") and b.Visible and b ~= btn and b:FindFirstChildWhichIsA("TextLabel")
                    if l2 then Nav.selectSideTab(top, Nav.textOf(l2)); break end
                end
            end
        else
            local name
            for _, e in ipairs(Nav.topTabBtns) do if e.button == btn then name = e.name end end
            local pane = name and window:FindFirstChild(name .. "_LeftPane", true)
            if not pane then return end
            local pages = {}
            for _, c in ipairs(pane:GetChildren()) do
                if c:IsA("ScrollingFrame") and c.Name:sub(-4) == "Page" then pages[#pages + 1] = c end
            end
            local wasOpen = Nav.selectedTop == btn
            pack(name .. "  ·  the whole tab", pages, { btn }, "top", name)
            if wasOpen and Nav.selectTopTab then   -- open another top tab instead
                for _, e in ipairs(Nav.topTabBtns) do
                    if e.button.Visible and e.button ~= btn then Nav.selectTopTab(e.name); break end
                end
            end
        end
    end
end)

-- ── 4. Draggable tabs ──────────────────────────────────────────────────
-- Press a tab and drag it along its bar to put it where you want: top tabs, side tabs and the right-hand tabs.
-- A press without movement is still a normal click. Mouse only (on touch screens the bars scroll instead).
-- While you drag, a floating copy of the tab follows the mouse and the real tab (dimmed) shows where it will land.
-- The order lasts for the session. For tabs created later, call Nav.makeTabDraggable(button, "X") (or "Y" for a vertical list).
safe("Draggable tabs", function()
    local window = screenGui:FindFirstChild("MenuWindow")
    if not window then return end
    local RunService = game:GetService("RunService")
    local THRESHOLD = 8      -- pixels the mouse must move before a press turns into a drag
    local busy = false       -- only one tab can be dragged at a time

    -- the tabs that live in the same bar, in their current visual order (left to right / top to bottom)
    local function siblingsOf(btn, axis)
        local list = {}
        for _, b in ipairs(btn.Parent:GetChildren()) do
            if b:GetAttribute("DyserTab") and b.Visible then table.insert(list, b) end
        end
        table.sort(list, function(a, b) return a.AbsolutePosition[axis] < b.AbsolutePosition[axis] end)
        return list
    end

    local function isShown(obj)   -- the object and everything above it up to the window is visible
        local o = obj
        while o and o ~= window do
            if o:IsA("GuiObject") and not o.Visible then return false end
            o = o.Parent
        end
        return o == window and window.Visible
    end

    local function attach(btn, axis)   -- axis: "X" for horizontal bars, "Y" for a vertical list
        if btn:GetAttribute("DyserTab") then return end   -- already draggable
        btn:SetAttribute("DyserTab", true)
        btn.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 or busy then return end
            local start = UserInputService:GetMouseLocation()
            local scale = math.max(uiScale.Scale, 0.01)
            -- only DIFFERENCES between positions are used below, so it does not matter that Position and AbsolutePosition
            -- are not in the same coordinate space in this menu
            local startCenter = btn.AbsolutePosition + btn.AbsoluteSize / 2
            local startLocal = (btn.AbsolutePosition - window.AbsolutePosition) / scale   -- button position inside the window
            local oldTransparency = btn.BackgroundTransparency
            local conn, ghost, moved, mark, markOn

            -- side tabs and top tabs can also be dropped on the Trash tab: the whole tab is put away there
            local trashKind
            if axis == "Y" and btn.Parent and btn.Parent.Name:sub(-10) == "_SidePanel" then trashKind = "side" end
            for _, e in ipairs(Nav.topTabBtns) do if e.button == btn then trashKind = "top" end end

            local function setMark(on)   -- outline the Trash tab while the tab is over it
                if on == markOn then return end
                markOn = on
                if mark then mark:Destroy(); mark = nil end
                if on and Nav.trashButton then
                    mark = Instance.new("UIStroke"); mark.Name = "DyserDropMark"; mark.Color = COLORS.accent; mark.Thickness = 2
                    mark.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; mark.Parent = Nav.trashButton
                end
            end
            local function overTrash()
                local tb = Nav.trashButton
                if not (trashKind and tb and tb.Parent and isShown(tb)) then return false end
                local mp = UserInputService:GetMouseLocation() - Vector2.new(0, Nav.guiInset and Nav.guiInset() or 0)
                local p, s = tb.AbsolutePosition, tb.AbsoluteSize
                return mp.X >= p.X and mp.X <= p.X + s.X and mp.Y >= p.Y and mp.Y <= p.Y + s.Y
            end

            local function finish()
                setMark(false)
                if conn then conn:Disconnect(); conn = nil end
                if ghost then ghost:Destroy(); ghost = nil end
                if moved then btn.BackgroundTransparency = oldTransparency end
                busy = false
            end

            local function step()
                if not btn.Parent or not window.Parent then finish(); return end
                if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
                    if moved and overTrash() then pcall(Nav.putTabInTrash, btn, trashKind) end   -- let go over the Trash tab
                    finish(); return
                end
                local delta = UserInputService:GetMouseLocation() - start
                if not moved then
                    if delta.Magnitude < THRESHOLD then return end
                    moved, busy = true, true
                    -- floating copy of the tab (a child of the window, so it scales like the rest of the menu)
                    ghost = btn:Clone()
                    ghost:SetAttribute("DyserTab", nil)
                    ghost.Active = false
                    ghost.AnchorPoint = Vector2.new(0, 0)
                    ghost.Size = UDim2.fromOffset(btn.AbsoluteSize.X / scale, btn.AbsoluteSize.Y / scale)
                    ghost.ZIndex = 300
                    ghost.BackgroundTransparency = 0.15
                    ghost.Parent = window
                    btn.BackgroundTransparency = 0.65   -- the real tab is dimmed: it marks where the tab will land
                end
                ghost.Position = UDim2.fromOffset(startLocal.X + delta.X / scale, startLocal.Y + delta.Y / scale)

                if overTrash() then setMark(true); return end   -- over the Trash tab: no reordering, the tab will go there
                setMark(false)

                -- the tab takes the slot under the center of the floating copy
                local center = startCenter[axis] + delta[axis]
                local list = siblingsOf(btn, axis)
                local current = table.find(list, btn)
                local target = 1
                for _, b in ipairs(list) do
                    if b ~= btn and (b.AbsolutePosition[axis] + b.AbsoluteSize[axis] / 2) < center then target = target + 1 end
                end
                if current and target ~= current then
                    table.remove(list, current)
                    table.insert(list, target, btn)
                    for i, b in ipairs(list) do b.LayoutOrder = i end
                end
            end

            conn = gconnect(RunService.RenderStepped, function()
                local ok, err = pcall(step)
                if not ok then warn("[Dyser] tab drag stopped: " .. tostring(err)); finish() end
            end)
        end)
    end
    Nav.makeTabDraggable = attach

    local function scanTabs()   -- also called by Nav.refresh() after tabs were created later
        for _, e in ipairs(Nav.topTabBtns) do attach(e.button, "X") end
        for _, e in ipairs(Nav.rightTabBtns) do attach(e.button, "X") end
        for _, e in ipairs(Nav.sideButtons) do attach(e.button, "Y") end   -- the built-in side list (empty unless SIDE_TABS is used)
        -- side tabs made with AddSideTab live in one panel per top tab, named "<top tab>_SidePanel"
        local body = window:FindFirstChild("Body")
        if body then
            for _, panel in ipairs(body:GetChildren()) do
                if panel:IsA("ScrollingFrame") and panel.Name:sub(-10) == "_SidePanel" then
                    for _, b in ipairs(panel:GetChildren()) do
                        if b:IsA("TextButton") then attach(b, "Y") end
                    end
                end
            end
        end
    end
    Nav.scanTabs = scanTabs
    scanTabs()
end)

-- ── 5. Movable functions ───────────────────────────────────────────────
-- Hold LEFT SHIFT and drag a function: up or down to move it inside its group (the rows between two section headers), or
-- onto a tab button (a side tab, a top tab or a right-hand tab) to move it to that tab. The tab lights up while you are
-- over it; release the mouse to drop. Moves are recorded in History (the revert button puts the function back).
-- While Shift is held every function is tinted so you can see that it can be moved; nothing is added to the menu otherwise.
-- (Shift is used because sliders, inputs and buttons already use plain mouse presses.) Everything lasts for the session.
-- It can be switched off in Settings > Layout > Move Functions. For rows created later: Nav.makeRowMovable(row, page).
-- Note: the menu search still points a moved function to the tab it was created on.
safe("Movable functions", function()
    local window = screenGui:FindFirstChild("MenuWindow")
    if not window then return end
    local RunService = game:GetService("RunService")
    local THRESHOLD = 6    -- pixels the mouse must move before a press turns into a drag
    local busy = false     -- only one function can be dragged at a time
    local movable = {}     -- registered functions: { row = Frame, page = ScrollingFrame }
    local covers = {}      -- the tinted covers that exist while Shift is held

    -- all children of a page in their display order: LayoutOrder first, then creation order (what UIListLayout does)
    local function orderedChildren(page)
        local list = {}
        for i, c in ipairs(page:GetChildren()) do
            if c:IsA("GuiObject") then table.insert(list, { obj = c, idx = i }) end
        end
        table.sort(list, function(a, b)
            if a.obj.LayoutOrder ~= b.obj.LayoutOrder then return a.obj.LayoutOrder < b.obj.LayoutOrder end
            return a.idx < b.idx
        end)
        local out = {}
        for _, e in ipairs(list) do table.insert(out, e.obj) end
        return out
    end

    -- rows start with equal LayoutOrder, so give every child its own number (same visual order) before the first move
    local function normalize(page)
        if page:GetAttribute("DyserOrdered") then return end
        for i, c in ipairs(orderedChildren(page)) do c.LayoutOrder = i end
        page:SetAttribute("DyserOrdered", true)
    end

    local function nameOf(row)
        local l = row:FindFirstChild("Label")
        if l and l:IsA("TextLabel") and l.Text ~= "" then return l.Text end
        for _, d in ipairs(row:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text ~= "" then return d.Text end
        end
        return "function"
    end

    -- the tabs a function can be dropped on: the side tabs of the open top tab, the top tabs (they open their first side
    -- tab) and the right-hand tabs. Info and History are not lists of functions, so they are left out.
    local function collectTargets()
        local list = {}
        for _, d in ipairs(window:GetDescendants()) do
            if d:IsA("ScrollingFrame") and d.Name:sub(-10) == "_SidePanel" then
                local pane = window:FindFirstChild(d.Name:sub(1, -11) .. "_LeftPane", true)
                for _, b in ipairs(d:GetChildren()) do
                    local t = b:IsA("TextButton") and b:FindFirstChildWhichIsA("TextLabel")
                    local pg = t and pane and pane:FindFirstChild(Nav.textOf(t) .. "Page")
                    if pg then table.insert(list, { button = b, page = pg, name = t.Text }) end
                end
            end
        end
        for _, e in ipairs(Nav.topTabBtns) do
            local pane = window:FindFirstChild(e.name .. "_LeftPane", true)
            local first
            for _, c in ipairs(pane and pane:GetChildren() or {}) do
                if c:IsA("ScrollingFrame") and c.Name:sub(-4) == "Page" then first = c; break end
            end
            if first then table.insert(list, { button = e.button, page = first, name = e.name }) end
        end
        for _, e in ipairs(Nav.rightTabBtns) do
            local pg = Nav.rightTabPgs[e.name]
            if pg and Nav.subHosts and Nav.subHosts[pg] then pg = Nav.subHosts[pg]() end
            if pg and e.name ~= "Info" and e.name ~= "History" then table.insert(list, { button = e.button, page = pg, name = e.name }) end
        end
        for pg, info in pairs(Nav.subPages or {}) do
            table.insert(list, { button = info.button, page = pg, name = info.title })
        end
        return list
    end

    local function shown(obj)   -- the object and everything above it up to the window is visible
        local o = obj
        while o and o ~= window do
            if o:IsA("GuiObject") and not o.Visible then return false end
            o = o.Parent
        end
        return o == window and window.Visible
    end

    -- which tab button the mouse is over (the same way the library finds the mouse inside the window: the GUI inset is
    -- taken off the mouse position first)
    local function targetAt(targets, exceptPage)
        local mp = UserInputService:GetMouseLocation() - Vector2.new(0, Nav.guiInset and Nav.guiInset() or 0)
        for _, t in ipairs(targets) do
            local b = t.button
            if t.page ~= exceptPage and b.Parent and shown(b) then
                local p, s = b.AbsolutePosition, b.AbsoluteSize
                if mp.X >= p.X and mp.X <= p.X + s.X and mp.Y >= p.Y and mp.Y <= p.Y + s.Y then return t end
            end
        end
    end

    -- puts the function at the end of another tab; the History entry moves it back
    local function moveRow(entry, target)
        local row, from = entry.row, entry.page
        local oldOrder = row.LayoutOrder
        normalize(from); normalize(target.page)
        local last = 0
        for _, c in ipairs(target.page:GetChildren()) do
            if c:IsA("GuiObject") then last = math.max(last, c.LayoutOrder) end
        end
        local function put(toPage, order)
            row.LayoutOrder = order; row.Parent = toPage; entry.page = toPage
        end
        put(target.page, last + 1)
        AddLog('Moved "' .. nameOf(row) .. '" to ' .. target.name, COLORS.accent)
        pcall(function()
            Dyser:AddHistory("↔ " .. nameOf(row) .. " → " .. target.name, COLORS.text, function() put(from, oldOrder) end)
        end)
    end

    -- entry = { row, page }: drag the function up or down inside its group, or onto a tab button to move it to that tab
    local function startDrag(entry)
        if busy then return end
        local row = entry.row
        local start = UserInputService:GetMouseLocation()
        local scale = math.max(uiScale.Scale, 0.01)
        -- only DIFFERENCES between positions are used below, so the menu's mixed coordinate spaces do not matter
        local startCenterY = row.AbsolutePosition.Y + row.AbsoluteSize.Y / 2
        local startLocal = (row.AbsolutePosition - window.AbsolutePosition) / scale
        local oldTransparency = row.BackgroundTransparency
        local conn, ghost, ghostText, moved, targets, dropTarget, mark, markTarget
        local hovered, hoverConns = nil, {}   -- the tab button the mouse is over, as the buttons themselves report it

        local function setMark(t)   -- outline the tab the function would land on
            if t == markTarget then return end
            if mark then mark:Destroy(); mark = nil end
            markTarget = t
            if t then
                mark = Instance.new("UIStroke"); mark.Name = "DyserDropMark"; mark.Color = COLORS.accent; mark.Thickness = 2
                mark.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; mark.Parent = t.button
            end
            if ghostText then ghostText.Text = t and (nameOf(row) .. "  →  " .. t.name) or nameOf(row) end
        end

        local function finish()
            setMark(nil)
            for _, c in ipairs(hoverConns) do c:Disconnect() end
            hoverConns = {}
            if conn then conn:Disconnect(); conn = nil end
            if ghost then ghost:Destroy(); ghost = nil end
            if moved then row.BackgroundTransparency = oldTransparency end
            busy = false
        end

        local function step()
            if not row.Parent or not window.Parent or Nav.movingEnabled == false then finish(); return end
            if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
                if moved and dropTarget then pcall(moveRow, entry, dropTarget) end   -- released over a tab: move it there
                finish(); return
            end
            local delta = UserInputService:GetMouseLocation() - start
            if not moved then
                if delta.Magnitude < THRESHOLD then return end
                moved, busy = true, true
                targets = collectTargets()
                for _, tg in ipairs(targets) do
                    table.insert(hoverConns, tg.button.MouseEnter:Connect(function() hovered = tg end))
                    table.insert(hoverConns, tg.button.MouseLeave:Connect(function() if hovered == tg then hovered = nil end end))
                end
                -- floating label that follows the mouse (a plain frame: copying the real row would copy its widgets)
                ghost = Instance.new("Frame")
                ghost.Size = UDim2.fromOffset(row.AbsoluteSize.X / scale, row.AbsoluteSize.Y / scale)
                ghost.BackgroundColor3 = Color3.fromRGB(18, 18, 22); ghost.BackgroundTransparency = 0.05
                ghost.BorderSizePixel = 0; ghost.Active = false; ghost.ZIndex = 300
                corner(ghost, 4); stroke(ghost, COLORS.accent, 1.5, 0.1)
                ghostText = label(ghost, "TextLabel", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), Text = nameOf(row),
                    TextSize = RS.f(12), Font = FONTS.bold, TextColor3 = COLORS.accent, TextTruncate = Enum.TextTruncate.AtEnd })
                ghost.Parent = window
                row.BackgroundTransparency = 0.7   -- the real row is dimmed: it marks where the function will land
            end
            ghost.Position = UDim2.fromOffset(startLocal.X + delta.X / scale, startLocal.Y + delta.Y / scale)

            dropTarget = (hovered and hovered.page ~= entry.page and shown(hovered.button)) and hovered or targetAt(targets, entry.page)
            setMark(dropTarget)
            if dropTarget then return end   -- over a tab: no reordering, the function will move there

            -- the function takes the slot under the floating label, but only inside its own group of movable rows
            local page = entry.page
            normalize(page)
            local ordered = orderedChildren(page)
            local idx = table.find(ordered, row)
            if not idx then return end
            local s, e = idx, idx
            while s > 1 and ordered[s - 1]:GetAttribute("DyserRow") and ordered[s - 1].Visible do s = s - 1 end
            while e < #ordered and ordered[e + 1]:GetAttribute("DyserRow") and ordered[e + 1].Visible do e = e + 1 end
            local center = startCenterY + delta.Y
            local target = s
            for i = s, e do
                local r = ordered[i]
                if r ~= row and (r.AbsolutePosition.Y + r.AbsoluteSize.Y / 2) < center then target = target + 1 end
            end
            if target ~= idx then
                table.remove(ordered, idx)
                table.insert(ordered, target, row)
                for i = s, e do ordered[i].LayoutOrder = i end
            end
        end

        conn = gconnect(RunService.RenderStepped, function()
            local ok, err = pcall(step)
            if not ok then warn("[Dyser] function drag stopped: " .. tostring(err)); finish() end
        end)
    end

    local function shiftDown() return UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) end

    local function hideCovers()
        for c in pairs(covers) do c:Destroy() end
        covers = {}
    end
    Nav.hideMoveCovers = hideCovers
    local function showCovers()
        if next(covers) or Nav.movingEnabled == false then return end
        for _, m in ipairs(movable) do
            local row = m.row
            if row.Parent then
                -- a transparent button over the function: it takes the press, so the slider / box / button under it is not touched
                local c = Instance.new("TextButton")
                c.Name = "DyserMoveCover"; c.Size = UDim2.new(1, 0, 1, 0); c.Text = ""
                c.BackgroundColor3 = COLORS.accent; c.BackgroundTransparency = 0.9; c.BorderSizePixel = 0
                c.AutoButtonColor = false; c.ZIndex = 50
                corner(c, 4)
                c.MouseEnter:Connect(function() c.BackgroundTransparency = 0.75 end)
                c.MouseLeave:Connect(function() c.BackgroundTransparency = 0.9 end)
                c.InputBegan:Connect(function(input)
                    if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
                    if not shiftDown() or Nav.movingEnabled == false then hideCovers(); return end   -- Shift was released without us noticing
                    startDrag(m)
                end)
                c.Parent = row
                covers[c] = true
            end
        end
    end
    gconnect(UserInputService.InputBegan, function(input)
        if input.KeyCode == Enum.KeyCode.LeftShift and screenGui.Enabled then showCovers() end
    end)
    gconnect(UserInputService.InputEnded, function(input)
        if input.KeyCode == Enum.KeyCode.LeftShift then hideCovers() end
    end)

    local function attachRow(row, page)
        if row:GetAttribute("DyserRow") then return end
        row:SetAttribute("DyserRow", true)
        table.insert(movable, { row = row, page = page })
    end
    Nav.makeRowMovable = attachRow
    Nav.setRowPage = function(row, page)   -- a function was moved by other code (the Trash tab): tell the drag code where it is
        for _, m in ipairs(movable) do if m.row == row then m.page = page end end
    end

    local function scanRows()   -- also called by Nav.refresh() after tabs were created later
        -- every function page ("<name>Page"): the right-hand tabs and the pages of your side tabs. Info and History are not lists of functions.
        for _, d in ipairs(window:GetDescendants()) do
            if d:IsA("ScrollingFrame") and d.Name:sub(-4) == "Page" and d.Name ~= "InfoPage" and d.Name ~= "HistoryPage" then
                for _, c in ipairs(d:GetChildren()) do
                    if c:IsA("Frame") and c.Active then attachRow(c, d) end
                end
            end
        end
    end
    Nav.scanRows = scanRows
    scanRows()
end)

-- ── 6. Hints ───────────────────────────────────────────────────────────
-- Rest the mouse on a tab or a function for a moment to see what it does. To add or change a hint, edit HINTS below
-- (the key is the name shown in the menu) or call Nav.setHint("Name", "text"). Nav.applyHints() attaches hints to
-- anything that was created after this point.
safe("Hints", function()
    local HINTS = {
        -- tabs
        ["Info"] = "Information about you, your character, this game and server, and your device.",
        ["Trash"] = "A place for functions and tabs you do not like: pick them from the lists in this tab, or drag them onto it (functions with Left Shift held).",
        ["Settings"] = "Menu hotkey, size, window behavior, rejoin, server hop, stats window, hints, moving functions and sound.",
        ["History"] = "Everything you changed in the menu. Press Revert next to an entry to undo it.",
        ["Themes"] = "Colors, transparency, rainbow and text sizes of the menu.",
        ["Cursor"] = "Settings of the custom cursor that is shown over the menu.",

        -- Themes
        ["Bubble Theme"] = "Turns on the decorative bubbles on buttons and tabs.",
        ["Solid Theme"] = "Turns the bubbles off for a flat, solid look.",
        ["Accent Color (Buttons, etc.)"] = "The main color of the menu: buttons, tabs, borders and effects.",
        ["Text Color (Global)"] = "Color of most of the text in the menu.",
        ["Window Background"] = "Background color of the menu window.",
        ["Panel Color"] = "Color of the side panel.",
        ["Panel2 Color"] = "Color of the top bar and other secondary panels.",
        ["Scrollbar Color"] = "Color of the scrollbars.",
        ["Rainbow Accent (title, buttons, etc.)"] = "Makes the main menu color cycle through all colors.",
        ["Rainbow Speed"] = "How fast the rainbow colors change.",
        ["Cursor Rainbow Speed"] = "How fast the rainbow colors of the cursor change.",
        ["Window BG"] = "Transparency of the window background (right = more see-through).",
        ["TopBar"] = "Transparency of the top bar.",
        ["Side Panel"] = "Transparency of the side panel.",
        ["Top Tabs Size"] = "Text size of the top tabs.",
        ["Side Tabs Size"] = "Text size of the side tabs.",
        ["Copy / Save Buttons Size"] = "Text size of copy / save buttons.",
        ["Regular Buttons Size"] = "Text size of regular buttons.",
        ["Slider Text Size"] = "Text size of slider names and values.",
        ["Input Fields Size"] = "Text size of text boxes.",
        ["Palette Text Size"] = "Text size inside color pickers.",
        ["Other Text Size"] = "Text size of all other labels.",

        -- Settings
        ["Open / Close Menu"] = "Click the button, then press the key that should open and close the menu. Escape or Backspace clears it.",
        ["Size"] = "Makes the whole menu bigger or smaller, on top of the automatic scale for your screen.",
        ["Allow Off-Screen Drag"] = "On: the menu can be dragged partly outside the screen. Off: it always stays fully inside.",
        ["Rejoin"] = "Rejoins this game: the same server if other players are in it, otherwise a fresh server.",
        ["Stats Window"] = "Shows FPS, ping, time and session time in the top-left corner.",
        ["Hop To"] = "Which free server Server Hop picks: a random one, the emptiest or the fullest.",
        ["Server Hop"] = "Leaves this server and joins another public server of this game that is not full.",
        ["Move Functions"] = "On: hold Left Shift and drag a function to move it, or drop it on a tab. Off: nothing can be moved.",
        ["Language"] = "Language of all the texts of the menu.",
        ["Console Output (F9)"] = "Show console messages: errors and notes of the menu are printed to the F9 console. Off = the console stays quiet.",
        ["Show Hints"] = "On: resting the mouse on a tab or function shows what it does. Off: all hints are hidden.",
        ["Sound Enabled"] = "Turns the menu sounds on or off.",
        ["Volume"] = "Volume of the menu sounds.",

        -- Cursor
        ["Enable Cursor"] = "Shows the custom cursor while the mouse is over the menu.",
        ["Cursor Style"] = "Choose one of the distinct cursor designs.",
        ["Spin"] = "Turns cursor rotation on or off.",
        ["Spin Direction"] = "Choose clockwise, counter-clockwise, or opposite rotation for alternating parts.",
        ["Spin Speed"] = "Controls rotation speed.",
        ["Rainbow"] = "Cycles the cursor through colors.",
        ["Rainbow Speed"] = "Controls how quickly the cursor changes color.",
        ["Cursor Color"] = "Sets the cursor color when Rainbow is off.",
    }
    local done = setmetatable({}, { __mode = "k" })   -- elements that already have a hint
    local function hint(inst, name)
        local text = name and HINTS[name]
        if text and inst and not done[inst] then done[inst] = true; addTT(inst, text) end
    end
    local function firstText(inst)
        local l = inst:FindFirstChild("Label")
        if l and l:IsA("TextLabel") and l.Text ~= "" then return Nav.textOf(l) end
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text ~= "" then return Nav.textOf(d) end
        end
    end

    local function apply()
        for _, e in ipairs(Nav.topTabBtns) do hint(e.button, e.name) end
        for _, e in ipairs(Nav.rightTabBtns) do hint(e.button, e.name) end
        local window = screenGui:FindFirstChild("MenuWindow")
        if not window then return end
        -- side tabs made with AddSideTab: one panel per top tab ("<top tab>_SidePanel")
        local body = window:FindFirstChild("Body")
        if body then
            for _, panel in ipairs(body:GetChildren()) do
                if panel:IsA("ScrollingFrame") and panel.Name:sub(-10) == "_SidePanel" then
                    for _, b in ipairs(panel:GetChildren()) do
                        if b:IsA("TextButton") then hint(b, firstText(b)) end
                    end
                end
            end
        end
        -- functions: the rows of every function page
        for _, d in ipairs(window:GetDescendants()) do
            if d:IsA("ScrollingFrame") and d.Name:sub(-4) == "Page" and d.Name ~= "InfoPage" and d.Name ~= "HistoryPage" then
                for _, c in ipairs(d:GetChildren()) do
                    if c:IsA("Frame") then hint(c, firstText(c)) end
                end
            end
        end
    end
    Nav.setHint = function(name, text) HINTS[name] = text end
    Nav.getHint = function(name) local h = HINTS[name]; return h and (Nav.tr and Nav.tr(h) or h) or nil end   -- used by the search
    Nav.applyHints = apply
    apply()
end)


-- ── 7. Search ──────────────────────────────────────────────────────────
-- The search box of the menu (the first module has none; its frame is made here). The list of searchable things is built from what is in the menu AT THE
-- MOMENT YOU SEARCH, so a function you moved to another tab is found in its new place. It finds functions, sections, tabs
-- and the lines of the Info tab, and understands:
--   * several words, in any order ("visual jump"): every word has to match something (the name, the text next to it, the
--     hint, or the tab it is on)
--   * the beginning of a word ("rej" finds Rejoin), a part of a word, and a small typo ("sever hop")
-- Results are sorted by how well they match. Click a result (or press Enter for the first one, Up / Down to choose,
-- Escape to clear): the menu opens the right tab, scrolls to the function and makes it flash.
-- Opening tabs is done here, by repeating what the first module does when a tab button is clicked (right, top and side
-- tabs); the real buttons are pressed with the executor's firesignal / getconnections only if that fails.
safe("Search", function()
    local window = screenGui:FindFirstChild("MenuWindow")
    if not window then return end
    local RunService = game:GetService("RunService")
    local MAX_RESULTS = 8

    -- the frame of the box goes under the tab bar of the right-hand panel (the first module leaves that strip free)
    local frame
    local rightPane = window:FindFirstChild("RightPane", true)
    local rightTop
    for _, c in ipairs(rightPane and rightPane:GetChildren() or {}) do
        if c:IsA("Frame") and c:FindFirstChildWhichIsA("ScrollingFrame") then rightTop = c; break end
    end
    if not rightTop then warn("[Dyser] Search: the right-hand panel was not found."); return end
    -- an older first module may still have its own box there: it is hidden and replaced by this one
    for _, d in ipairs(rightTop:GetDescendants()) do
        if d:IsA("TextBox") and d.PlaceholderText == "Search elements..." then
            frame = d.Parent
            d.Visible = false
            for _, c in ipairs(frame:GetChildren()) do
                if c:IsA("TextButton") then c.Visible = false end
            end
            break
        end
    end
    if not frame then
        frame = Instance.new("Frame", rightTop)
        frame.Position = UDim2.fromOffset(5, 29); frame.Size = UDim2.new(1, -10, 0, 22)
        frame.BackgroundColor3 = Color3.fromRGB(8, 8, 9); frame.BorderSizePixel = 0
        corner(frame, 4); stroke(frame, COLORS.lineLight, 1, 0.15)
        label(frame, "TextLabel", { Size = UDim2.fromOffset(22, 22), Text = "🔍", TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Center, Category = "Labels" })
    end

    -- ---------- text helpers ----------
    local function norm(s) return (tostring(s):lower():gsub("%p", " ")) end
    local function tokens(s)
        local t = {}
        for w in norm(s):gmatch("%S+") do t[#t + 1] = w end
        return t
    end
    local function lev(a, b)   -- the number of single-letter edits between two words
        local la, lb = #a, #b
        if math.abs(la - lb) > 2 then return 3 end
        local prev = {}
        for j = 0, lb do prev[j] = j end
        for i = 1, la do
            local cur = { [0] = i }
            for j = 1, lb do
                local cost = (a:byte(i) == b:byte(j)) and 0 or 1
                cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
            end
            prev = cur
        end
        return prev[lb]
    end
    local function wordScore(q, list, fuzzy)   -- how well one typed word matches the best word of a list
        local best = 0
        for _, t in ipairs(list) do
            local s = 0
            if t == q then s = 100
            elseif t:sub(1, #q) == q then s = 80
            elseif #q >= 2 and t:find(q, 1, true) then s = 50
            elseif fuzzy and #q >= 4 and lev(q, t) <= 1 then s = 40
            elseif fuzzy and #q >= 4 and #t > #q and lev(q, t:sub(1, #q)) <= 1 then s = 30 end
            if s > best then best = s end
        end
        return best
    end

    local function nameOf(row)
        local l = row:FindFirstChild("Label")
        if l and l:IsA("TextLabel") and l.Text ~= "" then return l.Text end
        for _, d in ipairs(row:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text ~= "" then return d.Text end
        end
    end

    -- ---------- the index: everything that is in the menu right now ----------
    local function buildIndex()
        local list = {}
        local function add(e)
            e.nameN = norm(e.name)
            e.nameT = tokens(e.name)
            e.extraT = tokens(e.extra or "")
            e.locT = tokens(e.loc)
            e.hintT = tokens((Nav.getHint and Nav.getHint(Nav.en(e.name))) or "")
            list[#list + 1] = e
        end
        local function topButton(name)
            for _, e in ipairs(Nav.topTabBtns) do if e.name == name then return e.button end end
        end
        local function sideButton(top, sideName)
            local panel = window:FindFirstChild(top .. "_SidePanel", true)
            for _, b in ipairs(panel and panel:GetChildren() or {}) do
                local t = b:IsA("TextButton") and b:FindFirstChildWhichIsA("TextLabel")
                if t and Nav.textOf(t) == sideName then return b end
            end
        end
        local function rightButton(name)
            for _, e in ipairs(Nav.rightTabBtns) do if e.name == name then return e.button end end
        end

        -- tabs
        for _, e in ipairs(Nav.topTabBtns) do
            if e.button.Visible then add({ name = e.name, loc = "Top tab", kind = "tab", dest = { kind = "top", button = e.button, name = e.name } }) end
        end
        for _, e in ipairs(Nav.rightTabBtns) do
            add({ name = e.name, loc = "Right tab", kind = "tab", dest = { kind = "right", button = e.button, name = e.name } })
        end
        for _, d in ipairs(window:GetDescendants()) do
            if d:IsA("ScrollingFrame") and d.Name:sub(-10) == "_SidePanel" then
                local top = d.Name:sub(1, -11)
                for _, b in ipairs(d:GetChildren()) do
                    local t = b:IsA("TextButton") and b:FindFirstChildWhichIsA("TextLabel")
                    if t and b.Visible then add({ name = t.Text, loc = top, kind = "tab", dest = { kind = "side", top = topButton(top), side = b, topName = top, sideName = Nav.textOf(t) } }) end
                end
            end
        end

        -- functions, sections and info lines of every page
        for _, page in ipairs(window:GetDescendants()) do
            if page:IsA("ScrollingFrame") and page.Name:sub(-4) == "Page" and page.Name ~= "HistoryPage" then
                local loc, dest
                if page.Parent and page.Parent.Name:sub(-9) == "_LeftPane" then
                    local top, side = page.Parent.Name:sub(1, -10), page.Name:sub(1, -5)
                    loc = top .. " ▸ " .. side
                    dest = { kind = "side", top = topButton(top), side = sideButton(top, side), topName = top, sideName = side }
                elseif Nav.subPages and Nav.subPages[page] then
                    local info = Nav.subPages[page]
                    loc = info.tab .. " ▸ " .. info.title
                    dest = { kind = "right", button = rightButton(info.tab), name = info.tab, sub = info }
                    add({ name = info.title, loc = info.tab, kind = "tab", dest = dest })
                elseif page.Parent and page.Parent.Name == "RightPane" then
                    local name = page.Name:sub(1, -5)
                    loc = name
                    dest = { kind = "right", button = rightButton(name), name = name }
                end
                if loc and dest then
                    local isInfo = page.Name == "InfoPage"
                    for _, row in ipairs(page:GetChildren()) do
                        local name = row:IsA("Frame") and nameOf(row)
                        if name then
                            local extra = {}
                            for _, d in ipairs(row:GetDescendants()) do
                                if d:IsA("TextLabel") and d.Text ~= "" and d.Text ~= name and d.AnchorPoint.X ~= 1
                                    and not tonumber(d.Text) and #extra < 5 then
                                    extra[#extra + 1] = d.Text
                                end
                            end
                            add({ name = name, extra = table.concat(extra, " "), loc = loc,
                                kind = isInfo and "info" or (row.Active and "function" or "section"),
                                row = row, page = page, dest = dest })
                        end
                    end
                end
            end
        end
        return list
    end

    local cache, cacheTime = nil, 0
    local function index()
        if not cache or os.clock() - cacheTime > 1 then cache, cacheTime = buildIndex(), os.clock() end
        return cache
    end

    local function search(query)
        local q = norm(query):match("^%s*(.-)%s*$")
        local words = tokens(q)
        if #words == 0 then return {} end
        local found = {}
        for _, e in ipairs(index()) do
            local total = 0
            for _, w in ipairs(words) do
                local s = math.max(3 * wordScore(w, e.nameT, true), 2 * wordScore(w, e.extraT, true),
                    1.5 * wordScore(w, e.locT, true), 1 * wordScore(w, e.hintT, false))
                if s == 0 then total = 0; break end
                total = total + s
            end
            if total > 0 then
                if e.nameN:match("^%s*(.-)%s*$") == q then total = total + 300
                elseif e.nameN:sub(1, #q) == q then total = total + 120 end
                if e.kind == "function" then total = total + 5 end
                found[#found + 1] = { e = e, score = total }
            end
        end
        table.sort(found, function(a, b)
            if a.score ~= b.score then return a.score > b.score end
            return a.e.name < b.e.name
        end)
        local out = {}
        for i = 1, math.min(#found, MAX_RESULTS) do out[i] = found[i].e end
        return out, #found
    end

    -- ---------- going to a result ----------
    local function press(btn)   -- presses a real button of the menu, so the library does all the switching itself
        if not btn then return false end
        if typeof(firesignal) == "function" and pcall(firesignal, btn.MouseButton1Click) then return true end
        if typeof(getconnections) == "function" then
            local ok = pcall(function()
                for _, c in ipairs(getconnections(btn.MouseButton1Click)) do c:Fire() end
            end)
            if ok then return true end
        end
        return false
    end

    local function flash(row)
        local f = Instance.new("Frame")
        f.Name = "DyserFlash"; f.Size = UDim2.new(1, 0, 1, 0); f.BorderSizePixel = 0; f.Active = false; f.ZIndex = 80
        f.BackgroundColor3 = COLORS.accent; f.BackgroundTransparency = 0.5
        corner(f, 4)
        local outline = stroke(f, COLORS.accent, 2, 0)
        f.Parent = row
        local info = TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        TweenService:Create(f, info, { BackgroundTransparency = 1 }):Play()
        local t = TweenService:Create(outline, info, { Transparency = 1 })
        t.Completed:Connect(function() f:Destroy() end)
        t:Play()
    end

    local function reveal(e)   -- show the row (open its section if it is closed) and scroll the page to it
        local row, page = e.row, e.page
        if not row.Visible then
            local ordered = {}
            for i, c in ipairs(page:GetChildren()) do
                if c:IsA("GuiObject") then ordered[#ordered + 1] = { obj = c, idx = i } end
            end
            table.sort(ordered, function(a, b)
                if a.obj.LayoutOrder ~= b.obj.LayoutOrder then return a.obj.LayoutOrder < b.obj.LayoutOrder end
                return a.idx < b.idx
            end)
            local at
            for i, o in ipairs(ordered) do if o.obj == row then at = i; break end end
            for i = (at or 1) - 1, 1, -1 do   -- the closest section header above it: open it if it is collapsed
                local header = ordered[i].obj
                if header:GetAttribute("DyserSection") then
                    if Nav.expandSection then Nav.expandSection(header, true) end
                    break
                end
                local arrow = header:IsA("Frame") and header:FindFirstChildWhichIsA("TextButton")
                if arrow and (arrow.Text == "^" or arrow.Text == ">") then   -- a section of an older setup: its own arrow
                    if arrow.Text == ">" then press(arrow) end
                    break
                end
            end
            row.Visible = true
        end
        local scale = math.max(uiScale.Scale, 0.01)
        local y = (row.AbsolutePosition.Y - page.AbsolutePosition.Y) / scale + page.CanvasPosition.Y
        page.CanvasPosition = Vector2.new(0, math.max(0, y - 40))
    end

    -- Opening a tab: the same steps the first module runs when you click the tab button (its own functions are private, so
    -- the steps are repeated here using the menu's parts and the shared Nav table).
    local function selectRightTab(name)
        local target
        for _, e in ipairs(Nav.rightTabBtns) do if e.name == name then target = e end end
        local page = target and Nav.rightTabPgs[name]
        if not page then return false end
        for _, e in ipairs(Nav.rightTabBtns) do
            e.button.BackgroundColor3 = Color3.fromRGB(8, 8, 9)
            if e.label then e.label.TextColor3 = COLORS.text end
        end
        Nav.selectedRight = target.button
        target.button.BackgroundColor3 = COLORS.accent
        if target.label then target.label.TextColor3 = COLORS.white end
        for _, p in pairs(Nav.rightTabPgs) do p.Visible = false end
        page.Visible = true
        return true
    end

    local function selectTopTab(name)
        local target
        for _, e in ipairs(Nav.topTabBtns) do if e.name == name then target = e end end
        local panel = window:FindFirstChild(name .. "_SidePanel", true)
        local pane = window:FindFirstChild(name .. "_LeftPane", true)
        if not (target and panel and pane) then return false end
        -- hide the library's own panels and the panels of every other top tab, show this one's
        local own = window:FindFirstChild("Side", true); if own then own.Visible = false end
        local ownPane = window:FindFirstChild("LeftPane", true); if ownPane then ownPane.Visible = false end
        for _, d in ipairs(window:GetDescendants()) do
            if d:IsA("GuiObject") and (d.Name:sub(-10) == "_SidePanel" or d.Name:sub(-9) == "_LeftPane") then d.Visible = false end
        end
        panel.Visible = true; pane.Visible = true
        for _, e in ipairs(Nav.topTabBtns) do
            e.button.BackgroundColor3 = Color3.fromRGB(8, 8, 9)
            if e.label then e.label.TextColor3 = COLORS.text end
        end
        Nav.selectedTop = target.button
        target.button.BackgroundColor3 = COLORS.accent
        if target.label then target.label.TextColor3 = COLORS.white end
        if Nav.sideBottomBtn then Nav.sideBottomBtn.Visible = false end
        return true
    end

    local hooked = setmetatable({}, { __mode = "k" })
    local function selectSideTab(topName, sideName)
        if not selectTopTab(topName) then return false end
        local panel = window:FindFirstChild(topName .. "_SidePanel", true)
        local pane = window:FindFirstChild(topName .. "_LeftPane", true)
        local chosen
        for _, b in ipairs(panel:GetChildren()) do
            local t = b:IsA("TextButton") and b:FindFirstChildWhichIsA("TextLabel")
            local page = t and pane:FindFirstChild(Nav.textOf(t) .. "Page")
            if page then
                local strokes = {}   -- the button has two outlines: the plain one, then the accent one for the selected state
                for _, c in ipairs(b:GetChildren()) do if c:IsA("UIStroke") then strokes[#strokes + 1] = c end end
                local active = strokes[2]
                if Nav.textOf(t) == sideName then
                    chosen = { button = b, page = page, label = t }
                    TweenService:Create(b, TweenInfo.new(.15), { BackgroundColor3 = COLORS.accent }):Play()
                    if active then TweenService:Create(active, TweenInfo.new(.15), { Transparency = 0 }):Play() end
                else
                    TweenService:Create(b, TweenInfo.new(.15), { BackgroundColor3 = Color3.fromRGB(17, 17, 18) }):Play()
                    if active then TweenService:Create(active, TweenInfo.new(.15), { Transparency = 1 }):Play() end
                    page.Visible = false
                end
            end
        end
        if not chosen then return false end
        chosen.page.Visible = true
        -- the library repaints a button dark when the mouse leaves it unless it knows the button is selected; it does not
        -- know about this selection, so the selected look is put back a moment later
        if not hooked[chosen.button] then
            hooked[chosen.button] = true
            chosen.button.MouseLeave:Connect(function()
                task.delay(0.2, function()
                    if chosen.page.Visible and chosen.button.Parent then
                        chosen.button.BackgroundColor3 = COLORS.accent
                        chosen.label.TextColor3 = COLORS.white
                    end
                end)
            end)
        end
        return true
    end

    Nav.selectTopTab = selectTopTab     -- used by the Trash tab to open another tab when the open one is put away
    Nav.selectSideTab = selectSideTab
    Nav.selectRightTab = selectRightTab

    local function goTo(e)
        task.spawn(function()
            local d, ok = e.dest, false
            if d.kind == "side" then ok = selectSideTab(d.topName, d.sideName)
            elseif d.kind == "top" then ok = selectTopTab(d.name)
            else ok = selectRightTab(d.name) end
            if ok then playsfx("click") end
            if not ok then   -- last resort: press the real buttons (needs the executor's firesignal / getconnections)
                if d.kind == "side" then
                    ok = true
                    if Nav.selectedTop ~= d.top then ok = press(d.top) end
                    ok = press(d.side) and ok
                else
                    ok = press(d.button)
                end
            end
            if ok and d.sub then d.sub.select() end
            if not ok then
                AddLog('"' .. e.name .. '" is in ' .. e.loc .. " - open that tab to see it", COLORS.accent)
                return
            end
            if e.row then
                RunService.RenderStepped:Wait(); RunService.RenderStepped:Wait()   -- let the page lay itself out
                pcall(reveal, e)
                flash(e.row)
            end
        end)
    end

    -- ---------- the box and the list of results ----------
    local box = label(frame, "TextBox", { Size = UDim2.new(1, -46, 1, 0), Position = UDim2.fromOffset(22, 0),
        Text = "", TextSize = 12, Font = Enum.Font.Code, ClearTextOnFocus = false, Category = "Inputs" })
    box.PlaceholderText = "Search anything..."; box.PlaceholderColor3 = COLORS.muted
    bindCursorHover(box)
    local clear = label(frame, "TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -3, 0.5, 0),
        Size = UDim2.fromOffset(20, 18), BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(20, 20, 22),
        Text = "X", TextSize = 11, TextColor3 = COLORS.muted, Font = FONTS.bold, AutoButtonColor = false, Category = "Buttons" })
    corner(clear, 3); stroke(clear, COLORS.line, 1, 0.2); bindCursorHover(clear)
    clear.Visible = false

    local panel = Instance.new("Frame")
    panel.Name = "DyserSearchResults"; panel.Visible = false; panel.ZIndex = 200; panel.Active = true
    panel.AutomaticSize = Enum.AutomaticSize.Y; panel.Size = UDim2.fromOffset(200, 0)
    panel.BackgroundColor3 = Color3.fromRGB(10, 10, 13); panel.BorderSizePixel = 0
    corner(panel, 4); Track.Stroke(stroke(panel, COLORS.accent, 1, 0.3))
    local list = Instance.new("UIListLayout", panel); list.SortOrder = Enum.SortOrder.LayoutOrder
    local panelPad = Instance.new("UIPadding", panel)
    panelPad.PaddingTop = UDim.new(0, 3); panelPad.PaddingBottom = UDim.new(0, 3)
    panel.Parent = window

    local results, selected, overPanel, lastTotal = {}, 1, false, 0
    panel.MouseEnter:Connect(function() overPanel = true end)
    panel.MouseLeave:Connect(function() overPanel = false end)

    local function closeResults() panel.Visible = false; overPanel = false end

    local function place()
        local scale = math.max(uiScale.Scale, 0.01)
        local p = (frame.AbsolutePosition - window.AbsolutePosition) / scale
        local s = frame.AbsoluteSize / scale
        panel.Position = UDim2.fromOffset(p.X, p.Y + s.Y + 3)
        panel.Size = UDim2.fromOffset(s.X, 0)
    end

    local function render(total)
        for _, c in ipairs(panel:GetChildren()) do
            if c:IsA("GuiObject") then c:Destroy() end
        end
        if box.Text:match("^%s*$") then closeResults(); return end
        place(); panel.Visible = true
        if #results == 0 then
            local none = Instance.new("TextLabel", panel)
            none.Size = UDim2.new(1, 0, 0, 26); none.BackgroundTransparency = 1; none.ZIndex = 201
            none.Text = "  Nothing found"; none.TextColor3 = COLORS.muted; none.Font = Enum.Font.Code; none.TextSize = 12
            none.TextXAlignment = Enum.TextXAlignment.Left
            return
        end
        for i, e in ipairs(results) do
            local b = Instance.new("TextButton", panel)
            b.LayoutOrder = i; b.Size = UDim2.new(1, 0, 0, 26); b.BorderSizePixel = 0; b.Text = ""; b.AutoButtonColor = false
            b.BackgroundColor3 = COLORS.accent; b.BackgroundTransparency = (i == selected) and 0.75 or 1; b.ZIndex = 201
            local n = Instance.new("TextLabel", b)
            n.Position = UDim2.fromOffset(8, 0); n.Size = UDim2.new(0.55, -8, 1, 0); n.BackgroundTransparency = 1; n.ZIndex = 202
            n.Text = e.name; n.TextColor3 = COLORS.text; n.Font = FONTS.bold; n.TextSize = 12
            n.TextXAlignment = Enum.TextXAlignment.Left; n.TextTruncate = Enum.TextTruncate.AtEnd
            local w = Instance.new("TextLabel", b)
            w.AnchorPoint = Vector2.new(1, 0); w.Position = UDim2.new(1, -8, 0, 0); w.Size = UDim2.new(0.45, -8, 1, 0)
            w.BackgroundTransparency = 1; w.ZIndex = 202
            w.Text = e.loc .. "  ·  " .. e.kind; w.TextColor3 = COLORS.muted; w.Font = Enum.Font.Code; w.TextSize = 10
            w.TextXAlignment = Enum.TextXAlignment.Right; w.TextTruncate = Enum.TextTruncate.AtEnd
            b.MouseEnter:Connect(function() selected = i; for j, s in ipairs(panel:GetChildren()) do
                if s:IsA("TextButton") then s.BackgroundTransparency = (s.LayoutOrder == i) and 0.75 or 1 end end end)
            b.MouseButton1Click:Connect(function()
                playsfx("click"); closeResults(); box:ReleaseFocus(); goTo(e)
            end)
        end
        if total and total > #results then
            local more = Instance.new("TextLabel", panel)
            more.LayoutOrder = 99; more.Size = UDim2.new(1, 0, 0, 18); more.BackgroundTransparency = 1; more.ZIndex = 201
            more.Text = string.format("  + %d more - type more to narrow it down", total - #results)
            more.TextColor3 = COLORS.muted; more.Font = Enum.Font.Code; more.TextSize = 10
            more.TextXAlignment = Enum.TextXAlignment.Left
        end
    end

    local function refresh()
        clear.Visible = box.Text ~= ""
        local total
        results, total = search(box.Text)
        lastTotal = total or 0
        selected = 1
        render(lastTotal)
    end
    box:GetPropertyChangedSignal("Text"):Connect(refresh)
    box.Focused:Connect(function() cache = nil; if box.Text ~= "" then refresh() end end)   -- rebuild the index: the menu may have changed
    box.FocusLost:Connect(function(enter)
        if enter and results[selected] then
            playsfx("click"); local e = results[selected]; closeResults(); goTo(e)
            return
        end
        task.delay(0.25, function()   -- a moment to let a click on a result go through
            if not box:IsFocused() and not overPanel then closeResults() end
        end)
    end)
    clear.MouseButton1Click:Connect(function() playsfx("click"); box.Text = ""; closeResults() end)

    gconnect(UserInputService.InputBegan, function(input)
        if not box:IsFocused() or not panel.Visible then return end
        if input.KeyCode == Enum.KeyCode.Down and #results > 0 then selected = math.min(#results, selected + 1); render(lastTotal)
        elseif input.KeyCode == Enum.KeyCode.Up and #results > 0 then selected = math.max(1, selected - 1); render(lastTotal)
        elseif input.KeyCode == Enum.KeyCode.Escape then box.Text = ""; box:ReleaseFocus() end
    end)
    screenGui:GetPropertyChangedSignal("Enabled"):Connect(function() if not screenGui.Enabled then closeResults() end end)
    window:GetPropertyChangedSignal("Visible"):Connect(function() if not window.Visible then closeResults() end end)
end)

-- ── 8. For the third module ────────────────────────────────────────────
-- Nav.refresh() makes tabs and functions that were created AFTER this file ran draggable / movable and gives them hints.
-- (Sliders, buttons, key binds, section arrows, dropdown arrows and the search follow new things by themselves.)
-- Also: Nav.setHint("Name", "text") adds a hint, Nav.buttonInfo["Button text"] = "what it does" adds the text left of a button,
-- Nav.settingsTab is the Settings tab (Nav.settingsTab:AddSection / AddToggle / ... adds controls to it).
Nav.refresh = function()
    if Nav.scanTabs then Nav.scanTabs() end
    if Nav.scanRows then Nav.scanRows() end
    if Nav.applyHints then Nav.applyHints() end
end
return { Dyser = Dyser, Window = Window, UI = UI, Nav = Nav, refresh = Nav.refresh }
