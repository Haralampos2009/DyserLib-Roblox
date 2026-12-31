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
                { frame=ChatWindow.frame, kind="chat", corner=ChatWindow.cornerIndex, enabled=ChatWindow.frame and ChatWindow.frame.Visible },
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
            elseif kind == "chat" then
                -- Only the title bar moves the chat; its minimize button and the stretch grips keep working.
                local function inside(object)
                    if not object or not object.Parent or not object.Visible then return false end
                    local p, size = screenPos(object), object.AbsoluteSize
                    return x >= p.X and x <= p.X + size.X and y >= p.Y and y <= p.Y + size.Y
                end
                if inside(ChatWindow.button) then return true end
                for _, grip in ipairs(ChatWindow.grips or {}) do
                    if inside(grip) then return true end
                end
                return not inside(ChatWindow.dragHandle)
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
            if frame == ChatWindow.frame then return "CHAT" end
            return "PANEL"
        end

        local function panelGlyph(frame)
            if frame == Radar.holder then return "◉" end
            if frame == StatsWindow.frame then return "▥" end
            if frame == PlayerWindow.frame then return "♙" end
            if frame == Compass.holder then return "✥" end
            if frame == ChatWindow.frame then return "✉" end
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
            if frame == ChatWindow.frame then return tostring(ChatWindow.count()) .. " MESSAGES" end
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
            if panel == ChatWindow.frame then ChatWindow.cornerIndex = cornerIndex end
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
            if frame == ChatWindow.frame then ChatWindow.cornerIndex = cornerIndex end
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
        local RANK = { radar = 1, stats = 2, player = 3, compass = 4, chat = 1.5 }   -- the lowest number gives way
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
            if ChatWindow.resizing then return end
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

        -- after the chat was stretched: keep its place in the stack and move the neighbours
        ChatWindow.onResized = function()
            local f = ChatWindow.frame
            if not f or not panelCorners[f] then return end
            positions[f] = screenPos(f)
            reflowCorner(panelCorners[f])
            rebalanceOverflow()
        end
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
        for _, panel in ipairs({ Radar, Compass, StatsWindow, PlayerWindow, ChatWindow }) do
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
