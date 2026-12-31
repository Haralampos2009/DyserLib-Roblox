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
local THIRD_URL = "https://raw.githubusercontent.com/Haralampos2009/DyserLib-Roblox/refs/heads/main/Three/Moduls%20Three%20D.lua"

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
            local cornerIndex = 4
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

            -- ── Window behaviour: menu colors, smooth drag with drop zones, stretching the height ──
            -- (in its own function so it does not use up the local registers of the block above)
            local positionPanel, syncVisible, setWithMenu, stopWindow
            ;(function()
                local RunService = game:GetService("RunService")
                local TweenService = game:GetService("TweenService")
                local MARGIN, TOP, MIN_H, HEAD = 8, 58, 220, 28   -- TOP keeps clear of Roblox's own top bar
                local chatHeight, withMenu = 260, true
                local drag, resize, lastLook = nil, nil, nil
                local connections = {}
                local function connect(signal, fn) table.insert(connections, signal:Connect(fn)) end

                local function viewport()
                    local v = chatGui.AbsoluteSize
                    return (v.X > 0 and v.Y > 0) and v or Vector2.new(1280, 720)
                end
                local function width() return math.min(350, viewport().X - 16) end
                local function height() return math.clamp(chatHeight, MIN_H, math.max(MIN_H, viewport().Y - TOP - MARGIN)) end
                local function shownHeight() return minimized and HEAD or height() end
                -- top-left point of the panel in corner 1..4
                local function cornerPoint(i)
                    local v, w, h = viewport(), width(), shownHeight()
                    local x = (i == 1 or i == 3) and MARGIN or (v.X - w - MARGIN)
                    local y = (i <= 2) and TOP or (v.Y - h - MARGIN)
                    return Vector2.new(x, y)
                end
                local anchors = { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) }
                local function place(i)   -- anchored to its corner, so minimizing keeps it there
                    local a, p = anchors[i], cornerPoint(i)
                    panel.AnchorPoint = a
                    panel.Position = UDim2.fromOffset(p.X + a.X * width(), p.Y + a.Y * shownHeight())
                end
                positionPanel = function()
                    if not panel.Parent or drag then return end
                    panel.Size = UDim2.fromOffset(width(), shownHeight())
                    place(cornerIndex)
                end

                -- ── the 4 places the window can be dropped into (shown while dragging) ──
                local zones = {}
                for i, name in ipairs({ "Top Left", "Top Right", "Bottom Left", "Bottom Right" }) do
                    local zone = Instance.new("TextLabel")
                    zone.Name = "DropZone" .. i
                    zone.Visible = false
                    zone.BorderSizePixel = 0
                    zone.BackgroundTransparency = 0.85
                    zone.Font = Enum.Font.GothamBold
                    zone.TextSize = 13
                    zone.Text = name
                    zone.ZIndex = 700
                    zone.Parent = chatGui
                    Instance.new("UICorner", zone).CornerRadius = UDim.new(0, 8)
                    local edge = Instance.new("UIStroke", zone)
                    edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                    zones[i] = { frame = zone, edge = edge }
                end
                local function nearestCorner(point)
                    local best, bestDistance = 1, math.huge
                    for i = 1, 4 do
                        local d = (cornerPoint(i) - point).Magnitude
                        if d < bestDistance then best, bestDistance = i, d end
                    end
                    return best
                end
                local function showZones(active)   -- active = highlighted corner, nil = hide all
                    for i, z in ipairs(zones) do
                        z.frame.Visible = active ~= nil
                        if active then
                            local p, chosen = cornerPoint(i), i == active
                            z.frame.Position = UDim2.fromOffset(p.X, p.Y)
                            z.frame.Size = UDim2.fromOffset(width(), shownHeight())
                            z.frame.BackgroundColor3 = COLORS.accent
                            z.frame.TextColor3 = COLORS.accent
                            z.frame.BackgroundTransparency = chosen and 0.65 or 0.9
                            z.edge.Color = COLORS.accent
                            z.edge.Thickness = chosen and 2.5 or 1
                            z.edge.Transparency = chosen and 0 or 0.5
                        end
                    end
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
                        if minimized or drag then return end
                        if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
                        local top = panel.AbsolutePosition.Y - chatGui.AbsolutePosition.Y
                        local x = panel.AbsolutePosition.X - chatGui.AbsolutePosition.X
                        resize = { input = i, start = i.Position.Y, h = height(), top = top, atTop = atTop }
                        panel.AnchorPoint = Vector2.new(0, 0)
                        panel.Position = UDim2.fromOffset(x, top)
                    end)
                    return mark
                end
                local topMark, bottomMark = makeGrip("GripTop", true), makeGrip("GripBottom", false)

                -- ── input ──
                connect(header.InputBegan, function(i)
                    if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
                    if resize then return end
                    local from = panel.AbsolutePosition - chatGui.AbsolutePosition
                    panel.AnchorPoint = Vector2.new(0, 0)
                    panel.Position = UDim2.fromOffset(from.X, from.Y)
                    drag = { input = i, start = i.Position, from = from, target = from, now = from }
                    showZones(nearestCorner(from))
                end)
                connect(UserInputService.InputChanged, function(i)
                    local moved = i.UserInputType == Enum.UserInputType.MouseMovement
                    if drag and (moved or i == drag.input) then
                        local v, d = viewport(), i.Position - drag.start
                        drag.target = Vector2.new(
                            math.clamp(drag.from.X + d.X, 0, math.max(0, v.X - width())),
                            math.clamp(drag.from.Y + d.Y, 0, math.max(0, v.Y - shownHeight())))
                    elseif resize and (moved or i == resize.input) then
                        local dy, v = i.Position.Y - resize.start, viewport()
                        if resize.atTop then   -- the bottom edge stays where it is
                            local bottom = resize.top + resize.h
                            chatHeight = math.clamp(resize.h - dy, MIN_H, math.max(MIN_H, bottom - MARGIN))
                            panel.Position = UDim2.fromOffset(panel.Position.X.Offset, bottom - chatHeight)
                        else
                            chatHeight = math.clamp(resize.h + dy, MIN_H, math.max(MIN_H, v.Y - resize.top - MARGIN))
                        end
                        panel.Size = UDim2.fromOffset(width(), chatHeight)
                    end
                end)
                connect(UserInputService.InputEnded, function(i)
                    local mouse = i.UserInputType == Enum.UserInputType.MouseButton1
                    if drag and (mouse or i == drag.input) then
                        cornerIndex = nearestCorner(drag.target)
                        drag = nil
                        showZones(nil)
                        local goal = cornerPoint(cornerIndex)
                        local tween = TweenService:Create(panel, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                            { Position = UDim2.fromOffset(goal.X, goal.Y) })
                        tween.Completed:Connect(function(state)
                            if state == Enum.PlaybackState.Completed and not drag and not resize then place(cornerIndex) end
                        end)
                        tween:Play()
                    elseif resize and (mouse or i == resize.input) then
                        resize = nil
                        positionPanel()
                    end
                end)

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

                syncVisible = function()
                    panel.Visible = enabled and (not withMenu or screen.Enabled)
                    if not panel.Visible then drag, resize = nil, nil; showZones(nil) end
                end
                setWithMenu = function(on) withMenu = on; syncVisible(); positionPanel() end
                connect(screen:GetPropertyChangedSignal("Enabled"), function() syncVisible(); positionPanel() end)
                connect(chatGui:GetPropertyChangedSignal("AbsoluteSize"), function() positionPanel() end)
                connect(list.ChildAdded, function() lastLook = nil end)   -- paint new rows

                connect(RunService.RenderStepped, function(dt)
                    if not panel.Visible then return end
                    if drag then
                        drag.now = drag.now:Lerp(drag.target, 1 - math.exp(-dt * 16))
                        panel.Position = UDim2.fromOffset(drag.now.X, drag.now.Y)
                        showZones(nearestCorner(drag.target))
                    end
                    topMark.Parent.Visible, bottomMark.Parent.Visible = not minimized, not minimized
                    local look = hex(COLORS.accent) .. hex(COLORS.windowBg) .. hex(COLORS.panel) .. hex(COLORS.panel2)
                        .. hex(COLORS.text) .. selectedMode
                    if look ~= lastLook then lastLook = look; paint() end
                end)

                stopWindow = function()
                    for _, c in ipairs(connections) do c:Disconnect() end
                    table.clear(connections)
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
                enabled = on == true
                syncVisible()
                if enabled then
                    positionPanel()
                    redraw()
                    if #history == 0 then addMessage("DYSERREALM", "Use HERE for this server, or GLOBAL to open Roblox’s official cross-server chat (when available).", true, "INFO") end
                end
            end })
            Settings:AddToggle({ Text = "Hide Chat With Menu", Default = true, Callback = function(on) setWithMenu(on == true) end })
            Settings:AddDropdown({ Text = "Chat Panel Position", Default = 4,
                Options = { "Top Left", "Top Right", "Bottom Left", "Bottom Right" },
                Callback = function(i) cornerIndex = math.clamp(tonumber(i) or 4, 1, 4); positionPanel() end })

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
        local positions = {}
        -- Track dimensions as well as positions: Radar and PlayerWindow can
        -- grow/shrink when their contents change without moving their roots.
        local panelSizes = {}
        local panelCorners = {}
        -- Stable logical order prevents a running tween from changing the
        -- insertion order when the user starts another drag immediately.
        local panelOrder = {}
        local panelTweens = {}
        -- Minimized panels are represented by compact, clickable thumbnails.
        local minimizedPanels = {}
        local miniButtons = {}

        local GuiService = game:GetService("GuiService")
        local function screenGuiOf(frame)
            return frame and frame:FindFirstAncestorWhichIsA("ScreenGui") or nil
        end
        -- Every panel gui ignores the top-bar inset. AbsolutePosition and input.Position do not start at the
        -- corner of such a gui, so both are converted to real screen pixels (measured from PanelDockOverlay).
        local previewGui
        local function viewport()
            local v = previewGui.AbsoluteSize
            return (v.X > 0 and v.X or 800), (v.Y > 0 and v.Y or 600)
        end
        local function screenPos(object) return object.AbsolutePosition - previewGui.AbsolutePosition end
        local function inputPos(input) return Vector2.new(input.Position.X, input.Position.Y) - previewGui.AbsolutePosition end
        local function guiOrigin() return Vector2.new(0, 0) end

        -- Panels can belong to different ScreenGuis, some with IgnoreGuiInset
        -- enabled and some without it. Use one shared safe top edge for a whole
        -- stack so mixed panels never tuck underneath Roblox's top bar.
        local function stackTopInset(stack, extraFrame)
            local top = 0
            if extraFrame and extraFrame.Parent then
                top = math.max(top, guiOrigin(extraFrame).Y)
            end
            for _, panel in ipairs(stack) do
                if panel and panel.Parent then
                    top = math.max(top, guiOrigin(panel).Y)
                end
            end
            return top
        end

        local function getPanels()
            local panels = {
                { frame=Radar.holder, kind="radar", corner=Radar.cornerIndex, enabled=Radar.holder and Radar.holder.Visible and Radar.gui and Radar.gui.Enabled },
                { frame=StatsWindow.frame, kind="stats", corner=StatsWindow.cornerIndex, enabled=StatsWindow.frame and StatsWindow.frame.Visible and StatsWindow.gui and StatsWindow.gui.Enabled },
                { frame=PlayerWindow.frame, kind="player", corner=PlayerWindow.cornerIndex, enabled=PlayerWindow.frame and PlayerWindow.frame.Visible },
                { frame=Compass.holder, kind="compass", corner=Compass.cornerIndex, enabled=Compass.holder and Compass.holder.Visible and Compass.gui and Compass.gui.Enabled },
            }
            local out = {}
            for _, item in ipairs(panels) do
                if item.enabled and item.frame and item.frame.Parent and not minimizedPanels[item.frame] then
                    out[#out+1] = item
                end
            end
            return out
        end

        -- x/y are absolute screen coordinates. Apply a delta to the frame's
        -- own ScreenGui coordinate space so IgnoreGuiInset differences cannot
        -- shift the preview or the committed panel away from the real slot.
        local function setPixelPosition(frame, x, y)
            frame.AnchorPoint = Vector2.new(0, 0)
            local current = screenPos(frame)
            local pos = frame.Position
            local dx, dy = x - current.X, y - current.Y
            frame.Position = UDim2.new(pos.X.Scale, pos.X.Offset + dx,
                pos.Y.Scale, pos.Y.Offset + dy)
            positions[frame] = Vector2.new(x, y)
        end

        local function clampPosition(frame, x, y)
            local width, height = viewport()
            local size = frame.AbsoluteSize
            return math.clamp(x, 0, math.max(0, width-size.X)),
                   math.clamp(y, 0, math.max(0, height-size.Y))
        end

        local function isInteractiveAt(frame, x, y, kind)
            if kind == "radar" then
                -- The radar itself is the click-to-minimize and drag surface.
                local handle = Radar.dragHandle
                if not handle or not handle.Parent then return true end
                local p, size = screenPos(handle), handle.AbsoluteSize
                return not (x >= p.X and x <= p.X + size.X and y >= p.Y and y <= p.Y + size.Y)
            elseif kind == "player" then
                -- Keep PlayerWindow fields usable; only its title bar starts a move.
                local handle = PlayerWindow.dragHandle
                if not handle or not handle.Parent then return true end
                local p, size = screenPos(handle), handle.AbsoluteSize
                return not (x >= p.X and x <= p.X + size.X and y >= p.Y and y <= p.Y + size.Y)
            end
            for _, obj in ipairs(frame:GetDescendants()) do
                if (obj:IsA("GuiButton") or obj:IsA("TextBox") or obj:IsA("ScrollingFrame")) and obj.Visible then
                    local p, size = screenPos(obj), obj.AbsoluteSize
                    if x >= p.X and x <= p.X + size.X and y >= p.Y and y <= p.Y + size.Y then return true end
                end
            end
            return false
        end

        -- Four corner anchors, with vertical stacks growing inward from each corner.
        local STACK_GAP = 8
        local SIDE = 14   -- distance from the left / right edge, the same for every panel
        local PREVIEW_COLOR = Color3.fromRGB(255, 215, 0)
        -- A dedicated top-layer ScreenGui keeps the yellow preview visible
        -- above panels that live in separate ScreenGuis with higher DisplayOrder.
        previewGui = Instance.new("ScreenGui")
        previewGui.Name = "PanelDockOverlay"
        previewGui.ResetOnSpawn = false
        previewGui.IgnoreGuiInset = true
        previewGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        previewGui.DisplayOrder = 2147483647
        pcall(function() previewGui.OnTopOfCoreBlur = true end)
        previewGui.Parent = OVERLAY

        local preview = Instance.new("Frame")
        preview.Name = "PanelDockPreview"
        preview.BackgroundColor3 = PREVIEW_COLOR
        preview.BackgroundTransparency = 0.78
        preview.BorderSizePixel = 0
        preview.Visible = false
        preview.Active = false
        preview.Selectable = false
        preview.ZIndex = 9998
        preview.Parent = previewGui
        local previewCorner = Instance.new("UICorner")
        previewCorner.CornerRadius = UDim.new(0, 7)
        previewCorner.Parent = preview
        local previewStroke = Instance.new("UIStroke")
        previewStroke.Color = PREVIEW_COLOR
        previewStroke.Thickness = 3
        previewStroke.Transparency = 0.05
        previewStroke.Parent = preview
        local TweenService = game:GetService("TweenService")
        local previewTween = TweenService:Create(previewStroke,
            TweenInfo.new(0.42, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
            { Transparency = 0.72, Thickness = 5 })
        previewTween:Play()

        local cornerPanels, reflowCorner, rebalanceOverflow, setPanelCorner

        local function panelLabel(frame)
            if frame == Radar.holder then return "RADAR" end
            if frame == StatsWindow.frame then return "STATS" end
            if frame == PlayerWindow.frame then return "PLAYER" end
            if frame == Compass.holder then return "COMPASS" end
            return "PANEL"
        end

        local function panelGlyph(frame)
            if frame == Radar.holder then return "◉" end
            if frame == StatsWindow.frame then return "▥" end
            if frame == PlayerWindow.frame then return "♙" end
            if frame == Compass.holder then return "✥" end
            return "□"
        end

        local MINI_EDGE = 10
        local MINI_GAP = 8
        local miniDrag = nil   -- the minimized tile that is being dragged

        -- Minimized tiles reserve real space in the same corner stack as panels.
        -- The top-layer thumbnail GUI must never cover a live window.
        local function miniStackHeight(cornerIndex)
            local entries = {}
            for panel, mini in pairs(minimizedPanels) do
                if mini and mini.Parent and (panelCorners[panel] or 1) == cornerIndex then
                    entries[#entries + 1] = mini
                end
            end
            local total = 0
            for _, mini in ipairs(entries) do total = total + mini.AbsoluteSize.Y end
            if #entries > 1 then total = total + (#entries - 1) * MINI_GAP end
            return total, #entries
        end

        local function layoutMiniThumbnails()
            local screenWidth, screenHeight = viewport()
            local edge = MINI_EDGE
            local preferredGap = MINI_GAP
            local perCorner = { {}, {}, {}, {} }
            for panel, mini in pairs(minimizedPanels) do
                if mini and mini.Parent then
                    local corner = panelCorners[panel] or 1
                    table.insert(perCorner[corner], { panel=panel, mini=mini })
                end
            end

            for corner = 1, 4 do
                local entries = perCorner[corner]
                table.sort(entries, function(a, b)
                    return (panelOrder[a.panel] or 0) < (panelOrder[b.panel] or 0)
                end)

                local totalHeight = 0
                for _, entry in ipairs(entries) do
                    totalHeight = totalHeight + entry.mini.AbsoluteSize.Y
                end
                local availableHeight = math.max(0, screenHeight - edge * 2)
                local gap = preferredGap
                if #entries > 1 then
                    gap = math.min(preferredGap,
                        math.max(0, (availableHeight - totalHeight) / (#entries - 1)))
                end

                local tileWidth = (#entries > 0) and entries[1].mini.AbsoluteSize.X or 116
                local x = (corner == 1 or corner == 3)
                    and edge or math.max(edge, screenWidth - edge - tileWidth)
                x = math.clamp(x, edge, math.max(edge, screenWidth - edge - tileWidth))
                local cursor = (corner <= 2) and edge or (screenHeight - edge)

                for _, entry in ipairs(entries) do
                    local mini = entry.mini
                    local miniHeight = mini.AbsoluteSize.Y
                    local y
                    if corner <= 2 then
                        y = cursor
                        cursor = cursor + miniHeight + gap
                    else
                        y = cursor - miniHeight
                        cursor = y - gap
                    end
                    -- If the screen is shorter than the combined tiles, keep
                    -- each tile on-screen; the adaptive gap becomes zero.
                    y = math.clamp(y, edge, math.max(edge, screenHeight - edge - miniHeight))
                    if not (miniDrag and miniDrag.mini == mini) then mini.Position = UDim2.fromOffset(x, y) end
                end
            end
        end

        -- A thumbnail is a live shortcut, not a second on/off switch. Minimizing
        -- only hides the visual frame; it deliberately leaves its ScreenGui and
        -- the Settings toggle enabled so restoring it never requires reopening it.
        local function miniStatus(frame)
            if frame == Radar.holder then
                return tostring(math.max(0, #Players:GetPlayers() - 1)) .. " PLAYERS"
            elseif frame == PlayerWindow.frame then
                local character = Players.LocalPlayer and Players.LocalPlayer.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                return humanoid and ("HP " .. tostring(math.floor(humanoid.Health + 0.5))) or "PLAYER INFO"
            elseif frame == Compass.holder then
                local camera = workspace.CurrentCamera
                if camera then
                    local look = camera.CFrame.LookVector
                    local degrees = (math.deg(math.atan2(look.X, -look.Z)) + 360) % 360
                    local directions = {"N", "NE", "E", "SE", "S", "SW", "W", "NW"}
                    return directions[(math.floor((degrees + 22.5) / 45) % 8) + 1]
                end
                return "DIRECTION"
            elseif frame == StatsWindow.frame then
                -- Reuse the values already rendered by the real stats panel.
                for _, object in ipairs(frame:GetDescendants()) do
                    if object:IsA("TextLabel") and object.Visible then
                        local value = tostring(object.Text or "")
                        if value:find("FPS") or value:find("ms") or value:find("MB") then
                            return value:gsub("%s+", " "):sub(1, 24)
                        end
                    end
                end
                return "LIVE STATS"
            end
            return "TAP TO RESTORE"
        end

        local function minimizePanel(frame)
            if not frame or not frame.Parent or minimizedPanels[frame] then return end
            local corner = panelCorners[frame] or 1
            local mini = Instance.new("TextButton")
            mini.Name = "DyserMini_" .. panelLabel(frame)
            mini.Size = UDim2.fromOffset(116, 42)
            mini.BackgroundColor3 = Color3.fromRGB(35, 38, 46)
            mini.BackgroundTransparency = 0.08
            mini.BorderSizePixel = 0
            mini.Text = panelGlyph(frame) .. "  " .. panelLabel(frame)
            mini.TextColor3 = Color3.fromRGB(255, 225, 90)
            mini.TextSize = 12
            mini.Font = Enum.Font.GothamBold
            mini.TextYAlignment = Enum.TextYAlignment.Top
            mini.TextXAlignment = Enum.TextXAlignment.Center
            mini.AutoButtonColor = true
            mini.ZIndex = 10000
            mini.Parent = previewGui
            local round = Instance.new("UICorner")
            round.CornerRadius = UDim.new(0, 7)
            round.Parent = mini
            local stroke = Instance.new("UIStroke")
            stroke.Color = Color3.fromRGB(255, 215, 0)
            stroke.Thickness = 1.5
            stroke.Parent = mini
            local status = Instance.new("TextLabel")
            status.Name = "LiveStatus"
            status.BackgroundTransparency = 1
            status.Position = UDim2.fromOffset(4, 21)
            status.Size = UDim2.new(1, -8, 0, 15)
            status.Font = Enum.Font.Gotham
            status.TextSize = 10
            status.TextColor3 = Color3.fromRGB(205, 211, 222)
            status.Text = miniStatus(frame)
            status.TextTruncate = Enum.TextTruncate.AtEnd
            status.ZIndex = mini.ZIndex + 1
            status.Parent = mini
            minimizedPanels[frame] = mini
            miniButtons[frame] = nil
            frame:SetAttribute("Minimized", true)
            frame.Visible = false
            -- The tile now occupies the edge slot; live panels reflow inward.
            layoutMiniThumbnails()
            reflowCorner(corner)
            rebalanceOverflow()
            layoutMiniThumbnails()
            local function restore()
                if not frame or not frame.Parent then
                    mini:Destroy()
                    minimizedPanels[frame] = nil
                    return
                end
                minimizedPanels[frame] = nil
                mini:Destroy()
                frame:SetAttribute("Minimized", nil)
                frame.Visible = true
                layoutMiniThumbnails()
                local targetCorner = panelCorners[frame] or corner
                local nextOrder = 1
                for _, other in ipairs(cornerPanels(targetCorner, frame)) do
                    nextOrder = math.max(nextOrder, (panelOrder[other] or 0) + 1)
                end
                panelOrder[frame] = nextOrder
                reflowCorner(targetCorner)
                rebalanceOverflow()
                layoutMiniThumbnails()
            end
            -- drag = move the tile to another corner; a click without moving = open the panel
            mini.InputBegan:Connect(function(input)
                if miniDrag or (input.UserInputType ~= Enum.UserInputType.MouseButton1
                    and input.UserInputType ~= Enum.UserInputType.Touch) then return end
                miniDrag = { mini = mini, panel = frame, input = input, restore = restore,
                    start = inputPos(input), origin = screenPos(mini) }
            end)
        end

        local function cornerAnchor(frame, index)
            local width, height = viewport()
            local size = frame.AbsoluteSize
            local origin = guiOrigin(frame)
            local minY = origin.Y
            local minX = SIDE
            local maxX = math.max(0, width - size.X - SIDE)
            local maxY = math.max(minY, height - size.Y)
            if index == 1 then return Vector2.new(minX, minY) end       -- top-left
            if index == 2 then return Vector2.new(maxX, minY) end    -- top-right
            if index == 3 then return Vector2.new(minX, maxY) end       -- bottom-left
            return Vector2.new(maxX, maxY)                           -- bottom-right
        end

        local function nearestCornerIndex(frame, x, y)
            local current = Vector2.new(x, y)
            local bestIndex, bestDistance = 1, math.huge
            for i = 1, 4 do
                local corner = cornerAnchor(frame, i)
                local distance = (current-corner).Magnitude
                if distance < bestDistance then bestIndex, bestDistance = i, distance end
            end
            return bestIndex
        end

        local function rectOverlaps(x, y, size, other, gap)
            local p, z = screenPos(other), other.AbsoluteSize
            return x < p.X + z.X + gap and x + size.X + gap > p.X
                and y < p.Y + z.Y + gap and y + size.Y + gap > p.Y
        end

        -- Phone-style insertion: drop above/below a panel to insert it there;
        -- the rest of that corner stack shifts smoothly to make room.
        cornerPanels = function(cornerIndex, draggedFrame)
            local result = {}
            for _, item in ipairs(getPanels()) do
                local other = item.frame
                if other ~= Compass.holder and other ~= draggedFrame and other.Parent then
                    -- Corner membership is persistent. Re-inferring it from the
                    -- current position fails for long stacks that extend toward
                    -- the opposite edge of the screen.
                    local assignedCorner = panelCorners[other]
                    if not assignedCorner then
                        local pos = screenPos(other)
                        assignedCorner = nearestCornerIndex(other, pos.X, pos.Y)
                        panelCorners[other] = assignedCorner
                    end
                    if assignedCorner == cornerIndex then
                        result[#result+1] = other
                    end
                end
            end
            local fromTop = cornerIndex <= 2
            table.sort(result, function(a, b)
                local orderA, orderB = panelOrder[a], panelOrder[b]
                if orderA ~= nil and orderB ~= nil and orderA ~= orderB then
                    return orderA < orderB
                end
                if orderA ~= nil and orderB == nil then return true end
                if orderA == nil and orderB ~= nil then return false end
                if fromTop then return screenPos(a).Y < screenPos(b).Y end
                return screenPos(a).Y > screenPos(b).Y
            end)
            return result
        end

        local function statsFloor(panel, cornerIndex)
            local stats = StatsWindow.frame
            if cornerIndex > 2 or not stats or panel == stats or panelCorners[stats] ~= 3 - cornerIndex then return 0 end
            for _, item in ipairs(getPanels()) do
                if item.frame == stats then
                    local at = positions[stats] or screenPos(stats)
                    local x = cornerAnchor(panel, cornerIndex).X
                    if x < at.X + stats.AbsoluteSize.X and x + panel.AbsoluteSize.X > at.X then
                        return at.Y + stats.AbsoluteSize.Y + STACK_GAP
                    end
                end
            end
            return 0
        end

        local function insertionPlan(frame, cornerIndex, pointerY)
            local width, height = viewport()
            local stack = cornerPanels(cornerIndex, frame)
            local topInset = stackTopInset(stack, frame)
            local miniHeight, miniCount = miniStackHeight(cornerIndex)
            -- Match reflowCorner exactly: the insertion preview/commit must
            -- start inside the free area, never in the reserved thumbnail lane.
            local edgeY
            if cornerIndex <= 2 then
                -- Keep the same safe outer margin as reflowCorner, even when
                -- there are no minimized thumbnails in this corner.
                edgeY = math.max(topInset, MINI_EDGE) + miniHeight + STACK_GAP
            else
                -- Reserve a real bottom safe margin on every insertion.
                -- Without this, a newly dropped Stats bar could land exactly
                -- on the viewport edge and be clipped by the device safe area.
                edgeY = height - MINI_EDGE - miniHeight - STACK_GAP
            end
            local insertAt = #stack + 1
            for i, other in ipairs(stack) do
                local op = screenPos(other)
                local mid = op.Y + other.AbsoluteSize.Y/2
                if (cornerIndex <= 2 and pointerY < mid)
                    or (cornerIndex >= 3 and pointerY > mid) then
                    insertAt = i
                    break
                end
            end
            table.insert(stack, insertAt, frame)
            for _, panel in ipairs(stack) do edgeY = cornerIndex <= 2 and math.max(edgeY, statsFloor(panel, cornerIndex)) or edgeY end

            local x = cornerAnchor(frame, cornerIndex).X
            local cursor = edgeY
            local plan = {}
            for _, panel in ipairs(stack) do
                local panelSize = panel.AbsoluteSize
                local y
                if cornerIndex <= 2 then
                    y = cursor
                    cursor = cursor + panelSize.Y + STACK_GAP
                else
                    y = cursor - panelSize.Y
                    cursor = y - STACK_GAP
                end
                local safeTop = guiOrigin(panel).Y
                local safeY = math.clamp(y, safeTop, math.max(safeTop, height - panelSize.Y))
                plan[#plan+1] = { frame=panel, x=x, y=safeY }
            end
            local fits = (cornerIndex <= 2 and cursor - STACK_GAP <= height)
                or (cornerIndex >= 3 and cursor + STACK_GAP >= topInset)
            if not fits then return nil, nil end
            -- the corner is refused when the new stack would cover anything standing elsewhere
            -- (a tall window from the opposite corner, the compass, a minimized tile)
            local planned, obstacles = {}, {}
            for _, entry in ipairs(plan) do planned[entry.frame] = true end
            for _, item in ipairs(getPanels()) do
                -- a dropped stats bar does not collide with the other top column: that column moves down
                local pushedDown = frame == StatsWindow.frame and cornerIndex <= 2 and panelCorners[item.frame] == 3 - cornerIndex
                if not planned[item.frame] and not pushedDown then
                    obstacles[#obstacles + 1] = { at = positions[item.frame] or screenPos(item.frame), size = item.frame.AbsoluteSize }
                end
            end
            for panel, mini in pairs(minimizedPanels) do
                if panel ~= frame and mini.Visible and (panelCorners[panel] or 1) ~= cornerIndex then
                    obstacles[#obstacles + 1] = { at = screenPos(mini), size = mini.AbsoluteSize }
                end
            end
            for _, entry in ipairs(plan) do
                local size = entry.frame.AbsoluteSize
                for _, o in ipairs(obstacles) do
                    if entry.x < o.at.X + o.size.X and entry.x + size.X > o.at.X
                        and entry.y < o.at.Y + o.size.Y and entry.y + size.Y > o.at.Y then
                        return nil, nil
                    end
                end
            end
            local target
            for _, entry in ipairs(plan) do
                if entry.frame == frame then target = Vector2.new(entry.x, entry.y); break end
            end
            return target, plan
        end

        -- Compatibility helper used when normalizing windows at startup/resize:
        -- append the panel to the inward end of the selected corner stack.
        local function stackPosition(frame, cornerIndex, excluded)
            local _, height = viewport()
            local pointerY = (cornerIndex <= 2) and height or 0
            local target, plan = insertionPlan(frame, cornerIndex, pointerY)
            return target, cornerIndex, plan
        end

        local function findInsertion(frame, x, y)
            local preferred = nearestCornerIndex(frame, x, y)
            local order = { preferred }
            for i = 1, 4 do if i ~= preferred then order[#order+1] = i end end
            for _, cornerIndex in ipairs(order) do
                local target, plan = insertionPlan(frame, cornerIndex, y + frame.AbsoluteSize.Y/2)
                if target then return cornerIndex, target, plan end
            end
            return nil, nil, nil
        end

        local function compassDockTarget(y)
            local width, height = viewport()
            local size = Compass.holder.AbsoluteSize
            local top = (y + size.Y / 2) < (height / 2)
            local targetY = top and 10 or math.max(0, height - size.Y - 10)
            return top and 2 or 4, Vector2.new((width - size.X) / 2, targetY), top
        end

        local function updatePreview(frame, x, y)
            local cornerIndex, target
            if frame == Compass.holder then
                cornerIndex, target = compassDockTarget(y)
            else
                cornerIndex, target = findInsertion(frame, x, y)
            end
            if not target then preview.Visible = false; return nil, nil end
            local origin = guiOrigin(preview)
            preview.Position = UDim2.fromOffset(target.X-origin.X, target.Y-origin.Y)
            preview.Size = UDim2.fromOffset(frame.AbsoluteSize.X, frame.AbsoluteSize.Y)
            preview.Visible = true
            return cornerIndex, target
        end

        local function stopPanelTween(panel)
            local oldTween = panelTweens[panel]
            if oldTween then
                pcall(function() oldTween:Cancel() end)
                panelTweens[panel] = nil
            end
        end

        -- Reflow a whole corner in one pass. Moving panels one-by-one while
        -- recalculating the remaining stack can reverse their order or drift.
        reflowCorner = function(cornerIndex)
            local stack = cornerPanels(cornerIndex, nil)
            if #stack == 0 then return false end
            local _, height = viewport()
            local topInset = stackTopInset(stack, nil)
            local miniHeight = miniStackHeight(cornerIndex)
            -- Top tiles occupy the outer edge; live panels start beneath them.
            -- Bottom tiles occupy the bottom edge; live panels end above them.
            local cursor = (cornerIndex <= 2)
                and (math.max(topInset, MINI_EDGE) + miniHeight + STACK_GAP)
                or (height - MINI_EDGE - miniHeight - STACK_GAP)
            for _, panel in ipairs(stack) do cursor = cornerIndex <= 2 and math.max(cursor, statsFloor(panel, cornerIndex)) or cursor end
            local plan = {}
            for _, panel in ipairs(stack) do
                local size = panel.AbsoluteSize
                local y
                if cornerIndex <= 2 then
                    y = cursor
                    cursor = cursor + size.Y + STACK_GAP
                else
                    y = cursor - size.Y
                    cursor = y - STACK_GAP
                end
                local safeTop = guiOrigin(panel).Y
                local safeY = math.clamp(y, safeTop, math.max(safeTop, height - size.Y))
                plan[#plan+1] = { frame=panel, x=cornerAnchor(panel, cornerIndex).X, y=safeY }
            end
            local fits = (cornerIndex <= 2 and cursor - STACK_GAP <= height)
                or (cornerIndex >= 3 and cursor + STACK_GAP >= topInset)
            -- Even if the combined stack is temporarily too tall, apply the
            -- individually clamped positions first. This guarantees that a
            -- panel (especially the compass) is not left below the viewport;
            -- rebalanceOverflow will move panels to other corners next.
            for _, entry in ipairs(plan) do
                local panel = entry.frame
                stopPanelTween(panel)
                panel.AnchorPoint = Vector2.new(0, 0)
                local origin = guiOrigin(panel)
                local tween = TweenService:Create(panel,
                    TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                    { Position = UDim2.fromOffset(entry.x-origin.X, entry.y-origin.Y) })
                panelTweens[panel] = tween
                positions[panel] = Vector2.new(entry.x, entry.y)
                tween.Completed:Connect(function()
                    if panelTweens[panel] == tween then panelTweens[panel] = nil end
                end)
                tween:Play()
            end
            return fits
        end

        -- Automatically redistribute panels when a viewport change makes a
        -- corner stack too tall. Panels are moved from the inward end of an
        -- overflowing stack to the corner with the most remaining capacity.
        -- Existing order is preserved; no panel is freely positioned.
        setPanelCorner = function(panel, cornerIndex)
            panelCorners[panel] = cornerIndex
            if panel == Radar.holder then Radar.cornerIndex = cornerIndex end
            if panel == StatsWindow.frame then StatsWindow.cornerIndex = cornerIndex end
            if panel == PlayerWindow.frame then PlayerWindow.cornerIndex = cornerIndex end
            if panel == Compass.holder then Compass.cornerIndex = cornerIndex end
        end

        local function stackMetrics(cornerIndex, extraPanel)
            local stack = cornerPanels(cornerIndex, nil)
            local _, height = viewport()
            local topInset = stackTopInset(stack, extraPanel)
            local used = 0
            for _, panel in ipairs(stack) do
                used = used + panel.AbsoluteSize.Y
            end
            if #stack > 1 then used = used + (#stack - 1) * STACK_GAP end
            local miniHeight, miniCount = miniStackHeight(cornerIndex)
            local outerBoundary
            if cornerIndex <= 2 then
                -- Capacity must use exactly the same reserved edge lane as
                -- reflowCorner and insertionPlan.
                outerBoundary = math.max(topInset, MINI_EDGE) + miniHeight + STACK_GAP
                return stack, used, math.max(0, height - outerBoundary - 2), topInset
            else
                outerBoundary = height - MINI_EDGE - miniHeight - STACK_GAP
                return stack, used, math.max(0, outerBoundary - topInset - 2), topInset
            end
        end

        rebalanceOverflow = function()
            local movedAny = false
            local maxPasses = math.max(1, #getPanels() * 4)

            for _ = 1, maxPasses do
                local movedThisPass = false

                for sourceCorner = 1, 4 do
                    local sourceStack, sourceUsed, sourceCapacity = stackMetrics(sourceCorner)
                    if sourceUsed > sourceCapacity and #sourceStack > 1 then
                        -- The last entry is the innermost panel in either a
                        -- top-anchored or bottom-anchored stack.
                        local panel = sourceStack[#sourceStack]
                        local bestCorner, bestRemaining = nil, -math.huge

                        for offset = 1, 3 do
                            local candidate = ((sourceCorner - 1 + offset) % 4) + 1
                            local destStack, destUsed, destCapacity = stackMetrics(candidate, panel)
                            local gap = (#destStack > 0) and STACK_GAP or 0
                            local required = panel.AbsoluteSize.Y + gap
                            local remaining = destCapacity - destUsed - required
                            if remaining >= 0 and remaining > bestRemaining and stackPosition(panel, candidate) then
                                bestCorner = candidate
                                bestRemaining = remaining
                            end
                        end

                        if bestCorner then
                            local destStack = cornerPanels(bestCorner, nil)
                            local nextOrder = 1
                            for _, other in ipairs(destStack) do
                                nextOrder = math.max(nextOrder, (panelOrder[other] or 0) + 1)
                            end
                            panelOrder[panel] = nextOrder
                            setPanelCorner(panel, bestCorner)
                            movedThisPass = true
                            movedAny = true
                            reflowCorner(sourceCorner)
                            reflowCorner(bestCorner)
                            break
                        end
                    elseif sourceUsed > sourceCapacity and #sourceStack == 1 then
                        -- A single panel taller than the usable screen cannot
                        -- be made to fit by moving it to another corner.
                    end
                end

                if not movedThisPass then break end
            end

            return movedAny
        end

        local function commitToStack(frame, x, y, dragOrigin)
            if frame == Compass.holder then
                local cornerIndex, target, top = compassDockTarget(y)
                stopPanelTween(frame)
                frame.AnchorPoint = Vector2.new(0.5, top and 0 or 1)
                frame.Position = top and UDim2.new(0.5, 0, 0, 10) or UDim2.new(0.5, 0, 1, -10)
                panelCorners[frame] = cornerIndex
                Compass.cornerIndex = cornerIndex
                positions[frame] = Vector2.new(target.X, target.Y)
                preview.Visible = false
                return true
            end
            local cornerIndex, _, plan = findInsertion(frame, x, y)
            if not plan then
                -- Never leave a panel at an arbitrary free-drag position.
                -- If no valid stack can fit, return it to its pre-drag slot.
                stopPanelTween(frame)
                if frame.Parent and dragOrigin then
                    setPixelPosition(frame, dragOrigin.X, dragOrigin.Y)
                end
                preview.Visible = false
                return false
            end

            for orderIndex, entry in ipairs(plan) do
                local panel = entry.frame
                panelCorners[panel] = cornerIndex
                panelOrder[panel] = orderIndex
                stopPanelTween(panel)
                if panel == frame then
                    setPixelPosition(panel, entry.x, entry.y)
                else
                    panel.AnchorPoint = Vector2.new(0, 0)
                    local origin = guiOrigin(panel)
                    local tween = TweenService:Create(panel,
                        TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                        { Position = UDim2.fromOffset(entry.x-origin.X, entry.y-origin.Y) })
                    panelTweens[panel] = tween
                    tween.Completed:Connect(function()
                        if panelTweens[panel] == tween then panelTweens[panel] = nil end
                    end)
                    tween:Play()
                    positions[panel] = Vector2.new(entry.x, entry.y)
                end
            end
            if frame == Radar.holder then Radar.cornerIndex = cornerIndex end
            if frame == StatsWindow.frame then StatsWindow.cornerIndex = cornerIndex end
            if frame == PlayerWindow.frame then PlayerWindow.cornerIndex = cornerIndex end
            if frame == Compass.holder then Compass.cornerIndex = cornerIndex end
            if cornerIndex <= 2 then reflowCorner(3 - cornerIndex) end   -- same side, only lower
            preview.Visible = false
            return true
        end

        -- Assign each visible panel to a corner once before normalizing. Keep
        -- this identity stable even when a tall stack reaches the far edge.
        do
            local panels = getPanels()
            for _, item in ipairs(panels) do
                local f = item.frame
                panelCorners[f] = ((item.corner and item.corner >= 1 and item.corner <= 4)
                    and item.corner or nearestCornerIndex(f, screenPos(f).X, screenPos(f).Y))
            end
            for cornerIndex = 1, 4 do
                local stack = cornerPanels(cornerIndex, nil)
                for orderIndex, panel in ipairs(stack) do
                    panelOrder[panel] = orderIndex
                end
                reflowCorner(cornerIndex)
            end
            rebalanceOverflow()
        end

        -- A window can grow while it stands still (typing a nickname opens the player information).
        -- If two panels then cover each other, one moves to a free corner; the radar shrinks if there is none.
        local radarScale = Radar.holder and Instance.new("UIScale", Radar.holder)
        local shrunkFor = 0   -- height of the player window when the radar was made smaller
        local RANK = { radar = 1, stats = 2, player = 3, compass = 4 }   -- the lowest number gives way
        local function playerHeight()
            local f = PlayerWindow.frame
            return (f and f.Visible) and f.AbsoluteSize.Y or 0
        end
        local function resolveOverlaps()
            if activeDrag or miniDrag or next(panelTweens) then return end
            -- the player window became smaller or was closed: the radar gets its full size back
            if radarScale and radarScale.Scale < 1 and playerHeight() < shrunkFor - 20 then
                radarScale.Scale = 1
                return
            end
            local panels = getPanels()
            for i = 1, #panels do
                for j = i + 1, #panels do
                    local a, b = panels[i], panels[j]
                    local ap, as = screenPos(a.frame), a.frame.AbsoluteSize
                    local bp, bs = screenPos(b.frame), b.frame.AbsoluteSize
                    if ap.X + 2 < bp.X + bs.X and ap.X + as.X > bp.X + 2
                        and ap.Y + 2 < bp.Y + bs.Y and ap.Y + as.Y > bp.Y + 2 then
                        local item = RANK[a.kind] < RANK[b.kind] and a or b
                        local panel = item.frame
                        local oldCorner = panelCorners[panel] or 1
                        for offset = 0, 3 do
                            local candidate = (oldCorner - 1 + offset) % 4 + 1
                            if stackPosition(panel, candidate) then
                                local order = 0
                                for _, value in pairs(panelOrder) do order = math.max(order, value) end
                                panelOrder[panel] = order + 1
                                setPanelCorner(panel, candidate)
                                if candidate ~= oldCorner then reflowCorner(oldCorner) end
                                reflowCorner(candidate)
                                return
                            end
                        end
                        if item.kind == "radar" and radarScale and radarScale.Scale > 0.5 then
                            radarScale.Scale = radarScale.Scale - 0.1   -- one step per check until it fits
                            shrunkFor = playerHeight()
                            return
                        end
                    end
                end
            end
        end

        local activePanelSet = {}
        for _, item in ipairs(getPanels()) do activePanelSet[item.frame] = true end

        local miniMove = UserInputService.InputChanged:Connect(function(input)
            local d = miniDrag
            if not d then return end
            if d.input.UserInputType == Enum.UserInputType.Touch then
                if input ~= d.input then return end
            elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
            local delta = inputPos(input) - d.start
            if delta.Magnitude > 5 then d.moved = true end
            if d.moved and d.mini.Parent then
                local w, h = viewport()
                local size = d.mini.AbsoluteSize
                d.mini.Position = UDim2.fromOffset(math.clamp(d.origin.X + delta.X, 0, math.max(0, w - size.X)),
                    math.clamp(d.origin.Y + delta.Y, 0, math.max(0, h - size.Y)))
            end
        end)
        local miniEnd = UserInputService.InputEnded:Connect(function(input)
            local d = miniDrag
            if not d then return end
            if d.input.UserInputType == Enum.UserInputType.Touch then
                if input ~= d.input then return end
            elseif input.UserInputType ~= d.input.UserInputType then return end
            miniDrag = nil
            if not d.mini.Parent then return end
            if not d.moved then d.restore(); return end
            local w, h = viewport()
            local center = screenPos(d.mini) + d.mini.AbsoluteSize / 2
            local right, bottom = center.X > w / 2, center.Y > h / 2
            local newCorner = (bottom and 3 or 1) + (right and 1 or 0)
            local oldCorner = panelCorners[d.panel] or 1
            local order = 0
            for _, value in pairs(panelOrder) do order = math.max(order, value) end
            panelOrder[d.panel] = order + 1
            setPanelCorner(d.panel, newCorner)
            layoutMiniThumbnails()
            reflowCorner(oldCorner)
            reflowCorner(newCorner)
        end)

        local beginConnection = UserInputService.InputBegan:Connect(function(input)
            if activeDrag then return end -- ignore secondary touches/clicks while dragging
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
            local p = inputPos(input)
            for _, mini in pairs(minimizedPanels) do   -- a press on a tile must not grab the panel under it
                local a, z = screenPos(mini), mini.AbsoluteSize
                if mini.Visible and p.X >= a.X and p.X <= a.X + z.X and p.Y >= a.Y and p.Y <= a.Y + z.Y then return end
            end
            local panels = getPanels()
            -- Prefer the visually topmost panel when panels overlap.
            for i, item in ipairs(panels) do item._panelOrder = i end
            table.sort(panels, function(a, b)
                local aGui, bGui = screenGuiOf(a.frame), screenGuiOf(b.frame)
                local aOrder = aGui and aGui.DisplayOrder or 0
                local bOrder = bGui and bGui.DisplayOrder or 0
                if aOrder ~= bOrder then return aOrder < bOrder end
                if a.frame.ZIndex ~= b.frame.ZIndex then
                    return a.frame.ZIndex < b.frame.ZIndex
                end
                return a._panelOrder < b._panelOrder
            end)
            for i = #panels, 1, -1 do
                local item = panels[i]
                local frame = item.frame
                local a, z = screenPos(frame), frame.AbsoluteSize
                if p.X >= a.X and p.X <= a.X+z.X and p.Y >= a.Y and p.Y <= a.Y+z.Y
                    and not isInteractiveAt(frame, p.X, p.Y, item.kind) then
                    local x, y = a.X, a.Y
                    stopPanelTween(frame)
                    local ownerGui = screenGuiOf(frame)
                    activeDrag = { frame=frame, kind=item.kind, inputType=input.UserInputType, inputObject=input,
                        start=Vector2.new(p.X,p.Y), origin=Vector2.new(x,y),
                        originalCorner=panelCorners[frame],
                        originalZIndex=frame.ZIndex, ownerGui=ownerGui,
                        originalDisplayOrder=ownerGui and ownerGui.DisplayOrder or nil }
                    setPixelPosition(frame, x, y)
                    -- Lift the whole ScreenGui, not just its root Frame, so its
                    -- descendants remain visible while crossing other overlays.
                    if ownerGui then pcall(function() ownerGui.DisplayOrder = 2147483646 end) end
                    pcall(function() frame.ZIndex = 500 end)
                    break
                end
            end
        end)

        local moveConnection = UserInputService.InputChanged:Connect(function(input)
            if not activeDrag then return end
            local isMove = input.UserInputType == Enum.UserInputType.MouseMovement
            if activeDrag.inputType == Enum.UserInputType.Touch then
                isMove = input == activeDrag.inputObject
            end
            if not isMove then return end
            local delta = Vector2.new(inputPos(input).X, inputPos(input).Y) - activeDrag.start
            if delta.Magnitude > 5 then
                activeDrag.didMove = true
            end
            local f = activeDrag.frame
            local width, height = viewport()
            local origin = guiOrigin(f)
            local size = f.AbsoluteSize
            local x = math.clamp(activeDrag.origin.X+delta.X, 0, math.max(0, width-size.X))
            local safeTop = origin.Y
            local safeBottom = math.max(safeTop, height-size.Y)
            local y = math.clamp(activeDrag.origin.Y+delta.Y, safeTop, safeBottom)
            -- Yellow animated ghost shows the exact corner-stack slot before release.
            setPixelPosition(f, x, y)
            updatePreview(f, x, y)
        end)

        local endConnection = UserInputService.InputEnded:Connect(function(input)
            if not activeDrag then return end
            local matching
            if activeDrag.inputType == Enum.UserInputType.Touch then
                matching = input == activeDrag.inputObject
            else
                matching = input.UserInputType == activeDrag.inputType
            end
            if not matching then return end
            local drag = activeDrag
            activeDrag = nil
            if drag.kind == "radar" and drag.didMove then
                Radar.lastDragAt = os.clock()
            end
            local f = drag.frame
            if f and f.Parent then
                if not drag.didMove then
                    -- A tap/click on a panel replaces the old '-' button.
                    -- Suppress the radar's legacy range-cycle click for this gesture.
                    if drag.kind == "radar" then Radar.lastDragAt = os.clock() end
                    pcall(function() f.ZIndex = drag.originalZIndex end)
                    if drag.ownerGui and drag.originalDisplayOrder ~= nil then
                        pcall(function() drag.ownerGui.DisplayOrder = drag.originalDisplayOrder end)
                    end
                    preview.Visible = false
                    minimizePanel(f)
                    return
                end
                local committed = commitToStack(f, screenPos(f).X, screenPos(f).Y, drag.origin)
                if committed and drag.originalCorner and panelCorners[f] ~= drag.originalCorner then
                    reflowCorner(drag.originalCorner)
                end
                if committed then rebalanceOverflow() end
                pcall(function() f.ZIndex = drag.originalZIndex end)
                if drag.ownerGui and drag.originalDisplayOrder ~= nil then
                    pcall(function() drag.ownerGui.DisplayOrder = drag.originalDisplayOrder end)
                end
            else
                preview.Visible = false
            end
        end)

        -- If Roblox releases focus while dragging, restore the panel instead of
        -- leaving it detached from the four-corner docking system.
        local focusConnection = UserInputService.WindowFocusReleased:Connect(function()
            local drag = activeDrag
            if not drag then return end
            activeDrag = nil
            local f = drag.frame
            if f and f.Parent then
                stopPanelTween(f)
                setPixelPosition(f, drag.origin.X, drag.origin.Y)
                pcall(function() f.ZIndex = drag.originalZIndex end)
                if drag.ownerGui and drag.originalDisplayOrder ~= nil then
                    pcall(function() drag.ownerGui.DisplayOrder = drag.originalDisplayOrder end)
                end
            end
            preview.Visible = false
        end)

        -- Keep stacked panels inside the screen when the viewport changes.
        local miniStatusElapsed = 0
        local miniStatusConnection = RunService.RenderStepped:Connect(function(dt)
            -- Hard safety clamp for the separate Stats ScreenGui. Its size can
            -- change after expanding the player drawer or changing visible
            -- metrics, and its own IgnoreGuiInset coordinate space differs
            -- from the main menu's. Reflow alone may therefore leave its
            -- bottom edge outside the actual viewport.
            local statsFrame = StatsWindow.frame
            if statsFrame and statsFrame.Parent and StatsWindow.gui
                and StatsWindow.gui.Enabled and not activeDrag
                and not panelTweens[statsFrame] then
                local view = Vector2.new(viewport())
                local size = statsFrame.AbsoluteSize
                local pos = screenPos(statsFrame)
                local safeX = math.clamp(pos.X, 0, math.max(0, view.X - size.X))
                local safeY = math.clamp(pos.Y, 0, math.max(0, view.Y - size.Y))
                if math.abs(safeX - pos.X) > 1 or math.abs(safeY - pos.Y) > 1 then
                    setPixelPosition(statsFrame, safeX, safeY)
                end
            end

            miniStatusElapsed = miniStatusElapsed + dt
            if miniStatusElapsed < 0.5 then return end
            miniStatusElapsed = 0
            for frame, mini in pairs(minimizedPanels) do
                if not frame or not frame.Parent or not mini or not mini.Parent then
                    if mini and mini.Parent then mini:Destroy() end
                    minimizedPanels[frame] = nil
                else
                    local label = mini:FindFirstChild("LiveStatus")
                    if label then label.Text = miniStatus(frame) end
                end
            end
        end)

        local lastW,lastH = viewport()
        local resizeElapsed = 0
        local sizeConnection = RunService.RenderStepped:Connect(function(dt)
            resizeElapsed = resizeElapsed + dt
            if resizeElapsed < 0.25 then return end
            resizeElapsed = 0
            local w,h = viewport()
            local viewportChanged = w ~= lastW or h ~= lastH
            if viewportChanged then lastW,lastH = w,h end
            -- Settings presets can move a panel without going through the drag
            -- manager. Detect that external move and re-dock it into the chosen
            -- corner instead of leaving it outside the four-stack layout.
            local changedCorners = {}
            local currentPanelSet = {}
            for _, item in ipairs(getPanels()) do
                local f = item.frame
                local pos = screenPos(f)
                currentPanelSet[f] = true
                if f == Compass.holder then
                    panelCorners[f] = Compass.cornerIndex or 2
                elseif not panelCorners[f] then
                    panelCorners[f] = (item.corner and item.corner >= 1 and item.corner <= 4)
                        and item.corner or nearestCornerIndex(f, pos.X, pos.Y)
                end

                -- Register a panel every time it becomes visible. A stale
                -- cached position from before it was hidden must not suppress
                -- insertion into the active stack.
                if not activePanelSet[f] then
                    local newCorner = (f == Compass.holder) and (Compass.cornerIndex or 2)
                        or ((item.corner and item.corner >= 1 and item.corner <= 4) and item.corner or panelCorners[f])
                    panelCorners[f] = newCorner
                    if f ~= Compass.holder then
                        local appendOrder = 1
                        for _, other in ipairs(cornerPanels(newCorner, f)) do
                            appendOrder = math.max(appendOrder, (panelOrder[other] or 0) + 1)
                        end
                        panelOrder[f] = appendOrder
                        changedCorners[newCorner] = true
                    end
                    positions[f] = Vector2.new(pos.X, pos.Y)
                    local size = f.AbsoluteSize
                    panelSizes[f] = Vector2.new(size.X, size.Y)
                elseif not activeDrag and not panelTweens[f] then
                    local size = f.AbsoluteSize
                    local cachedSize = panelSizes[f]
                    if not cachedSize or math.abs(size.X-cachedSize.X) > 1 or math.abs(size.Y-cachedSize.Y) > 1 then
                        panelSizes[f] = Vector2.new(size.X, size.Y)
                        local sizeCorner = panelCorners[f]
                        if sizeCorner then changedCorners[sizeCorner] = true end
                    end
                    local cached = positions[f]
                    if f == Compass.holder then
                        -- Compass stays centered; its two allowed dock positions are handled above.
                        positions[f] = Vector2.new(pos.X, pos.Y)
                    elseif cached and (math.abs(pos.X-cached.X) > 4 or math.abs(pos.Y-cached.Y) > 4) then
                        local oldCorner = panelCorners[f]
                        local newCorner = (item.corner and item.corner >= 1 and item.corner <= 4)
                            and item.corner or nearestCornerIndex(f, pos.X, pos.Y)
                        panelCorners[f] = newCorner
                        local appendOrder = 1
                        for _, other in ipairs(cornerPanels(newCorner, f)) do
                            appendOrder = math.max(appendOrder, (panelOrder[other] or 0) + 1)
                        end
                        panelOrder[f] = appendOrder
                        positions[f] = Vector2.new(pos.X, pos.Y)
                        if oldCorner then changedCorners[oldCorner] = true end
                        changedCorners[newCorner] = true
                    end
                end
            end
            -- When a panel is hidden/disabled, remove it from the active
            -- layout and close the gap it left in its former corner.
            for f in pairs(activePanelSet) do
                if not currentPanelSet[f] then
                    local oldCorner = panelCorners[f]
                    if oldCorner then changedCorners[oldCorner] = true end
                    stopPanelTween(f)
                    positions[f] = nil
                    panelSizes[f] = nil
                    -- Keep the last logical order while minimized so multiple
                    -- thumbnails remain in a deterministic stack order.
                    if not minimizedPanels[f] then panelOrder[f] = nil end
                end
            end
            activePanelSet = currentPanelSet
            if viewportChanged then
                for cornerIndex = 1, 4 do changedCorners[cornerIndex] = true end
            end
            layoutMiniThumbnails()
            if changedCorners[1] or changedCorners[2] then   -- the corner with the stats bar goes first
                local first = (StatsWindow.frame and panelCorners[StatsWindow.frame] == 2) and 2 or 1
                reflowCorner(first)
                reflowCorner(3 - first)
                changedCorners[1], changedCorners[2] = nil, nil
            end
            for cornerIndex = 1, 4 do
                if changedCorners[cornerIndex] then reflowCorner(cornerIndex) end
            end
            rebalanceOverflow()
            layoutMiniThumbnails()
            resolveOverlaps()
        end)

        -- Seed the position cache from the current stacked positions.
        for _, item in ipairs(getPanels()) do
            local f = item.frame
            positions[f] = Vector2.new(screenPos(f).X,screenPos(f).Y)
            local size = f.AbsoluteSize
            panelSizes[f] = Vector2.new(size.X, size.Y)
            if not panelCorners[f] then
                panelCorners[f] = nearestCornerIndex(f, screenPos(f).X, screenPos(f).Y)
            end
        end
        -- switching a panel on or off in Settings removes its minimized tile
        for _, panel in ipairs({ Radar, Compass, StatsWindow, PlayerWindow }) do
            local original = panel.setVisible
            if original then
                panel.setVisible = function(on)
                    local f = panel.holder or panel.frame
                    local mini = f and minimizedPanels[f]
                    if mini then
                        mini:Destroy()
                        minimizedPanels[f] = nil
                        f.Visible = true
                        layoutMiniThumbnails()
                    end
                    original(on)
                end
            end
        end
        local cleaned = false
        local function cleanupDock()
            if cleaned then return end
            cleaned = true
            miniMove:Disconnect()
            miniEnd:Disconnect()
            miniDrag = nil
            if radarScale then radarScale:Destroy() end
            beginConnection:Disconnect()
            moveConnection:Disconnect()
            endConnection:Disconnect()
            focusConnection:Disconnect()
            sizeConnection:Disconnect()
            miniStatusConnection:Disconnect()
            if activeDrag and activeDrag.frame and activeDrag.frame.Parent then
                pcall(function() activeDrag.frame.ZIndex = activeDrag.originalZIndex end)
                if activeDrag.ownerGui and activeDrag.originalDisplayOrder ~= nil then
                    pcall(function() activeDrag.ownerGui.DisplayOrder = activeDrag.originalDisplayOrder end)
                end
            end
            activeDrag = nil
            for panel, tween in pairs(panelTweens) do
                pcall(function() tween:Cancel() end)
                panelTweens[panel] = nil
            end
            table.clear(panelOrder)
            table.clear(panelCorners)
            table.clear(positions)
            table.clear(panelSizes)
            for _, mini in pairs(minimizedPanels) do if mini and mini.Parent then mini:Destroy() end end
            table.clear(minimizedPanels)
            for _, button in pairs(miniButtons) do if button and button.Parent then button:Destroy() end end
            table.clear(miniButtons)
            previewTween:Cancel()
            previewGui:Destroy()
        end
        ctx.addCleanup(cleanupDock)
        screen.Destroying:Connect(cleanupDock)   -- "x" / Delete: the tiles and connections go with the menu
    end


    -- ── What the fifth module gets (together with everything the third module put into ctx) ──
    ctx.Radar, ctx.Compass = Radar, Compass
    ctx.StatsWindow, ctx.PlayerWindow = StatsWindow, PlayerWindow
    ctx.Overlay = OVERLAY                        -- parent for your own ScreenGuis (above the game)
    ctx.Tabs = { Main = Main, Misc = Misc }      -- ctx.Tabs.Main:AddSideTab("...")
end

-- ── Entry point for the fifth module ───────────────────────────────────
local Fourth = {}
function Fourth.start(buildFifth)
    Third.start(function(ctx)   -- runs now and again after every factory reset
        buildFourth(ctx)
        if buildFifth then
            local ok, problem = pcall(buildFifth, ctx)
            if not ok then warn("[Dyser] The fifth module could not be built: " .. tostring(problem)) end
        end
    end)
end
return Fourth
