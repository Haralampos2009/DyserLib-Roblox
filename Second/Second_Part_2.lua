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
