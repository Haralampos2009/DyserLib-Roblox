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
local BASE = "https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/refs/heads/main/Dyser_Modular_Package/First/"
local VERSIONS = {
    { name = "Moduls First D", url = BASE .. "First.lua" },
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

