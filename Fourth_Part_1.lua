-- ===================== DYSER FOURTH MODULE =====================
-- The top / left tabs with your own functions (Main, Misc, ...) and the radar. This file loads the THIRD module (hosted on GitHub;
-- it loads the second, which loads the first, the library) and builds the tabs and the radar on top of it.
-- To add your own tabs and functions, edit the "Your tabs" part below. The factory reset of the third module builds this
-- module's tabs again too.
-- FOR THE FIFTH MODULE: this file only returns a table. Nothing is built until the fifth module calls
-- Fourth.start(function(ctx) ... end). Run the fifth module, not this file.
-- BEFORE anything is loaded a window asks for a key (the key gate below). The key is checked by the Supabase function
-- "check-key"; nothing of the menu runs until the server accepts it. A session lasts at most 4 hours: then the menu is locked and
-- the window asks for a key again.
-- The F9 console stays quiet. To see the messages of the menu: switch Settings > Console Output (F9) on, or run
-- getgenv().DyserVerbose = true before this script.

-- Nothing is written to the F9 console unless getgenv().DyserVerbose (or _G.DyserVerbose) is true.
local rawPrint, rawWarn = print, warn
local function verbose()
    if rawget(_G, "DyserVerbose") then return true end
    local ok, env = pcall(function() return getgenv and getgenv() end)
    return (ok and env and env.DyserVerbose) == true
end
local function print(...) if verbose() then rawPrint(...) end end
local function warn(...) if verbose() then rawWarn(...) end end


-- The link of the third module (the file "Three,model.lua" in the folder "Three"; in a link the comma is written %2C).
-- SECURITY NOTE: this URL follows the mutable "main" branch. The downloaded
-- module can change independently of this file. For reproducible/safe releases,
-- replace "main" with a reviewed commit SHA before distributing the script.
local THIRD_URL = "https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/refs/heads/main/Dyser_Modular_Package/Third/Third.lua"

-- ── 1. Load the third module ───────────────────────────────────────────
-- Every step is checked on its own (the messages appear in the console when Console Output is on).
if type(loadstring) ~= "function" then
    warn("[Dyser] loadstring is not available here. Run this script in an executor, or enable LoadStringEnabled.")
    return
end
local okGet, body = pcall(function() return game:HttpGet(THIRD_URL) end)
if not okGet then
    warn("[Dyser] Download of the third module failed (link or connection): " .. tostring(body)); return
end
if type(body) ~= "string" or #body < 2000 then
    warn("[Dyser] The link of the third module did not return it. It returned: " .. tostring(body):sub(1, 150)); return
end
local chunk, compileError = loadstring(body)
if not chunk then
    warn("[Dyser] The third module has an error and cannot start: " .. tostring(compileError)); return
end
local okRun, Third = pcall(chunk)
if not okRun or type(Third) ~= "table" or type(Third.start) ~= "function" then
    warn("[Dyser] The third module did not start correctly: " .. tostring(Third)); return
end
print("[Dyser] Third module loaded (" .. #body .. " bytes).")

-- ── 2. Build the tabs and the radar ────────────────────────────────────
-- The function below gets "ctx": the library (Dyser), the window (Window), the shared table of the menu (Nav), helper functions
-- and addCleanup (what the factory reset has to undo). It runs now, and again after every factory reset.
local function buildFourth(ctx)
    local Second, Dyser, Window, Nav = ctx.Second, ctx.Dyser, ctx.Window, ctx.Nav
    local gconnect, addActionKey = ctx.gconnect, ctx.addActionKey
    local UserInputService = ctx.UserInputService

    -- ── Hints and button texts of the tabs below ───────────────────────────
    -- Hints appear when the mouse rests on a tab or function (they can be switched off in Settings > Hints). The key is the
    -- name shown in the menu. The text left of a button says what the button does.
    local HINTS = {}
    HINTS["Main"] = "Example tab with sample controls. Replace it with your own functions."
    HINTS["Misc"] = "Example second tab."
    HINTS["General"] = "Basic example controls."
    HINTS["Visuals"] = "Examples of a color picker and a key bind."
    HINTS["Other"] = "Extra example controls."
    HINTS["Example Toggle"] = "Example toggle: switches on and off. Put your own code in its Callback."
    HINTS["Example Slider"] = "Example slider from 0 to 100. Drag it, or click the number and type a value."
    HINTS["Manual Slider"] = "Slider from 0 to 200. Drag it, or click the number, type a value and press Enter."
    HINTS["Example Button"] = "Example button: shows a message in the log."
    HINTS["Example Input"] = "Example text box: prints what you type."
    HINTS["Example Color"] = "Example color picker."
    HINTS["Jump"] = "Makes your character jump when you press it."
    HINTS["Number Slider"] = "Slider from 0 to 100. Drag it, or click the number, type the value you want and press Enter."
    HINTS["Example Keybind"] = "Example key bind: press its key to switch the toggle."
    HINTS["Another Toggle"] = "Example toggle without any action."
    HINTS["Test Log"] = "Shows a test message in the log."
    HINTS["Jump Key"] = "Click the key button, then press a key: the character jumps every time you press it. Escape clears the key."
    HINTS["Radar Target"] = "Type a nickname (or a part of it): the radar marks that player with a big yellow dot and always shows his name and distance. Leave it empty to turn it off."
    HINTS["Radar Names"] = "Writes player names next to their dots on the radar: none, the ten nearest, or everybody."
    HINTS["Radar List"] = "Shows a list of ALL players of the server under the radar with their nicknames and distances. Click a nickname to look for that player (click again to stop)."
    HINTS["Radar"] = "Shows a round radar in the top-right corner: a rotating sweep and a dot for every player, the farther the dot from the center the farther the player."
    HINTS["Radar Position"] = "Which corner of the screen the radar sits in."
    HINTS["Compass"] = "Shows a strip at the top of the screen with N / NE / E / SE / S / SW / W / NW that slides as you turn, so the letter under the little triangle is the direction you are facing."
    HINTS["Radar Range"] = "How far the radar sees: Auto fits the farthest player, or a fixed distance up to 10000 studs. You can also click the radar."
    HINTS["Stats Window"] = "Shows FPS, ping, time and session time in a small window."
    HINTS["Stats Position"] = "Which corner of the screen the stats window sits in."
    HINTS["Player Window"] = "Shows the player lookup window in the bottom-left corner. It stays on the screen when the menu is closed."
    HINTS["Player Window Key"] = "Click, then press the key that switches the player lookup window on or off (works also when the menu is closed)."
    local BUTTON_INFO = {
        ["Jump"] = "Player jumps on press",
        ["Example Button"] = "Writes a message to the log",
        ["Test Log"] = "Writes a test message to the log",
    }
    if Nav.setHint then for name, text in pairs(HINTS) do Nav.setHint(name, text) end end
    if Nav.buttonInfo then for name, text in pairs(BUTTON_INFO) do Nav.buttonInfo[name] = text end end

    -- Russian words for everything in the tabs below (Settings > Language > Русский shows them)
    if Nav.addTranslations then
        Nav.addTranslations({
            ["Stats Window"] = "Окно статистики", ["Stats Position"] = "Позиция окна статистики",
            ["Shows FPS, ping, time and session time in a small window."] = "Показывает FPS, пинг, время и время сессии в маленьком окне.",
            ["Which corner of the screen the stats window sits in."] = "В каком углу экрана находится окно статистики.",
            ["Player Window"] = "Окно игрока", ["Player Window Key"] = "Клавиша окна игрока",
            ["Shows the player lookup window in the bottom-left corner. It stays on the screen when the menu is closed."] =
                "Показывает окно поиска игрока в левом нижнем углу. Оно остаётся на экране, когда меню закрыто.",
            ["Click, then press the key that switches the player lookup window on or off (works also when the menu is closed)."] =
                "Нажмите, затем на клавишу, которая включает и выключает окно поиска игрока (работает и при закрытом меню).",
            ["Shows under the FPS window (top-left) how much time is left until the menu locks and asks for the key again."] =
                "Показывает под окном FPS (слева сверху), сколько времени осталось до блокировки меню и нового запроса ключа.",
            ["Misc"] = "Разное",
            ["Visuals"] = "Визуал",
            ["Other"] = "Другое",
            ["Basic"] = "Базовое",
            ["Example Toggle"] = "Пример переключателя",
            ["Another Toggle"] = "Другой переключатель",
            ["Example Slider"] = "Пример слайдера",
            ["Manual Slider"] = "Слайдер с вводом",
            ["Number Slider"] = "Слайдер с числом",
            ["Example Input"] = "Пример поля ввода",
            ["Example Button"] = "Пример кнопки",
            ["Test Log"] = "Тест лога",
            ["Example Color"] = "Пример цвета",
            ["Example Keybind"] = "Пример клавиши",
            ["Player jumps on press"] = "Игрок прыгает при нажатии",
            ["Writes a message to the log"] = "Пишет сообщение в лог",
            ["Writes a test message to the log"] = "Пишет тестовое сообщение в лог",
            ["Basic example controls."] = "Базовые примеры элементов.",
            ["Extra example controls."] = "Дополнительные примеры элементов.",
            ["Examples of a color picker and a key bind."] = "Примеры палитры цвета и клавиши.",
            ["Example tab with sample controls. Replace it with your own functions."] = "Пример вкладки с образцами элементов. Замените его своими функциями.",
            ["Example second tab."] = "Пример второй вкладки.",
            ["Example toggle without any action."] = "Пример переключателя без действия.",
            ["Example toggle: switches on and off. Put your own code in its Callback."] = "Пример переключателя: включается и выключается. Свой код вставьте в его Callback.",
            ["Example slider from 0 to 100. Drag it, or click the number and type a value."] = "Пример слайдера от 0 до 100. Двигайте его или нажмите на число и впишите значение.",
            ["Slider from 0 to 200. Drag it, or click the number, type a value and press Enter."] = "Слайдер от 0 до 200. Двигайте его или нажмите на число, впишите значение и нажмите Enter.",
            ["Slider from 0 to 100. Drag it, or click the number, type the value you want and press Enter."] = "Слайдер от 0 до 100. Двигайте его или нажмите на число, впишите нужное значение и нажмите Enter.",
            ["Example text box: prints what you type."] = "Пример поля ввода: выводит то, что вы напечатали.",
            ["Example button: shows a message in the log."] = "Пример кнопки: показывает сообщение в логе.",
            ["Shows a test message in the log."] = "Показывает тестовое сообщение в логе.",
            ["Example color picker."] = "Пример палитры цвета.",
            ["Example key bind: press its key to switch the toggle."] = "Пример клавиши: нажмите её, чтобы переключить выключатель.",
            ["Makes your character jump when you press it."] = "Заставляет персонажа прыгнуть при нажатии.",
            ["Click the key button, then press a key: the character jumps every time you press it. Escape clears the key."] = "Нажмите на кнопку клавиши, затем на нужную клавишу: персонаж будет прыгать при каждом её нажатии. Escape очищает клавишу.",
            ["nobody around"] = "никого рядом",
            ["Radar"] = "Радар",
            ["Radar Position"] = "Позиция радара",
            ["Which corner of the screen the radar sits in."] = "В каком углу экрана находится радар.",
            ["Top Right"] = "Сверху справа",
            ["Top Left"] = "Сверху слева",
            ["Bottom Right"] = "Снизу справа",
            ["Bottom Left"] = "Снизу слева",
            ["Compass"] = "Компас",
            ["Compass Position"] = "Позиция компаса",
            ["Top"] = "Сверху",
            ["Bottom"] = "Снизу",
            ["Shows a strip at the top of the screen with N / NE / E / SE / S / SW / W / NW that slides as you turn, so the letter under the little triangle is the direction you are facing."] =
                "Показывает полосу сверху экрана с N / NE / E / SE / S / SW / W / NW, которая сдвигается при повороте: буква под маленьким треугольником — это направление, куда вы смотрите.",
            ["Radar Range"] = "Дальность радара",
            ["Auto (all players)"] = "Авто (все игроки)",
            ["50 studs"] = "50 студов",
            ["100 studs"] = "100 студов",
            ["250 studs"] = "250 студов",
            ["500 studs"] = "500 студов",
            ["1000 studs"] = "1000 студов",
            ["2500 studs"] = "2500 студов",
            ["5000 studs"] = "5000 студов",
            ["10000 studs"] = "10000 студов",
            ["Shows a round radar in the top-right corner: a rotating sweep and a dot for every player, the farther the dot from the center the farther the player."] = "Показывает круглый радар в правом верхнем углу: вращающаяся линия и точка для каждого игрока; чем дальше точка от центра, тем дальше игрок.",
            ["How far the radar sees: Auto fits the farthest player, or a fixed distance up to 10000 studs. You can also click the radar."] = "Как далеко видит радар: «Авто» подстраивается под самого дальнего игрока, либо фиксированная дистанция до 10000 студов. Можно также нажать на радар.",
            ["Everything works!"] = "Всё работает!",
            ["Button clicked"] = "Кнопка нажата",
            ["Radar Names"] = "Имена на радаре",
            ["Radar Target"] = "Цель радара",
            ["Type a nickname (or a part of it): the radar marks that player with a big yellow dot and always shows his name and distance. Leave it empty to turn it off."] = "Введите ник (или его часть): радар отметит этого игрока крупной жёлтой точкой и всегда покажет его имя и расстояние. Оставьте пустым, чтобы выключить.",
            ["Off"] = "Выкл",
            ["Nearest 10"] = "Ближайшие 10",
            ["All"] = "Все",
            ["Radar List"] = "Список радара",
            ["Writes player names next to their dots on the radar: none, the ten nearest, or everybody."] = "Пишет имена игроков рядом с их точками на радаре: никого, десять ближайших или всех.",
            ["Shows a list of ALL players of the server under the radar with their nicknames and distances. Click a nickname to look for that player (click again to stop)."] = "Показывает под радаром список ВСЕХ игроков сервера с их никами и расстояниями. Нажмите на ник, чтобы искать этого игрока (ещё раз, чтобы перестать).",
        })
    end

    -- ── 2. Your tabs ───────────────────────────────────────────────────────
    -- Structure: top tab -> side tabs -> elements
    --
    -- NOTE about sliders: the only argument of Callback is a number from 0 to 1 (the fill fraction), so the value is
    -- calculated by hand (see "Example Slider" below). For the number shown on the slider to be correct, use Min = 0 and
    -- Default > 0. On EVERY slider in the menu you can click the number, type a value and press Enter (see "Slider typing").

    -- Top tab "Main"
    local Main = Window:AddTopTab("Main")

    local General = Main:AddSideTab("General")
    General:AddSection("Basic")
    General:AddToggle({
        Text = "Example Toggle",
        Default = false,
        Callback = function(state)
            -- state is true or false. (It used to write "Example Toggle: false" to the log, which also popped up in the
            -- bottom-right corner when the menu started.) Put your own code here.
        end,
    })
    General:AddSlider({
        Text = "Example Slider",
        Min = 0, Max = 100, Default = 50,
        Callback = function(a)
            local value = math.floor(0 + a * (100 - 0) + 0.5)   -- convert 0..1 to 0..100
            print("Slider:", value)
        end,
    })
    -- A slider with its own range (0..200). Drag it, or click the number on it, type a value and press Enter.
    General:AddSlider({
        Text = "Manual Slider",
        Min = 0, Max = 200, Default = 75,
        Callback = function(a)
            local value = math.floor(0 + a * (200 - 0) + 0.5)
            print("Manual Slider:", value)
        end,
    })
    General:AddButton({
        Text = "Example Button",
        Callback = function()
            Dyser:AddLog("Button clicked")
        end,
    })
    General:AddInput({
        Text = "Example Input",
        Default = "",
        Callback = function(text)
            print("Input:", text)
        end,
    })

    local Visuals = Main:AddSideTab("Visuals")
    Visuals:AddSection("Colors")
    Visuals:AddColorPicker({
        Text = "Example Color",
        Default = Color3.fromRGB(70, 230, 120),
        Callback = function(color)
            print("Color:", color)
        end,
    })
    Visuals:AddKeybind({
        Text = "Example Keybind",
        Default = Enum.KeyCode.G,   -- (F is the default key of "Jump Key" above)
        Callback = function(state)
            print("Keybind:", state)
        end,
    })
    -- A normal library slider (like every other one, you can click its number and type a value: see "Slider typing").
    -- Change Min / Max / Default here (use Min = 0: the library computes the number it shows from Max). Callback gets the
    -- fraction 0..1; "value" below is the real number between Min and Max. Put your own code where the print is.
    local NumberSlider = { Min = 0, Max = 100, Default = 50 }
    NumberSlider.a = (NumberSlider.Default - NumberSlider.Min) / (NumberSlider.Max - NumberSlider.Min)
    Visuals:AddSlider({
        Text = "Number Slider",
        Min = NumberSlider.Min, Max = NumberSlider.Max, Default = NumberSlider.Default,
        Callback = function(a)
            NumberSlider.a = a
            local value = math.floor(NumberSlider.Min + a * (NumberSlider.Max - NumberSlider.Min) + 0.5)
            print("Number Slider:", value)
        end,
    })
    -- A normal library button. The "Button style" part further down turns every button into a compact pill on the right
    -- of its row, with a text on the left that says what it does (add yours to BUTTON_INFO there). Example: pressing this
    -- one makes your character jump.
    local function jump()
        local character = game:GetService("Players").LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
    Visuals:AddButton({ Text = "Jump", Callback = jump })
    -- The key of the function: the row under the button. The character jumps every time this key is pressed.
    addActionKey(Visuals, "Jump Key", Enum.KeyCode.F, jump)

    -- Top tab "Misc" (an example of a second tab)
    local Misc = Window:AddTopTab("Misc")

    local Other = Misc:AddSideTab("Other")
    Other:AddSection("Other")
    Other:AddToggle({ Text = "Another Toggle", Default = false })
    Other:AddButton({
        Text = "Test Log",
        Callback = function() Dyser:AddLog("Everything works!") end,
    })

    -- The first top tab (Main) opens automatically.
    -- To switch from code: Window:SelectTopTab("Misc")

    -- ── Overlay: every panel is drawn on top of the game and its interfaces ──
    local function overlayRoot()
        local okHui, hidden = pcall(function() return gethui and gethui() end)
        if okHui and typeof(hidden) == "Instance" then return hidden end
        local okCore, core = pcall(function()
            local c = game:GetService("CoreGui")
            local probe = Instance.new("Folder"); probe.Parent = c; probe:Destroy()
            return c
        end)
        if okCore then return core end
        return Second.UI.screenGui.Parent
    end
    local OVERLAY = overlayRoot()
    for _, name in ipairs({ "DyserRadar", "DyserCompass", "DyserStats", "DyserPlayer", "PanelDockOverlay" }) do
        local leftover = OVERLAY:FindFirstChild(name)
        if leftover then leftover:Destroy() end
    end

    -- ── Radar (top-right corner of the screen) ─────────────────────────────
    -- A round radar: you are the dot in the middle, a thin line sweeps round it, and every other player is a dot. The farther
    -- the dot is from the middle, the farther the player is from you (the edge of the circle = the range). The top of the radar
    -- is the direction your camera looks in, so the dots turn as you turn. Red dots are other players, green dots are your
    -- team; a dot on the very edge (faded) is beyond the range. The text under the radar names the nearest player and the
    -- distance. Click the radar to change the range. It is switched on in Settings > Radar and stays on the screen while you
    -- play (also when the menu is closed).
    local Radar = {}
    local okRadar, errRadar = pcall(function()
        local UI = Second.UI
        local COLORS, Track = UI.COLORS, UI.Track
        local corner, stroke = UI.corner, UI.stroke
        local Players = game:GetService("Players")
        local RunService = game:GetService("RunService")
        local TextService = game:GetService("TextService")   -- used to measure a player's name so it never pokes out past the circle
        local lp = Players.LocalPlayer
        local SIZE = 150
        -- studs; 0 = Auto (the range grows to fit the farthest player). The click and Settings > Radar Range change it
        local RANGES = { 0, 50, 100, 250, 500, 1000, 2500, 5000, 10000 }
        local rangeIndex = 1
        -- A drag starts on the radar itself. Suppress the TextButton click that
        -- Roblox may emit on release after a real drag.
        Radar.lastDragAt = -math.huge
        -- preset screen corners: pick one in Settings > Radar Position instead of dragging the radar by hand
        local POSITIONS = {
            { "Top Right", Vector2.new(1, 0), UDim2.new(1, -14, 0, 14) },
            { "Top Left", Vector2.new(0, 0), UDim2.new(0, 14, 0, 14) },
            { "Bottom Right", Vector2.new(1, 1), UDim2.new(1, -14, 1, -14) },
            { "Bottom Left", Vector2.new(0, 1), UDim2.new(0, 14, 1, -14) },
        }
        local parent = UI.screenGui.Parent
        local old = parent and parent:FindFirstChild("DyserRadar")
        if old then old:Destroy() end
        local gui = Instance.new("ScreenGui")
        gui.Name = "DyserRadar"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.Enabled = false
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; gui.DisplayOrder = 2147483000
        pcall(function() gui.OnTopOfCoreBlur = true end)
        gui.Parent = OVERLAY

        local holder = Instance.new("Frame", gui)
        holder.AnchorPoint = POSITIONS[1][2]; holder.Position = POSITIONS[1][3]
        holder.Size = UDim2.fromOffset(SIZE, SIZE + 32); holder.BackgroundTransparency = 1

        -- the circle (a button: a click changes the range)
        local radar = Instance.new("TextButton", holder)
        radar.Text = ""; radar.AutoButtonColor = false; radar.Position = UDim2.fromOffset(0, 0); radar.Size = UDim2.fromOffset(SIZE, SIZE); radar.BorderSizePixel = 0; radar.ZIndex = 1
        -- Drag directly from the radar surface; no separate DRAG button is shown.
        Radar.dragHandle = radar
        radar.BackgroundColor3 = Color3.fromRGB(6, 9, 8); radar.BackgroundTransparency = 0.2
        radar.ClipsDescendants = true   -- nothing (dots, names, the arrow) can ever stick out past the radar's edge
        local round = Instance.new("UICorner", radar); round.CornerRadius = UDim.new(0.5, 0)
        Track.Stroke(stroke(radar, COLORS.accent, 2, 0.05))

        local function ring(fraction)   -- a thin circle at a part of the radius
            local f = Instance.new("Frame", radar)
            f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, 0.5)
            f.Size = UDim2.fromOffset(SIZE * fraction, SIZE * fraction); f.BackgroundTransparency = 1
            local c = Instance.new("UICorner", f); c.CornerRadius = UDim.new(0.5, 0)
            Track.Stroke(stroke(f, COLORS.accent, 1, 0.75))
        end
        ring(2 / 3); ring(1 / 3)
        local function cross(horizontal)   -- the cross through the middle
            local f = Instance.new("Frame", radar)
            f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, 0.5); f.BorderSizePixel = 0
            f.Size = horizontal and UDim2.new(1, -8, 0, 1) or UDim2.new(0, 1, 1, -8); f.BackgroundTransparency = 0.8
            Track.BG(f)
        end
        cross(true); cross(false)

        -- the sweep: a line from the middle to the edge with a fading tail; the whole group turns round the middle
        local sweep = Instance.new("Frame", radar)
        sweep.Size = UDim2.fromScale(1, 1); sweep.BackgroundTransparency = 1
        for i, fade in ipairs({ 0.05, 0.45, 0.65, 0.8, 0.9 }) do
            local arm = Instance.new("Frame", sweep)   -- same size as the radar, so it turns round the same middle
            arm.Size = UDim2.fromScale(1, 1); arm.BackgroundTransparency = 1; arm.Rotation = -(i - 1) * 7
            local line = Instance.new("Frame", arm)
            line.AnchorPoint = Vector2.new(0.5, 1); line.Position = UDim2.fromScale(0.5, 0.5)
            line.Size = UDim2.new(0, 2, 0.5, -3); line.BorderSizePixel = 0; line.BackgroundTransparency = fade
            Track.BG(line)
        end

        local me = Instance.new("Frame", radar)   -- you: a white dot in the middle
        me.AnchorPoint = Vector2.new(0.5, 0.5); me.Position = UDim2.fromScale(0.5, 0.5); me.Size = UDim2.fromOffset(7, 7)
        me.BackgroundColor3 = Color3.new(1, 1, 1); me.BorderSizePixel = 0; me.ZIndex = 5
        local meRound = Instance.new("UICorner", me); meRound.CornerRadius = UDim.new(0.5, 0)
        -- a small white arrow right above the dot. The radar's "up" is always the direction your camera looks in (the dots of
        -- other players already turn round you for that reason), so this arrow stays pointing straight up and always shows
        -- "this is the way I'm facing" without needing to turn itself.
        local meArrow = Instance.new("TextLabel", radar)
        meArrow.AnchorPoint = Vector2.new(0.5, 1); meArrow.Position = UDim2.new(0.5, 0, 0.5, -3)
        meArrow.Size = UDim2.fromOffset(14, 14); meArrow.BackgroundTransparency = 1; meArrow.ZIndex = 5
        meArrow.Font = Enum.Font.GothamBold; meArrow.TextSize = 14; meArrow.TextColor3 = Color3.new(1, 1, 1)
        meArrow.Text = "▲"; meArrow.TextXAlignment = Enum.TextXAlignment.Center; meArrow.TextYAlignment = Enum.TextYAlignment.Center

        local info = Instance.new("TextLabel", holder)
        info.Position = UDim2.fromOffset(0, SIZE + 3); info.Size = UDim2.new(1, 0, 0, 28); info.BackgroundTransparency = 1
        info.Font = Enum.Font.Code; info.TextSize = 10; info.TextColor3 = COLORS.text; info.TextWrapped = true
        info.TextXAlignment = Enum.TextXAlignment.Center; info.TextYAlignment = Enum.TextYAlignment.Top
        info.TextStrokeTransparency = 0.5; info.Text = ""

        local dots, nameLabels = {}, {}   -- one dot (and one name) for every other player, reused
        local namesMode = 2               -- 1 = no names, 2 = the ten nearest, 3 = everybody
        local function getDot(i)
            local d = dots[i]
            if not d then
                d = Instance.new("Frame", radar)
                d.AnchorPoint = Vector2.new(0.5, 0.5); d.BorderSizePixel = 0; d.ZIndex = 4
                local c = Instance.new("UICorner", d); c.CornerRadius = UDim.new(0.5, 0)
                dots[i] = d
            end
            return d
        end
        local function getName(i)
            local n = nameLabels[i]
            if not n then
                n = Instance.new("TextLabel", radar)
                n.AnchorPoint = Vector2.new(0, 0.5); n.Size = UDim2.fromOffset(0, 10); n.AutomaticSize = Enum.AutomaticSize.X
                n.BackgroundTransparency = 1; n.Font = Enum.Font.Code; n.TextSize = 9; n.TextColor3 = Color3.new(1, 1, 1)
                n.TextStrokeTransparency = 0.4; n.TextXAlignment = Enum.TextXAlignment.Left; n.ZIndex = 6
                nameLabels[i] = n
            end
            return n
        end

        -- ---------- finding a player: the first body part that works ----------
        -- A game may rename a part, remove it or not send it, so several are tried one after another: the root part, the
        -- head, the torso parts, the humanoid's own root part, the model's main part, any part at all and finally the middle
        -- of the whole model. A character that is not in Player.Character is looked for by the player's name in the
        -- workspace. A player that cannot be found now is shown where he was last seen (faded) for a minute.
        local BODY = { "HumanoidRootPart", "Head", "UpperTorso", "Torso", "LowerTorso" }
        local found, lastSeen = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
        local FOLDERS = { "Players", "Characters", "Entities", "Live", "Alive", "Units", "Humanoids" }   -- where games keep characters
        local function characterOf(p)
            local model = p.Character
            if model and model.Parent then return model end
            local c = found[p]
            if not c or os.clock() - c.time > 1.5 then
                local m
                for _, folderName in ipairs(FOLDERS) do   -- first the usual folders: a model called like the player
                    local folder = workspace:FindFirstChild(folderName)
                    local inside = folder and (folder:FindFirstChild(p.Name) or folder:FindFirstChild(p.DisplayName))
                    if inside and inside:IsA("Model") then m = inside; break end
                end
                if not m then
                    local any = workspace:FindFirstChild(p.Name, true)   -- then anywhere in the workspace
                    if any and any:IsA("Model") then m = any end
                end
                c = { model = m or false, time = os.clock() }
                found[p] = c
            end
            return c.model or nil
        end
        local function locate(p)   -- position and the part it came from
            local model = characterOf(p)
            if not model then return nil end
            local part, source
            for _, name in ipairs(BODY) do
                local candidate = model:FindFirstChild(name)
                if candidate and candidate:IsA("BasePart") then part, source = candidate, name; break end
            end
            if not part then
                local humanoid = model:FindFirstChildOfClass("Humanoid")
                if humanoid and humanoid.RootPart then part, source = humanoid.RootPart, "RootPart" end
            end
            if not part and model.PrimaryPart then part, source = model.PrimaryPart, "PrimaryPart" end
            if not part then
                local any = model:FindFirstChildWhichIsA("BasePart", true)
                if any then part, source = any, "a part" end
            end
            if part then return part.Position, source end
            local ok, pivot = pcall(function() return model:GetPivot().Position end)
            if ok and pivot and pivot.Magnitude > 0.01 then return pivot, "model" end
            return nil
        end

        -- ---------- a clean nearby-player list under the radar ----------
        -- Compact cards: player name on the left, live distance/status on the right.
        local listTitle = Instance.new("TextLabel", holder)
        listTitle.Name = "RadarListTitle"
        listTitle.Position = UDim2.fromOffset(0, SIZE + 34)
        listTitle.Size = UDim2.new(1, 0, 0, 16)
        listTitle.BackgroundTransparency = 1
        listTitle.Font = Enum.Font.GothamBold
        listTitle.TextSize = 10
        listTitle.TextColor3 = COLORS.accent
        listTitle.TextXAlignment = Enum.TextXAlignment.Left
        listTitle.Text = "NEARBY PLAYERS"
        listTitle.Visible = false

        local listFrame = Instance.new("ScrollingFrame", holder)
        listFrame.Position = UDim2.fromOffset(0, SIZE + 52)
        listFrame.Size = UDim2.fromOffset(SIZE, 0)
        listFrame.BackgroundColor3 = Color3.fromRGB(10, 14, 18)
        listFrame.BackgroundTransparency = 0.08
        listFrame.BorderSizePixel = 0
        listFrame.ScrollBarThickness = 3
        listFrame.ScrollBarImageColor3 = COLORS.accent
        listFrame.CanvasSize = UDim2.new()
        listFrame.Visible = false
        listFrame.ClipsDescendants = true
        local listRound = Instance.new("UICorner", listFrame)
        listRound.CornerRadius = UDim.new(0, 8)
        local listStroke = Instance.new("UIStroke", listFrame)
        listStroke.Color = COLORS.accent
        listStroke.Thickness = 1
        listStroke.Transparency = 0.72

        local listRows, listTimer, listOn = {}, 1, true
        local targetQuery = ""
        local LIST_ROW_H, LIST_ROW_GAP = 25, 3
        local function getListRow(i)
            local row = listRows[i]
            if row then return row end
            local button = Instance.new("TextButton", listFrame)
            button.Name = "PlayerCard_" .. tostring(i)
            button.Position = UDim2.fromOffset(4, 4 + (i - 1) * (LIST_ROW_H + LIST_ROW_GAP))
            button.Size = UDim2.new(1, -12, 0, LIST_ROW_H)
            button.BackgroundColor3 = Color3.fromRGB(24, 29, 36)
            button.BackgroundTransparency = 0.12
            button.BorderSizePixel = 0
            button.AutoButtonColor = true
            button.Text = ""
            button.ZIndex = 2
            local round = Instance.new("UICorner", button)
            round.CornerRadius = UDim.new(0, 6)
            local dot = Instance.new("Frame", button)
            dot.Name = "StatusDot"
            dot.AnchorPoint = Vector2.new(0, 0.5)
            dot.Position = UDim2.new(0, 7, 0.5, 0)
            dot.Size = UDim2.fromOffset(6, 6)
            dot.BorderSizePixel = 0
            dot.BackgroundColor3 = Color3.fromRGB(100, 220, 130)
            dot.ZIndex = 3
            local dotRound = Instance.new("UICorner", dot)
            dotRound.CornerRadius = UDim.new(1, 0)
            local nameLabel = Instance.new("TextLabel", button)
            nameLabel.Name = "PlayerName"
            nameLabel.BackgroundTransparency = 1
            nameLabel.Position = UDim2.fromOffset(19, 0)
            nameLabel.Size = UDim2.new(1, -78, 1, 0)
            nameLabel.Font = Enum.Font.GothamMedium
            nameLabel.TextSize = 10
            nameLabel.TextColor3 = Color3.fromRGB(235, 239, 245)
            nameLabel.TextXAlignment = Enum.TextXAlignment.Left
            nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
            nameLabel.ZIndex = 3
            local distanceLabel = Instance.new("TextLabel", button)
            distanceLabel.Name = "Distance"
            distanceLabel.AnchorPoint = Vector2.new(1, 0)
            distanceLabel.Position = UDim2.new(1, -7, 0, 0)
            distanceLabel.Size = UDim2.fromOffset(60, LIST_ROW_H)
            distanceLabel.BackgroundTransparency = 1
            distanceLabel.Font = Enum.Font.Gotham
            distanceLabel.TextSize = 9
            distanceLabel.TextColor3 = Color3.fromRGB(160, 174, 190)
            distanceLabel.TextXAlignment = Enum.TextXAlignment.Right
            distanceLabel.TextTruncate = Enum.TextTruncate.AtEnd
            distanceLabel.ZIndex = 3
            button.MouseButton1Click:Connect(function()
                local nick = button:GetAttribute("Nick")
                if nick then targetQuery = (targetQuery:lower() == nick:lower()) and "" or nick end
            end)
            row = { button=button, name=nameLabel, distance=distanceLabel, dot=dot }
            listRows[i] = row
            return row
        end

        -- ---------- a player to look for by nickname (Settings > Radar > Radar Target, or a click in the list) ----------
        local function findTarget(query)   -- the exact nick or display name first, then the beginning of one, then any part
            local q = query:lower()
            local prefix, part
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= lp then
                    local n, d = p.Name:lower(), p.DisplayName:lower()
                    if n == q or d == q then return p end
                    if not prefix and (n:sub(1, #q) == q or d:sub(1, #q) == q) then prefix = p end
                    if not part and (n:find(q, 1, true) or d:find(q, 1, true)) then part = p end
                end
            end
            return prefix or part
        end

        local angle, autoRange = 0, 100
        gconnect(RunService.RenderStepped, function(dt)
            if not gui.Enabled then return end
            angle = (angle + dt * 120) % 360   -- a full turn every three seconds
            sweep.Rotation = angle

            local camera = workspace.CurrentCamera
            local myPosition = locate(lp) or (camera and camera.Focus.Position)   -- no character (spectating?): the camera's focus
            local seen, farthest, lost, missing = {}, 0, 0, 0
            local notPlaced = {}   -- players that cannot be placed at all right now
            local now = os.clock()
            if myPosition then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= lp then
                        local position = locate(p)
                        local stale = false
                        if position then
                            lastSeen[p] = { position = position, time = now }
                        elseif lastSeen[p] and now - lastSeen[p].time < 60 then
                            position, stale = lastSeen[p].position, true   -- not loaded now: where he was last seen
                            lost = lost + 1
                        end
                        if position then
                            local delta = position - myPosition
                            seen[#seen + 1] = { player = p, delta = delta, dist = delta.Magnitude, stale = stale }
                            if delta.Magnitude > farthest then farthest = delta.Magnitude end
                        else
                            missing = missing + 1   -- never found: the game does not send this player to you
                            notPlaced[#notPlaced + 1] = p
                        end
                    end
                end
            end
            table.sort(seen, function(a, b) return a.dist < b.dist end)
            local targetPlayer = targetQuery ~= "" and findTarget(targetQuery) or nil   -- looked for again every frame
            local targetEntry

            -- the range: a fixed one, or (Auto) one that fits everybody, changing smoothly
            local fixed = RANGES[rangeIndex]
            local auto = fixed == 0
            if auto then
                autoRange = autoRange + (math.max(50, farthest * 1.05) - autoRange) * math.min(1, dt * 4)
            end
            local range = auto and autoRange or fixed

            local used, nearestName, nearestDist, nearestStale = 0, nil, math.huge, false
            if myPosition and camera then
                local look = camera.CFrame.LookVector
                local f = Vector2.new(look.X, look.Z)
                f = f.Magnitude > 0.001 and f.Unit or Vector2.new(0, -1)   -- the direction the camera looks in (flat)
                local r = Vector2.new(-f.Y, f.X)                            -- to the right of it
                local radius = SIZE / 2 - 6
                for _, entry in ipairs(seen) do
                    local flat = Vector2.new(entry.delta.X, entry.delta.Z)
                    local x, y = flat:Dot(r), -flat:Dot(f)   -- right and "down" on the radar
                    local fraction = math.min(entry.dist / range, 1)
                    if auto then fraction = math.sqrt(fraction) end   -- Auto: near players are spread out, far ones still fit
                    local length = math.sqrt(x * x + y * y)
                    local ux, uy = 0, 0
                    if length > 0.001 then ux, uy = x / length, y / length end
                    used = used + 1
                    local dot = getDot(used)
                    local px, py = ux * fraction * radius, uy * fraction * radius
                    dot.Visible = true
                    dot.Position = UDim2.new(0.5, px, 0.5, py)
                    if entry.stale then   -- last known place: small, faded, orange
                        dot.Size = UDim2.fromOffset(5, 5); dot.BackgroundColor3 = Color3.fromRGB(255, 170, 60); dot.BackgroundTransparency = 0.55
                    else
                        dot.Size = UDim2.fromOffset(7, 7)
                        dot.BackgroundColor3 = (entry.player.Team ~= nil and entry.player.Team == lp.Team) and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 80, 80)
                        dot.BackgroundTransparency = entry.dist > range and 0.6 or 0
                    end
                    local isTarget = targetPlayer ~= nil and entry.player == targetPlayer
                    if isTarget then   -- the player that is looked for: a big yellow dot on top of the others
                        targetEntry = entry
                        dot.Size = UDim2.fromOffset(11, 11); dot.BackgroundColor3 = Color3.fromRGB(255, 230, 0)
                        dot.BackgroundTransparency = 0; dot.ZIndex = 7
                    else
                        dot.ZIndex = 4
                    end
                    local nameLabel = getName(used)
                    if isTarget or namesMode == 3 or (namesMode == 2 and used <= 10) then   -- no names / the ten nearest / all; the target's always
                        nameLabel.Visible = true
                        nameLabel.Text = entry.player.DisplayName .. (entry.stale and " ?" or "")
                        -- the name is placed along the same line from the middle through the dot (so it reads naturally), but
                        -- never farther out than the circle's own edge MINUS half the name's own measured width and height:
                        -- that keeps the whole name, however long, fully inside the circle, not just its starting point.
                        local textSize = TextService:GetTextSize(nameLabel.Text, nameLabel.TextSize, nameLabel.Font, Vector2.new(1000, 1000))
                        local halfDiagonal = math.sqrt((textSize.X / 2) ^ 2 + (textSize.Y / 2) ^ 2)
                        local dotDistance = math.sqrt(px * px + py * py)
                        local nameDistance = math.min(dotDistance + 9, math.max(0, radius - halfDiagonal - 2))
                        local dirX, dirY = ux, uy
                        if dotDistance < 0.5 then dirX, dirY = 0, -1 end   -- you are the dot that's exactly in the middle: put your own name above it
                        nameLabel.AnchorPoint = Vector2.new(0.5, 0.5)
                        nameLabel.Position = UDim2.new(0.5, dirX * nameDistance, 0.5, dirY * nameDistance)
                        nameLabel.TextTransparency = entry.stale and 0.5 or 0
                        nameLabel.TextColor3 = isTarget and Color3.fromRGB(255, 230, 0) or Color3.new(1, 1, 1)
                    else
                        nameLabel.Visible = false
                    end
                    if not entry.stale and entry.dist < nearestDist then nearestDist, nearestName = entry.dist, entry.player.DisplayName end
                end
            end
            for i = used + 1, #dots do dots[i].Visible = false; if nameLabels[i] then nameLabels[i].Visible = false end end
            local line1 = nearestName and string.format("nearest: %s, %.0f studs", nearestName, nearestDist) or "nobody around"
            if targetQuery ~= "" then   -- while a player is looked for, the first line is about him
                if not targetPlayer then
                    line1 = 'target "' .. targetQuery .. '": not in this server'
                elseif targetEntry then
                    line1 = string.format("target: %s, %.0f studs%s", targetPlayer.DisplayName, targetEntry.dist, targetEntry.stale and " (last seen)" or "")
                else
                    line1 = "target: " .. targetPlayer.DisplayName .. " - not loaded"
                end
            end
            local line2 = string.format("%d players · range %s", used, auto and string.format("auto %.0f", range) or (tostring(fixed) .. " studs"))
            if lost > 0 then line2 = line2 .. string.format(" · %d last seen", lost) end
            if missing > 0 then line2 = line2 .. string.format(" · %d not loaded", missing) end
            info.Text = line1 .. "\n" .. line2

            -- the list of all players under the radar
            listFrame.Visible = listOn and #seen + #notPlaced > 0
            listTitle.Visible = listOn
            if not listOn then holder.Size = UDim2.fromOffset(SIZE, SIZE + 32) end
            listTimer = listTimer + dt
            if listOn and listTimer >= 0.25 then
                listTimer = 0
                local rowsData = {}
                for _, entry in ipairs(seen) do
                    rowsData[#rowsData + 1] = {
                        nick = entry.player.Name,
                        distance = entry.stale and "LAST SEEN" or (string.format("%.0f studs", entry.dist)),
                        color = entry.stale and Color3.fromRGB(255, 170, 60) or Color3.fromRGB(90, 225, 135),
                        muted = entry.stale,
                    }
                end
                table.sort(notPlaced, function(a, b) return a.Name < b.Name end)
                for _, p in ipairs(notPlaced) do
                    rowsData[#rowsData + 1] = { nick=p.Name, distance="LOADING", color=Color3.fromRGB(130, 145, 160), muted=true }
                end
                listTitle.Text = "NEARBY PLAYERS  ·  " .. tostring(#rowsData)
                for i, data in ipairs(rowsData) do
                    local row = getListRow(i)
                    row.button.Visible = true
                    row.button:SetAttribute("Nick", data.nick)
                    local isTargetRow = targetQuery ~= "" and targetQuery:lower() == data.nick:lower()
                    row.name.Text = data.nick
                    row.name.TextColor3 = isTargetRow and Color3.fromRGB(255, 225, 80)
                        or (data.muted and Color3.fromRGB(165, 174, 185) or Color3.fromRGB(235, 239, 245))
                    row.distance.Text = data.distance
                    row.distance.TextColor3 = isTargetRow and Color3.fromRGB(255, 225, 80) or data.color
                    row.dot.BackgroundColor3 = isTargetRow and Color3.fromRGB(255, 225, 80) or data.color
                    row.button.BackgroundColor3 = isTargetRow and Color3.fromRGB(55, 48, 29) or Color3.fromRGB(24, 29, 36)
                end
                for i = #rowsData + 1, #listRows do listRows[i].button.Visible = false end
                local contentHeight = #rowsData * (LIST_ROW_H + LIST_ROW_GAP) + 8
                listFrame.CanvasSize = UDim2.fromOffset(0, contentHeight)
                listFrame.Size = UDim2.fromOffset(SIZE, math.min(contentHeight, 132))
                holder.Size = UDim2.fromOffset(SIZE, SIZE + 54 + (listFrame.Visible and listFrame.Size.Y.Offset or 0))
                if #rowsData == 0 then
                    listTitle.Text = "NEARBY PLAYERS  ·  0"
                    listFrame.Visible = false
                    holder.Size = UDim2.fromOffset(SIZE, SIZE + 32)
                end
            end
        end)

        radar.MouseButton1Click:Connect(function()   -- a click: the next range
            -- InputEnded can be followed by MouseButton1Click for the same
            -- gesture. A genuine drag must never change the selected range.
            if os.clock() - (Radar.lastDragAt or -math.huge) < 0.4 then return end
            rangeIndex = rangeIndex % #RANGES + 1
            if Radar.onRange then Radar.onRange(rangeIndex) end
        end)

        -- minimizing the menu (its hotkey, which only toggles screenGui.Enabled) leaves the radar exactly as it was; the radar
        -- disappears only when the menu is actually closed for good, with "x" or Delete, which DESTROYS the menu's screenGui
        -- (the Stats Window in the first module uses this same screenGui.Destroying signal for the same reason).
        Radar.setVisible = function(on) gui.Enabled = on and true or false end
        Second.UI.screenGui.Destroying:Connect(function() gui:Destroy() end)
        Radar.cornerIndex = 2 -- default preset is Top Right
        Radar.holder = holder
        Radar.setPosition = function(i)
            if POSITIONS[i] then
                holder.AnchorPoint = POSITIONS[i][2]
                holder.Position = POSITIONS[i][3]
                Radar.cornerIndex = (i == 1 and 2) or (i == 2 and 1) or (i == 3 and 4) or 3
            end
        end
        Radar.setRange = function(i) if RANGES[i] then rangeIndex = i end end
        Radar.setNames = function(i) namesMode = (i == 1 or i == 2 or i == 3) and i or 2 end
        Radar.setList = function(on) listOn = on and true or false end
        Radar.setTarget = function(text) targetQuery = tostring(text or ""):match("^%s*(.-)%s*$") end
        Radar.gui = gui
    end)
    if not okRadar then warn("[Dyser] The radar could not be built: " .. tostring(errRadar)) end
    ctx.addCleanup(function() if Radar.gui then Radar.gui:Destroy() end end)

    -- ── Compass (top center of the screen, or bottom: see Settings > Compass Position) ─────────────────────────────────
    -- A strip with N / NE / E / SE / S / SW / W / NW: it slides left and right as you turn the camera, so whichever letter
    -- sits right under the little triangle is the direction you are facing right now ("N" is colored red so it stands out).
    -- Every major letter has its degree under it (000, 045, 090, ...), and a short tick mark is drawn every 15° in between,
    -- like the markings of a real compass. Switched on in Settings > Compass; stays on the screen while you play (also when
    -- the menu is closed), and locks together with the menu like the radar does.
    local Compass = {}
    local okCompass, errCompass = pcall(function()
        local UI = Second.UI
        local RunService = game:GetService("RunService")
        local STRIP_W, STRIP_H = 400, 24   -- longer than before, so more of the surrounding directions are visible at once
        local PX_PER_DEG = STRIP_W / 140   -- how many pixels one degree of turning moves the strip
        local TICK_EVERY = 5                -- a short, plain tick mark every this many degrees (just the lines, no numbers)
        local NUMBER_EVERY = 15             -- a taller tick WITH its own degree number every this many degrees

        local parent = UI.screenGui.Parent
        local old = parent and parent:FindFirstChild("DyserCompass")
        if old then old:Destroy() end
        local gui = Instance.new("ScreenGui")
        gui.Name = "DyserCompass"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.Enabled = false
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; gui.DisplayOrder = 2147482999
        pcall(function() gui.OnTopOfCoreBlur = true end)
        gui.Parent = OVERLAY

        -- everything (the strip and its pointer) sits inside this one holder, so moving the compass to another preset
        -- position only ever means moving this holder: nothing inside it needs to change.
        local holder = Instance.new("Frame", gui)
        holder.AnchorPoint = Vector2.new(0.5, 0); holder.Position = UDim2.new(0.5, 0, 0, 10)
        holder.Size = UDim2.fromOffset(STRIP_W, STRIP_H + 14); holder.BackgroundTransparency = 1

        local strip = Instance.new("Frame", holder)   -- the window the letters slide inside; nothing outside it is ever shown
        strip.Position = UDim2.fromOffset(0, 0); strip.Size = UDim2.fromOffset(STRIP_W, STRIP_H)
        strip.BackgroundColor3 = Color3.fromRGB(6, 9, 8); strip.BackgroundTransparency = 0.25
        strip.BorderSizePixel = 0; strip.ClipsDescendants = true
        local stripRound = Instance.new("UICorner", strip); stripRound.CornerRadius = UDim.new(0, 6)
        local stripStroke = Instance.new("UIStroke", strip)
        stripStroke.Color = UI.COLORS.accent; stripStroke.Thickness = 1; stripStroke.Transparency = 0.5

        local pointer = Instance.new("TextLabel", holder)   -- a small triangle right against the strip, marking the center
        pointer.AnchorPoint = Vector2.new(0.5, 0); pointer.Position = UDim2.new(0.5, 0, 0, STRIP_H - 1)
        pointer.Size = UDim2.fromOffset(12, 8); pointer.BackgroundTransparency = 1
        pointer.Font = Enum.Font.GothamBold; pointer.TextSize = 13; pointer.TextColor3 = UI.COLORS.accent; pointer.Text = "▲"

        -- a small digital readout to the left of the strip: just the heading as a number, updated every frame, the way a
        -- real compass shows the degree you are currently facing
        local heading = Instance.new("TextLabel", holder)
        heading.AnchorPoint = Vector2.new(1, 0); heading.Position = UDim2.new(0, -8, 0, 0)
        heading.Size = UDim2.fromOffset(54, STRIP_H); heading.BackgroundColor3 = Color3.fromRGB(6, 9, 8)
        heading.BackgroundTransparency = 0.25; heading.BorderSizePixel = 0
        local headingRound = Instance.new("UICorner", heading); headingRound.CornerRadius = UDim.new(0, 6)
        local headingStroke = Instance.new("UIStroke", heading)
        headingStroke.Color = UI.COLORS.accent; headingStroke.Thickness = 1; headingStroke.Transparency = 0.5
        heading.Font = Enum.Font.Code; heading.TextSize = 15; heading.TextColor3 = UI.COLORS.text; heading.Text = "000°"

        -- the eight main directions, each with its degree under the letter; every one is drawn three times (one turn to
        -- either side) so the strip never runs out of marks while you spin the camera around
        local DIRS = { { 0, "N" }, { 45, "NE" }, { 90, "E" }, { 135, "SE" }, { 180, "S" }, { 225, "SW" }, { 270, "W" }, { 315, "NW" } }
        local marks, ticks = {}, {}
        local function addMark(degree, turn)
            local group = Instance.new("Frame", strip)
            group.AnchorPoint = Vector2.new(0.5, 0.5); group.Size = UDim2.fromOffset(44, STRIP_H); group.BackgroundTransparency = 1
            for _, d in ipairs(DIRS) do
                if d[1] == degree then
                    local letter = Instance.new("TextLabel", group)
                    letter.Position = UDim2.fromOffset(0, 0); letter.Size = UDim2.new(1, 0, 0, 15); letter.BackgroundTransparency = 1
                    letter.Font = Enum.Font.Code; letter.TextSize = 13
                    letter.TextColor3 = (d[2] == "N") and Color3.fromRGB(255, 90, 90) or UI.COLORS.text
                    letter.Text = d[2]
                    local number = Instance.new("TextLabel", group)
                    number.Position = UDim2.fromOffset(0, 15); number.Size = UDim2.new(1, 0, 0, 10); number.BackgroundTransparency = 1
                    number.Font = Enum.Font.Code; number.TextSize = 9; number.TextColor3 = UI.COLORS.muted
                    number.Text = string.format("%03d", degree)
                end
            end
            marks[#marks + 1] = { frame = group, degree = degree + turn }
        end
        local function addTick(degree, turn, big)   -- a line at a degree that has no letter of its own; "big" ones also get a number
            local line = Instance.new("Frame", strip)
            line.AnchorPoint = Vector2.new(0.5, 0); line.Position = UDim2.fromOffset(0, big and 2 or 5)
            line.Size = UDim2.fromOffset(1, big and 9 or 5); line.BorderSizePixel = 0
            line.BackgroundColor3 = UI.COLORS.muted; line.BackgroundTransparency = big and 0.1 or 0.5
            ticks[#ticks + 1] = { frame = line, degree = degree + turn, y = big and 2 or 5 }
            if big then
                local number = Instance.new("TextLabel", strip)
                number.AnchorPoint = Vector2.new(0.5, 0); number.Position = UDim2.fromOffset(0, 12)
                number.Size = UDim2.fromOffset(26, 10); number.BackgroundTransparency = 1
                number.Font = Enum.Font.Code; number.TextSize = 9; number.TextColor3 = UI.COLORS.muted
                number.Text = string.format("%03d", degree % 360)
                ticks[#ticks + 1] = { frame = number, degree = degree + turn, y = 12 }
            end
        end
        for _, turn in ipairs({ -360, 0, 360 }) do
            for degree = 0, 355, TICK_EVERY do
                local isDirection = false
                for _, d in ipairs(DIRS) do if d[1] == degree then isDirection = true end end
                if isDirection then addMark(degree, turn) else addTick(degree, turn, degree % NUMBER_EVERY == 0) end
            end
        end

        gconnect(RunService.RenderStepped, function()
            if not gui.Enabled then return end
            local camera = workspace.CurrentCamera
            if not camera then return end
            local look = camera.CFrame.LookVector   -- 0° = facing -Z ("north"), growing clockwise toward +X ("east")
            local facing = math.deg(math.atan2(look.X, -look.Z)) % 360
            for _, entry in ipairs(marks) do entry.frame.Position = UDim2.new(0.5, (entry.degree - facing) * PX_PER_DEG, 0.5, 0) end
            for _, entry in ipairs(ticks) do entry.frame.Position = UDim2.new(0.5, (entry.degree - facing) * PX_PER_DEG, 0, entry.y) end
            heading.Text = string.format("%03d°", math.floor(facing + 0.5) % 360)
        end)

        -- preset positions: pick one in Settings > Compass Position instead of dragging it by hand
        local POSITIONS = {
            { "Top", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 10) },
            { "Bottom", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -(STRIP_H + 24)) },
        }
        Compass.holder = holder
        Compass.cornerIndex = 2 -- top-center; never joins the four corner panel stacks
        Compass.setPosition = function(i)
            -- The compass is restricted to the horizontal center: top or bottom only.
            if i == 1 then
                holder.AnchorPoint = Vector2.new(0.5, 0); holder.Position = UDim2.new(0.5, 0, 0, 10)
                Compass.cornerIndex = 2 -- top-center; used only for its minimized shortcut tile
            elseif i == 2 then
                holder.AnchorPoint = Vector2.new(0.5, 1); holder.Position = UDim2.new(0.5, 0, 1, -10)
                Compass.cornerIndex = 4 -- bottom-center; shortcut tile docks at bottom-right
            end
        end
        Compass.setVisible = function(on) gui.Enabled = on and true or false end
        -- closing the menu for good ("x" / Delete, which destroys the menu's own screenGui) removes the compass with it;
        -- minimizing the menu (its hotkey) leaves the compass exactly as it was
        Second.UI.screenGui.Destroying:Connect(function() gui:Destroy() end)
        Compass.gui = gui
    end)
    if not okCompass then warn("[Dyser] The compass could not be built: " .. tostring(errCompass)) end
    ctx.addCleanup(function() if Compass.gui then Compass.gui:Destroy() end end)

    -- Settings > Radar: an on / off switch and the range
    do
        local Settings = Nav and Nav.settingsTab
        if Settings and Radar.setVisible then
            Settings:AddSection("Radar")
            Settings:AddToggle({ Text = "Radar", Default = false, Callback = function(on) Radar.setVisible(on) end })   -- off until you switch it on
            Settings:AddDropdown({ Text = "Radar Position", Default = 1, Options = { "Top Right", "Top Left", "Bottom Right", "Bottom Left" },
                Callback = function(i) if Radar.setPosition then Radar.setPosition(i) end end })
            Settings:AddDropdown({ Text = "Radar Range", Default = 1,
                Options = { "Auto (all players)", "50 studs", "100 studs", "250 studs", "500 studs", "1000 studs", "2500 studs", "5000 studs", "10000 studs" },
                Callback = function(i) Radar.setRange(i) end })
            Settings:AddDropdown({ Text = "Radar Names", Default = 2, Options = { "Off", "Nearest 10", "All" },
                Callback = function(i) Radar.setNames(i) end })   -- names next to the dots
            Settings:AddToggle({ Text = "Radar List", Default = true, Callback = function(on) Radar.setList(on) end })   -- all players, with distances
            -- type a nickname (or a part of it): that player gets a big yellow dot and his name is always shown; empty = off
            Settings:AddInput({ Text = "Radar Target", Default = "", Callback = function(text) Radar.setTarget(text) end })
        end
    end

    -- Settings > Compass: an on / off switch
    do
        local Settings = Nav and Nav.settingsTab
        if Settings and Compass.setVisible then
            Settings:AddSection("Compass")
            Settings:AddToggle({ Text = "Compass", Default = false, Callback = function(on) Compass.setVisible(on) end })   -- off until you switch it on
            Settings:AddDropdown({ Text = "Compass Position", Default = 1, Options = { "Top", "Bottom" },
                Callback = function(i) if Compass.setPosition then Compass.setPosition(i) end end })
        end
    end

    local ChatWindow = { cornerIndex = 4 }   -- shared with the docking system below

    -- ── Settings > Server Chat: independent, movable-by-presets chat panel.
    -- It uses only TextChatService channels available to the local player.
    do
        local Settings = Nav and Nav.settingsTab
        local screen = Second.UI and Second.UI.screenGui
        if Settings and screen then
            local TextChatService = game:GetService("TextChatService")
            local Players = game:GetService("Players")
            local UI = Second.UI
            local COLORS = UI.COLORS
            local history, enabled = {}, false
            -- Keep the complete session history; the ScrollingFrame provides navigation through older messages.
            local selectedMode = "Here"
            local whisperTarget = ""
            local busy = false

            -- Separate ScreenGui: hiding/minimizing the main menu will NOT hide this panel.
            local chatGui = Instance.new("ScreenGui")
            chatGui.Name = "DyserServerChatOverlay"
            chatGui.ResetOnSpawn = false
            chatGui.IgnoreGuiInset = true
            chatGui.DisplayOrder = 2147483000
            chatGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
            chatGui.Enabled = true
            chatGui.Parent = OVERLAY

            local panel = Instance.new("Frame")
            panel.Name = "DyserServerChatPanel"
            panel.Visible = false
            panel.Size = UDim2.fromOffset(350, 260)
            panel.BackgroundColor3 = Color3.fromRGB(9, 12, 16)
            panel.BackgroundTransparency = 0.06
            panel.BorderSizePixel = 0
            panel.ZIndex = 800
            panel.Parent = chatGui
            local panelCorner = Instance.new("UICorner", panel)
            panelCorner.CornerRadius = UDim.new(0, 7)
            local panelStroke = Instance.new("UIStroke", panel)
            panelStroke.Color = COLORS.accent
            panelStroke.Thickness = 1.5
            panelStroke.Transparency = 0.02
            local panelGlow = Instance.new("UIStroke", panel)
            panelGlow.Name = "GreenGlow"
            panelGlow.Color = COLORS.accent
            panelGlow.Thickness = 5
            panelGlow.Transparency = 0.78

            local header = Instance.new("TextLabel")
            header.Name = "Header"
            header.BackgroundColor3 = Color3.fromRGB(10, 25, 18)
            header.BackgroundTransparency = 0.02
            header.BorderSizePixel = 0
            header.Size = UDim2.new(1, 0, 0, 28)
            header.Font = Enum.Font.GothamBold
            header.Text = "  DYSERREALM  /  SERVER CHAT"
            header.TextColor3 = COLORS.accent
            header.TextSize = 11
            header.TextXAlignment = Enum.TextXAlignment.Left
            header.ZIndex = 801
            header.Parent = panel
            local headerCorner = Instance.new("UICorner", header)
            headerCorner.CornerRadius = UDim.new(0, 7)
            local headerLine = Instance.new("Frame", header)
            headerLine.Name = "AccentLine"
            headerLine.BorderSizePixel = 0
            headerLine.BackgroundColor3 = COLORS.accent
            headerLine.Position = UDim2.new(0, 0, 1, -2)
            headerLine.Size = UDim2.new(1, 0, 0, 2)
            headerLine.ZIndex = 809

            local minimized = false
            local savedPanelSize = panel.Size
            local minimizeButton = Instance.new("TextButton")
            minimizeButton.Name = "Minimize"
            minimizeButton.AnchorPoint = Vector2.new(1, 0.5)
            minimizeButton.Position = UDim2.new(1, -5, 0.5, 0)
            minimizeButton.Size = UDim2.fromOffset(22, 19)
            minimizeButton.BackgroundColor3 = Color3.fromRGB(30, 39, 47)
            minimizeButton.BorderSizePixel = 0
            minimizeButton.Font = Enum.Font.GothamBold
            minimizeButton.Text = "—"
            minimizeButton.TextSize = 12
            minimizeButton.TextColor3 = COLORS.text
            minimizeButton.ZIndex = 810
            minimizeButton.Parent = header
            local minimizeCorner = Instance.new("UICorner", minimizeButton)
            minimizeCorner.CornerRadius = UDim.new(0, 3)

            local list = Instance.new("ScrollingFrame")
            list.Name = "Messages"
            list.BackgroundTransparency = 1
            list.BorderSizePixel = 0
            list.Position = UDim2.fromOffset(7, 82)
            list.Size = UDim2.new(1, -14, 1, -130)
            list.ScrollBarThickness = 3
            list.ScrollBarImageColor3 = COLORS.accent
            list.CanvasSize = UDim2.new()
            list.AutomaticCanvasSize = Enum.AutomaticSize.Y
            list.ScrollingDirection = Enum.ScrollingDirection.Y
            list.ZIndex = 801
            list.Parent = panel
            local layout = Instance.new("UIListLayout", list)
            layout.Padding = UDim.new(0, 3)
            layout.SortOrder = Enum.SortOrder.LayoutOrder

            local compose = Instance.new("Frame", panel)
            compose.Name = "Compose"
            compose.BackgroundColor3 = Color3.fromRGB(10, 24, 18)
            compose.BorderSizePixel = 0
            compose.Position = UDim2.new(0, 7, 1, -42)
            compose.Size = UDim2.new(1, -14, 0, 34)
            compose.ZIndex = 802
            local composeCorner = Instance.new("UICorner", compose)
            composeCorner.CornerRadius = UDim.new(0, 5)
            local composeStroke = Instance.new("UIStroke", compose)
            composeStroke.Color = COLORS.accent
            composeStroke.Thickness = 1
            composeStroke.Transparency = 0.48

            local input = Instance.new("TextBox", compose)
            input.Name = "MessageInput"
            input.BackgroundTransparency = 1
            input.Position = UDim2.fromOffset(7, 0)
            input.Size = UDim2.new(1, -112, 1, 0)
            input.Font = Enum.Font.Gotham
            input.TextSize = 11
            input.TextColor3 = COLORS.text
            input.PlaceholderColor3 = COLORS.muted
            input.PlaceholderText = "Write a message..."
            input.Text = ""
            input.ClearTextOnFocus = false
            input.TextXAlignment = Enum.TextXAlignment.Left
            input.ZIndex = 803

            local emojiButton = Instance.new("TextButton", compose)
            emojiButton.Name = "EmojiPickerButton"
            emojiButton.AnchorPoint = Vector2.new(1, 0.5)
            emojiButton.Position = UDim2.new(1, -62, 0.5, 0)
            emojiButton.Size = UDim2.fromOffset(25, 25)
            emojiButton.BackgroundColor3 = Color3.fromRGB(20, 42, 30)
            emojiButton.BorderSizePixel = 0
            emojiButton.Font = Enum.Font.Gotham
            emojiButton.Text = "☺"
            emojiButton.TextSize = 17
            emojiButton.TextColor3 = COLORS.accent
            emojiButton.ZIndex = 804
            local emojiButtonCorner = Instance.new("UICorner", emojiButton)
            emojiButtonCorner.CornerRadius = UDim.new(0, 4)

            local send = Instance.new("TextButton", compose)
            send.Name = "Send"
            send.AnchorPoint = Vector2.new(1, 0.5)
            send.Position = UDim2.new(1, -4, 0.5, 0)
            send.Size = UDim2.fromOffset(54, 26)
            send.BackgroundColor3 = COLORS.accent
            send.BorderSizePixel = 0
            send.Font = Enum.Font.GothamBold
            send.Text = "SEND"
            send.TextSize = 10
            send.TextColor3 = Color3.fromRGB(8, 13, 10)
            send.ZIndex = 804
            local sendCorner = Instance.new("UICorner", send)
            sendCorner.CornerRadius = UDim.new(0, 4)

            local emojiPicker = Instance.new("Frame", panel)
            emojiPicker.Name = "EmojiPicker"
            emojiPicker.Visible = false
            emojiPicker.Position = UDim2.new(0, 7, 1, -174)
            emojiPicker.Size = UDim2.fromOffset(190, 124)
            emojiPicker.BackgroundColor3 = Color3.fromRGB(9, 20, 14)
            emojiPicker.BorderSizePixel = 0
            emojiPicker.ZIndex = 820
            local emojiPickerCorner = Instance.new("UICorner", emojiPicker)
            emojiPickerCorner.CornerRadius = UDim.new(0, 5)
            local emojiPickerStroke = Instance.new("UIStroke", emojiPicker)
            emojiPickerStroke.Color = COLORS.accent
            emojiPickerStroke.Thickness = 1.2
            emojiPickerStroke.Transparency = 0.08
            local emojiGrid = Instance.new("UIGridLayout", emojiPicker)
            emojiGrid.CellSize = UDim2.fromOffset(29, 29)
            emojiGrid.CellPadding = UDim2.fromOffset(2, 2)
            emojiGrid.SortOrder = Enum.SortOrder.LayoutOrder
            local basicEmojis = {"😀","😁","😂","🤣","😊","😍","😎","😭","😡","👍","👎","❤️","🔥","🎉","💀","🙏","👏","🤔","😴","✨"}
            local function insertEmoji(emoji)
                local before = input.Text
                local cursor = input.CursorPosition
                if cursor < 1 then cursor = #before + 1 end
                local left = before:sub(1, cursor - 1)
                local right = before:sub(cursor)
                input.Text = left .. emoji .. right
                input.CursorPosition = #left + #emoji + 1
                input:CaptureFocus()
                emojiPicker.Visible = false
            end
            for index, emoji in ipairs(basicEmojis) do
                local choice = Instance.new("TextButton", emojiPicker)
                choice.Name = "Emoji_" .. tostring(index)
                choice.LayoutOrder = index
                choice.BackgroundColor3 = Color3.fromRGB(17, 34, 24)
                choice.BorderSizePixel = 0
                choice.Font = Enum.Font.Gotham
                choice.Text = emoji
                choice.TextSize = 17
                choice.TextColor3 = COLORS.text
                choice.ZIndex = 821
                local choiceCorner = Instance.new("UICorner", choice)
                choiceCorner.CornerRadius = UDim.new(0, 3)
                choice.MouseButton1Click:Connect(function() insertEmoji(emoji) end)
            end
            emojiButton.MouseButton1Click:Connect(function()
                emojiPicker.Visible = not emojiPicker.Visible
            end)

            -- Roblox-style channel tabs: All, Team and Whisper.
            local tabHolder = Instance.new("Frame", panel)
            tabHolder.Name = "ChatTabs"
            tabHolder.BackgroundTransparency = 1
            tabHolder.Position = UDim2.fromOffset(7, 31)
            tabHolder.Size = UDim2.new(1, -14, 0, 23)
            tabHolder.ZIndex = 805

            local tabButtons = {}
            local function makeTab(name, x, width)
                local button = Instance.new("TextButton", tabHolder)
                button.Name = name .. "Tab"
                button.Position = UDim2.fromOffset(x, 0)
                button.Size = UDim2.fromOffset(width, 22)
                button.BackgroundColor3 = Color3.fromRGB(22, 29, 36)
                button.BorderSizePixel = 0
                button.Font = Enum.Font.GothamBold
                button.Text = string.upper(name)
                button.TextSize = 9
                button.TextColor3 = COLORS.muted
                button.ZIndex = 806
                local round = Instance.new("UICorner", button)
                round.CornerRadius = UDim.new(0, 4)
                tabButtons[name] = button
                return button
            end
            makeTab("Here", 0, 58)
            makeTab("Team", 62, 58)
            makeTab("Whisper", 124, 76)

            local targetInput = Instance.new("TextBox", panel)
            targetInput.Name = "WhisperTarget"
            targetInput.Position = UDim2.fromOffset(7, 57)
            targetInput.Size = UDim2.new(1, -14, 0, 21)
            targetInput.BackgroundColor3 = Color3.fromRGB(22, 29, 36)
            targetInput.BorderSizePixel = 0
            targetInput.Font = Enum.Font.Gotham
            targetInput.TextSize = 9
            targetInput.TextColor3 = COLORS.text
            targetInput.PlaceholderColor3 = COLORS.muted
            targetInput.PlaceholderText = "Roblox username for whisper"
            targetInput.Text = ""
            targetInput.ClearTextOnFocus = false
            targetInput.ZIndex = 805
            local targetCorner = Instance.new("UICorner", targetInput)
            targetCorner.CornerRadius = UDim.new(0, 4)
            targetInput.Visible = false

            local redraw -- forward declaration used by addMessage
            local function formatChatTime(timestamp)
                local dateTime = timestamp
                if typeof(dateTime) ~= "DateTime" then
                    dateTime = DateTime.now()
                end
                local ok, value = pcall(function()
                    return dateTime:FormatLocalTime("HH:mm", "en-us")
                end)
                if ok and type(value) == "string" then return value end
                return os.date("%H:%M")
            end

            local function escapeRichText(value)
                value = tostring(value or "")
                value = value:gsub("&", "&amp;")
                value = value:gsub("<", "&lt;")
                value = value:gsub(">", "&gt;")
                value = value:gsub('"', "&quot;")
                return value
            end

            local function getChatNameColor(userId)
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

