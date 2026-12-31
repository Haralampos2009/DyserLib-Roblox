-- ===================== DYSER THIRD MODULE =====================
-- The base for the modules on top of it: the player window, the Screen tab (colors and FPS boosters), the config link
-- (Settings > Config Link) and the factory reset. This file loads the SECOND module (which loads the first one, the library,
-- and adds Info / Settings / History / Cursor / Trash, the search, the language and all the extras) and builds its parts on
-- top of it. The left / top tabs and the radar are in the FOURTH module, which loads THIS file and gives it a build function
-- (Third.start), so a factory reset rebuilds them too.
-- This file is hosted on GitHub (like the first and the second); run the FOURTH module.
-- The F9 console stays quiet. To see the messages of the menu: switch Settings > Console Output (F9) on, or run
-- getgenv().DyserVerbose = true before the script.

-- Nothing is written to the F9 console unless getgenv().DyserVerbose (or _G.DyserVerbose) is true.
local rawPrint, rawWarn = print, warn
local function verbose()
    if rawget(_G, "DyserVerbose") then return true end
    local ok, env = pcall(function() return getgenv and getgenv() end)
    return (ok and env and env.DyserVerbose) == true
end
local function print(...) if verbose() then rawPrint(...) end end
local function warn(...) if verbose() then rawWarn(...) end end

-- The link of the second module. The file name in the link is URL-encoded: "Moduls%20Two%20D.txt" is "Moduls Two D.txt".
local SECOND_URL = "https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/main/Second/Second.lua"

-- ── 1. Load the second module ──────────────────────────────────────────
-- Every step is checked on its own (the messages appear in the console when Console Output is on).
-- The text of the second module is kept, so the factory reset can start it again without downloading it.
local secondBody
local function startSecond()
    if type(loadstring) ~= "function" then
        warn("[Dyser] loadstring is not available here. Run this script in an executor, or enable LoadStringEnabled.")
        return nil
    end
    if not secondBody then
        local okGet, body = pcall(function() return game:HttpGet(SECOND_URL) end)
        if not okGet then
            warn("[Dyser] Download of the second module failed (link or connection): " .. tostring(body)); return nil
        end
        if type(body) ~= "string" or #body < 2000 then
            warn("[Dyser] The link of the second module did not return it. It returned: " .. tostring(body):sub(1, 150)); return nil
        end
        secondBody = body
    end
    local chunk, compileError = loadstring(secondBody)
    if not chunk then
        warn("[Dyser] The second module has an error and cannot start: " .. tostring(compileError)); return nil
    end
    local okRun, Second = pcall(chunk)
    if not okRun or type(Second) ~= "table" or not Second.Dyser or not Second.Window then
        warn("[Dyser] The second module did not start correctly: " .. tostring(Second)); return nil
    end
    print("[Dyser] Second module loaded (" .. #secondBody .. " bytes).")
    return Second
end

-- ── Factory reset: starts everything again (the button is in Settings > Factory Reset, built below) ──
local build            -- the function that builds all the tabs and windows (below)
local builders = {}    -- the build functions of the modules on top of this one (the fourth module): they run after every start of the menu
local currentContext   -- what those modules get: the library, the window, helper functions
local currentSecond
local activeCleanups = {}
local resetting = false
local function factoryReset()
    if resetting then return end
    resetting = true
    task.spawn(function()
        -- 1. everything that was changed in the game is undone (colors, light, FPS booster, radar, ...)
        for _, undo in ipairs(activeCleanups) do pcall(undo) end
        -- 2. the menu and every window of it are removed
        local UI = currentSecond and currentSecond.UI
        local roots = { game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui") }
        if UI and UI.screenGui then roots[#roots + 1] = UI.screenGui.Parent end
        for _, root in ipairs(roots) do
            for _, name in ipairs({ "DyserMenu", "DyserDock", "DyserStats", "DyserRadar", "DyserScreenTint", "DyserPlayerInfo" }) do
                local found = root:FindFirstChild(name)
                if found then pcall(function() found:Destroy() end) end
            end
        end
        if UI and UI.screenGui then pcall(function() UI.screenGui:Destroy() end) end
        local sounds = game:GetService("SoundService"):FindFirstChild("DyserMenuSounds")
        if sounds then pcall(function() sounds:Destroy() end) end
        _G.DyserVerbose = false   -- factory setting: the console stays quiet
        pcall(function() getgenv().DyserVerbose = false end)
        -- 3. start again: the second module (it loads the first one) and then the tabs
        local fresh = startSecond()
        if fresh then
            currentSecond = fresh
            build(fresh)
        end
        resetting = false
    end)
end

build = function(Second)
    -- listeners on the game's services disconnect themselves when the menu was started again (see the second module)
    local generation = rawget(_G, "DyserGeneration")
    local function gconnect(signal, fn)
        local connection
        connection = signal:Connect(function(...)
            if rawget(_G, "DyserGeneration") ~= generation then connection:Disconnect(); return end
            return fn(...)
        end)
        return connection
    end
    local cleanups = {}   -- what the factory reset has to undo
    activeCleanups = cleanups

    local Dyser, Window, Nav = Second.Dyser, Second.Window, Second.Nav

    -- ── Hints and button texts of the tabs below ───────────────────────────
    -- Hints appear when the mouse rests on a tab or function (they can be switched off in Settings > Hints). The key is the
    -- name shown in the menu. The text left of a button says what the button does.
    local HINTS = {}
    HINTS["Player Window"] = "Shows the player lookup window in the bottom-left corner. It is shown only while the menu is open and closes with it."
    HINTS["Screen Overlay"] = "Puts a colored film over your whole screen (not over the game itself). Pick the color below."
    HINTS["Overlay Color"] = "The color of the film over the screen. Use the palette: pick the color and make it lighter or darker."
    HINTS["Overlay Strength"] = "How strong the film is: 0 = invisible, 100 = almost solid."
    HINTS["Overlay Lighten"] = "Mixes white into the film color: 0 = the color you picked, 100 = white."
    HINTS["Color Correction"] = "Changes the colors of the game itself with the tint, brightness, contrast and saturation below."
    HINTS["Game Tint"] = "The color the whole game is tinted with. White = no tint. Use the palette to make it lighter or darker."
    HINTS["Game Brightness"] = "50 = normal. Higher makes the game lighter, lower makes it darker."
    HINTS["Game Contrast"] = "50 = normal. Higher = stronger difference between light and dark."
    HINTS["Game Saturation"] = "50 = normal. Higher = more vivid colors, 0 = black and white."
    HINTS["Fullbright"] = "Lights up the whole game, also dark places, and removes shadows and fog. Turn it off to get the old light back."
    HINTS["Ambient Color"] = "Replaces the color of the game's ambient light with the color below. Turn it off to get the old light back."
    HINTS["Ambient"] = "The color of the ambient light. Use the palette to make it lighter or darker."
    HINTS["FPS Booster (Light)"] = "A gentle boost: lowest graphics quality, no shadows, no blur / bloom / sun rays, no grass. Everything comes back when you turn it off."
    HINTS["FPS Booster (Hard)"] = "A strong boost: everything from the light one plus plain materials, no textures or decals, no particles, trails or beams, flat water. Everything comes back when you turn it off, but the game looks very plain."
    HINTS["FPS Cap"] = "The highest number of frames per second the game may draw (needs an executor that can change it)."
    HINTS["Reset Calibration"] = "Turns off the screen overlay and every color change of the game, and puts the sliders back to normal."
    HINTS["Reset to Factory Settings"] = "Puts every setting back to what it was when you first started the menu and every function back where it was. Press twice to confirm."
    HINTS["Copy Preset Link"] = "Makes one link with everything set in the menu (toggles, sliders, colors, choices, texts, keys and the place of every function) and copies it. Send it to a friend."
    HINTS["Paste Link"] = "Paste a preset link here (or the web address of a text file that contains one), then press Load From Link."
    HINTS["Load From Link"] = "Applies the preset link from the box above, or from your clipboard if the box is empty: the whole menu takes the setup of the link."
    HINTS["Player Window Key"] = "Click, then press the key that switches the player lookup window on or off (works while the menu is open)."
    local BUTTON_INFO = {
        ["Reset Calibration"] = "Turns every color change off",
        ["Reset to Factory Settings"] = "Restores every setting and puts every function back",
        ["Copy Preset Link"] = "Copies one link with the whole menu setup",
        ["Load From Link"] = "Applies the link from the box above (or from the clipboard)",
    }
    if Nav then
        if Nav.setHint then for name, text in pairs(HINTS) do Nav.setHint(name, text) end end
        if Nav.buttonInfo then for name, text in pairs(BUTTON_INFO) do Nav.buttonInfo[name] = text end end
    end

    -- Russian words for everything in the tabs below (Settings > Language > Русский shows them)
    if Nav and Nav.addTranslations then
        Nav.addTranslations({
            ["Jump Key"] = "Клавиша прыжка",
            ["Player Window"] = "Окно игрока",
            ["Player Window Key"] = "Клавиша окна игрока",
            ["Player Lookup"] = "Поиск игрока",
            ["Enter a nickname..."] = "Введите ник...",
            ["Type a nickname to see information about the player."] = "Введите ник, чтобы увидеть информацию об игроке.",
            ["Shows the player lookup window in the bottom-left corner. It is shown only while the menu is open and closes with it."] = "Показывает окно поиска игрока в левом нижнем углу. Оно видно только при открытом меню и закрывается вместе с ним.",
            ["Click, then press the key that switches the player lookup window on or off (works while the menu is open)."] = "Нажмите, затем на клавишу, которая включает и выключает окно поиска игрока (работает при открытом меню).",
            ["Game stats (leaderboard)"] = "Статистика игры (таблица лидеров)",
            ["Status"] = "Статус",
            ["Friend"] = "Друг",
            ["Friends"] = "Друзья",
            ["Followers"] = "Подписчики",
            ["Following"] = "Подписки",
            ["Banned"] = "Забанен",
            ["Verified"] = "Верифицирован",
            ["Past Names"] = "Прошлые ники",
            ["Groups"] = "Группы",
            ["Avatar"] = "Аватар",
            ["About"] = "Обо мне",
            ["Equipped"] = "В руке",
            ["Backpack"] = "Рюкзак",
            ["Accessories"] = "Аксессуары",
            ["State"] = "Состояние",
            ["Speed"] = "Скорость",
            ["Floor"] = "Пол",
            ["Sitting"] = "Сидит",
            ["Distance"] = "Расстояние",
            ["in this server"] = "на этом сервере",
            ["not in this server"] = "не на этом сервере",
            ["that is you"] = "это вы",
            ["nothing"] = "ничего",
            ["empty"] = "пусто",
            ["Screen"] = "Экран",
            ["Screen Overlay"] = "Экранная плёнка",
            ["Overlay Color"] = "Цвет плёнки",
            ["Overlay Strength"] = "Сила плёнки",
            ["Overlay Lighten"] = "Осветление плёнки",
            ["Screen overlay (over the screen)"] = "Плёнка на экране (поверх экрана)",
            ["Color Correction"] = "Цветокоррекция",
            ["Game Tint"] = "Оттенок игры",
            ["Game Brightness"] = "Яркость игры",
            ["Game Contrast"] = "Контраст игры",
            ["Game Saturation"] = "Насыщенность игры",
            ["Game colors (in the game)"] = "Цвета игры (внутри игры)",
            ["Fullbright"] = "Полная яркость",
            ["Ambient Color"] = "Цвет окружающего света",
            ["Ambient"] = "Окружающий свет",
            ["Reset Calibration"] = "Сбросить калибровку",
            ["FPS Booster (Light)"] = "Ускоритель FPS (лёгкий)",
            ["FPS Booster (Hard)"] = "Ускоритель FPS (жёсткий)",
            ["FPS Booster (can be detected)"] = "Ускоритель FPS (может быть обнаружен)",
            ["FPS Cap"] = "Лимит FPS",
            ["60 (normal)"] = "60 (обычный)",
            ["Unlimited"] = "Без лимита",
            ["Turns every color change off"] = "Выключает все изменения цвета",
            ["Puts a colored film over your whole screen (not over the game itself). Pick the color below."] = "Накладывает цветную плёнку на весь экран (не на саму игру). Выберите цвет ниже.",
            ["The color of the film over the screen. Use the palette: pick the color and make it lighter or darker."] = "Цвет плёнки на экране. Используйте палитру: выберите цвет и сделайте его светлее или темнее.",
            ["How strong the film is: 0 = invisible, 100 = almost solid."] = "Насколько сильна плёнка: 0 = невидима, 100 = почти сплошная.",
            ["Mixes white into the film color: 0 = the color you picked, 100 = white."] = "Подмешивает белый к цвету плёнки: 0 = выбранный цвет, 100 = белый.",
            ["Changes the colors of the game itself with the tint, brightness, contrast and saturation below."] = "Меняет цвета самой игры: оттенок, яркость, контраст и насыщенность ниже.",
            ["The color the whole game is tinted with. White = no tint. Use the palette to make it lighter or darker."] = "Цвет, которым окрашена вся игра. Белый = без оттенка. Используйте палитру, чтобы сделать его светлее или темнее.",
            ["50 = normal. Higher makes the game lighter, lower makes it darker."] = "50 = как обычно. Больше = светлее, меньше = темнее.",
            ["50 = normal. Higher = stronger difference between light and dark."] = "50 = как обычно. Больше = сильнее разница между светлым и тёмным.",
            ["50 = normal. Higher = more vivid colors, 0 = black and white."] = "50 = как обычно. Больше = ярче цвета, 0 = чёрно-белое.",
            ["Lights up the whole game, also dark places, and removes shadows and fog. Turn it off to get the old light back."] = "Освещает всю игру, в том числе тёмные места, и убирает тени и туман. Выключите, чтобы вернуть прежний свет.",
            ["Replaces the color of the game's ambient light with the color below. Turn it off to get the old light back."] = "Заменяет цвет окружающего света игры на цвет ниже. Выключите, чтобы вернуть прежний свет.",
            ["The color of the ambient light. Use the palette to make it lighter or darker."] = "Цвет окружающего света. Используйте палитру, чтобы сделать его светлее или темнее.",
            ["A gentle boost: lowest graphics quality, no shadows, no blur / bloom / sun rays, no grass. Everything comes back when you turn it off."] = "Лёгкое ускорение: самое низкое качество графики, без теней, размытия, свечения, лучей солнца и травы. Всё возвращается при выключении.",
            ["A strong boost: everything from the light one plus plain materials, no textures or decals, no particles, trails or beams, flat water. Everything comes back when you turn it off, but the game looks very plain."] = "Сильное ускорение: всё из лёгкого плюс простые материалы, без текстур и наклеек, частиц, следов и лучей, плоская вода. Всё возвращается при выключении, но игра выглядит очень просто.",
            ["The highest number of frames per second the game may draw (needs an executor that can change it)."] = "Наибольшее число кадров в секунду, которое может рисовать игра (нужен экзекьютор, который это умеет).",
            ["Turns off the screen overlay and every color change of the game, and puts the sliders back to normal."] = "Выключает экранную плёнку и все изменения цвета игры и возвращает слайдеры в норму.",
            ["Factory Reset"] = "Заводские настройки",
            ["Reset to Factory Settings"] = "Сбросить до заводских",
            ["Puts every setting back to what it was when you first started the menu and every function back where it was. Press twice to confirm."] = "Возвращает все настройки к тем, что были при первом запуске меню, а каждую функцию на её место. Для подтверждения нажмите дважды.",
            ["Restores every setting and puts every function back"] = "Возвращает все настройки и ставит каждую функцию на место",
            ["Press Reset to Factory Settings once more within 5 seconds to confirm."] = "Нажмите «Сбросить до заводских» ещё раз в течение 5 секунд для подтверждения.",
            ["Config Link"] = "Ссылка с конфигом",
            ["Copy Preset Link"] = "Скопировать ссылку на пресет",
            ["Paste Link"] = "Вставить ссылку",
            ["Load From Link"] = "Загрузить по ссылке",
            ["Applies the link from the box above (or from the clipboard)"] = "Применяет ссылку из поля выше (или из буфера обмена)",
            ["Paste a preset link here (or the web address of a text file that contains one), then press Load From Link."] = "Вставьте сюда ссылку на пресет (или веб-адрес текстового файла с ней), затем нажмите «Загрузить по ссылке».",
            ["Copies one link with the whole menu setup"] = "Копирует одну ссылку со всеми настройками меню",
            ["Makes one link with everything set in the menu (toggles, sliders, colors, choices, texts, keys and the place of every function) and copies it. Send it to a friend."] = "Создаёт одну ссылку со всем, что настроено в меню (переключатели, слайдеры, цвета, выбор, тексты, клавиши и место каждой функции) и копирует её. Отправьте её другу.",
            ["Applies the preset link from the box above, or from your clipboard if the box is empty: the whole menu takes the setup of the link."] = "Применяет ссылку на пресет из поля выше или из буфера обмена, если поле пустое: всё меню примет настройки из ссылки.",
            ["Account"] = "Аккаунт",
            ["In this server"] = "На этом сервере",
            ["Character (live)"] = "Персонаж (вживую)",
        })
    end

    -- ── Keys for functions ─────────────────────────────────────────────────
    -- addActionKey(tab, "Jump Key", Enum.KeyCode.F, jump) adds a row with a key button under the function. The function runs
    -- EVERY time that key is pressed: click the key button, then press the key you want (Escape or Backspace clears it).
    -- (The game's own typing is respected: nothing runs while you type in a text box.)
    local UserInputService = game:GetService("UserInputService")
    local function addActionKey(tab, text, defaultKey, action)
        local state = { key = defaultKey }
        tab:AddRebind({ Text = text, Default = defaultKey, Callback = function(keyCode) state.key = keyCode end })
        pcall(function()   -- the key button gets the same "keycap" look as the other key buttons
            local rows = {}
            for _, c in ipairs(tab:GetPage():GetChildren()) do if c:IsA("Frame") then rows[#rows + 1] = c end end
            local keyButton = rows[#rows] and rows[#rows]:FindFirstChildWhichIsA("TextButton")
            if keyButton and Nav and Nav.styleKeyButton then Nav.styleKeyButton(keyButton) end
        end)
        gconnect(UserInputService.InputBegan, function(input, processed)
            if processed or not state.key or input.KeyCode ~= state.key then return end
            local ok, err = pcall(action)
            if not ok then warn("[Dyser] " .. text .. " failed: " .. tostring(err)) end
        end)
        return state
    end


    -- ── Screen tab: calibration and FPS boosters ───────────────────────────
    -- A right-hand tab (before Trash). WARNING (also written at the top of the tab): changing colors, lighting or graphics from the
    -- client can be noticed by a game's anti-cheat, and an account can be banned for it. Use it at your own risk.
    --   * Screen overlay  : a colored film over the whole screen (not over the game): pick the color with the palette, make it
    --                       stronger or lighter
    --   * Game colors     : a color correction of the game itself (tint from the palette, brightness, contrast, saturation),
    --                       Fullbright (lights up everything) and a replacement for the ambient light color
    --   * FPS Booster     : two levels - Light (gentle) and Hard (strong) - and an FPS cap. Both are undone when switched off
    local okScreen, errScreen = pcall(function()
        local UI = Second.UI
        local COLORS = UI.COLORS
        local Lighting = game:GetService("Lighting")
        local Tab = Window:AddRightTab("Screen", { Order = 90 })   -- 90 = before Trash (100)
        local page = Tab:GetPage()
        local WHITE = Color3.new(1, 1, 1)

        -- the warning, at the top of the tab (a plain label)
        local warning = Instance.new("TextLabel", page)
        warning.Name = "ScreenWarning"; warning.Size = UDim2.new(1, 0, 0, 0); warning.AutomaticSize = Enum.AutomaticSize.Y
        warning.BackgroundTransparency = 1; warning.TextWrapped = true; warning.TextXAlignment = Enum.TextXAlignment.Left
        warning.TextYAlignment = Enum.TextYAlignment.Top; warning.Font = UI.FONTS.bold; warning.TextSize = 12
        warning.TextColor3 = Color3.fromRGB(255, 190, 80)
        warning.Text = "WARNING: changing colors, lighting or graphics of a game from your side can be noticed by the game's anti-cheat "
            .. "and can get your account banned. Everything in this tab is used at your own risk."
        local warnPad = Instance.new("UIPadding", warning)
        warnPad.PaddingLeft = UDim.new(0, 4); warnPad.PaddingRight = UDim.new(0, 4); warnPad.PaddingTop = UDim.new(0, 2); warnPad.PaddingBottom = UDim.new(0, 6)

        -- ---------- screen overlay ----------
        local overlay = { on = false, color = Color3.fromRGB(255, 180, 90), strength = 0.2, lighten = 0 }
        local overlayGui = Instance.new("ScreenGui")
        overlayGui.Name = "DyserScreenTint"; overlayGui.ResetOnSpawn = false; overlayGui.IgnoreGuiInset = true
        overlayGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; overlayGui.DisplayOrder = 2147470000; overlayGui.Enabled = false
        local film = Instance.new("Frame", overlayGui)
        film.Size = UDim2.fromScale(1, 1); film.BorderSizePixel = 0; film.Active = false   -- never blocks the mouse
        overlayGui.Parent = UI.screenGui.Parent
        local function applyOverlay()
            film.BackgroundColor3 = overlay.color:Lerp(WHITE, overlay.lighten)
            film.BackgroundTransparency = 1 - overlay.strength * 0.85
            overlayGui.Enabled = overlay.on
        end
        applyOverlay()

        Tab:AddSection("Screen overlay (over the screen)")
        Tab:AddToggle({ Text = "Screen Overlay", Default = false, Callback = function(on) overlay.on = on; applyOverlay() end })
        Tab:AddColorPicker({ Text = "Overlay Color", Default = overlay.color, Callback = function(c) overlay.color = c; applyOverlay() end })
        Tab:AddSlider({ Text = "Overlay Strength", Min = 0, Max = 100, Default = 20, Callback = function(a) overlay.strength = a; applyOverlay() end })
        Tab:AddSlider({ Text = "Overlay Lighten", Min = 0, Max = 100, Default = 1, Callback = function(a) overlay.lighten = a; applyOverlay() end })

        -- ---------- game colors ----------
        local look = { on = false, tint = WHITE, brightness = 0, contrast = 0, saturation = 0 }
        local effect = Instance.new("ColorCorrectionEffect")
        effect.Name = "DyserColor"; effect.Enabled = false; effect.Parent = Lighting
        local function applyLook()
            effect.TintColor = look.tint; effect.Brightness = look.brightness
            effect.Contrast = look.contrast; effect.Saturation = look.saturation
