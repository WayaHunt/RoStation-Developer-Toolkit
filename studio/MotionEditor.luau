-- RoStation Motion Lab. Offline editing with explicit Undo recordings.
-- Asset ID import uses Roblox's permission-checked AnimationClipProvider.
return function(ctx)
    ctx.setTab("Motion")
    local Selection, History, RunService = ctx.Selection, ctx.History, ctx.RunService
    local ServerStorage = game:GetService("ServerStorage")
    local ClipProvider = game:GetService("AnimationClipProvider")
    local activeSequence, activeFrame
    local timelineButtons = {}
    local loadSequence, chooseFrame

    local function finite(value)
        return type(value) == "number" and value == value and math.abs(value) < math.huge
    end

    local function editMode()
        if RunService:IsRunning() then error("Stop Play before editing animation data.", 0) end
    end

    local function record(title, fn)
        editMode()
        local id = History:TryBeginRecording("RoStation " .. title)
        if not id then error("Undo recording is busy. Finish the other Studio operation and retry.", 0) end
        local ok, result = pcall(fn)
        if not ok then
            History:FinishRecording(id, Enum.FinishRecordingOperation.Cancel)
            error(result, 0)
        end
        History:FinishRecording(id, Enum.FinishRecordingOperation.Commit)
        return result
    end

    local function validateSequence(sequence)
        if not sequence or not sequence:IsA("KeyframeSequence") then
            error("Choose one KeyframeSequence, Keyframe, or Pose in Explorer.", 0)
        end
        local frames = sequence:GetKeyframes()
        if #frames < 2 or #frames > 240 then error("Motion Lab supports 2-240 keyframes.", 0) end
        table.sort(frames, function(a, b) return a.Time < b.Time end)
        local previous, markers = -1, 0
        for index, frame in ipairs(frames) do
            if not finite(frame.Time) or frame.Time < 0 or frame.Time > 30
                or frame.Time - previous < 0.000001 or (index == 1 and frame.Time ~= 0) then
                error("Start at time 0 with distinct increasing frame times, at most 30 seconds.", 0)
            end
            previous = frame.Time
            local names, poses = {}, 0
            for _, item in ipairs(frame:GetDescendants()) do
                if item:IsA("Pose") then
                    poses = poses + 1
                    if poses > 64 or names[item.Name] or #item.Name == 0 or #item.Name > 100 or item.Name:find("\0", 1, true) then
                        error("Use at most 64 uniquely named poses per frame (names 1-100 bytes).", 0)
                    end
                    if item.Parent ~= frame and not item.Parent:IsA("Pose") then
                        error("Pose hierarchy must contain only nested Pose objects.", 0)
                    end
                    names[item.Name] = true
                    for _, component in ipairs({item.CFrame:GetComponents()}) do
                        if not finite(component) then error("A pose contains an invalid transform.", 0) end
                    end
                elseif item:IsA("KeyframeMarker") then
                    markers = markers + 1
                    if item.Parent ~= frame or #item.Name < 1 or #item.Name > 64 or #item.Value > 256
                        or item.Name:find("\0", 1, true) or item.Value:find("\0", 1, true) then
                        error("A marker has an invalid location, name, or value.", 0)
                    end
                else
                    error("This editor supports KeyframeSequence / Pose animation data only.", 0)
                end
            end
            if poses == 0 then error("Each frame needs at least one Pose.", 0) end
            if #frame:GetMarkers() > 16 or markers > 128 then
                error("Use at most 16 markers per frame and 128 per clip.", 0)
            end
        end
        for _, item in ipairs(sequence:GetChildren()) do
            if not item:IsA("Keyframe") then error("Only Keyframe children are supported in the sequence.", 0) end
        end
        return frames
    end

    local function sequenceOf(item)
        while item and item ~= game do
            if item:IsA("KeyframeSequence") then return item end
            item = item.Parent
        end
        return nil
    end

    local function frameOf(item)
        while item and item ~= game do
            if item:IsA("Keyframe") then return item end
            item = item.Parent
        end
        return nil
    end

    local function current()
        if not activeSequence or not activeSequence:IsDescendantOf(game) then
            error("Load a sequence from Explorer first. It may have been removed or undone.", 0)
        end
        return activeSequence, validateSequence(activeSequence)
    end

    local function selectedFrame()
        local sequence = current()
        if not activeFrame or activeFrame.Parent ~= sequence then error("Choose a frame on the timeline.", 0) end
        return activeFrame
    end

    local function values(text, limit)
        local result = {}
        for part in text:gmatch("[^,%s]+") do
            local number = tonumber(part)
            if not finite(number) or math.abs(number) > limit then
                error("Enter three finite values within +/-" .. tostring(limit) .. ".", 0)
            end
            table.insert(result, number)
        end
        if #result ~= 3 then error("Use three comma-separated values, for example 0, 15, 0.", 0) end
        return result
    end

    local function findPose(frame, name)
        for _, item in ipairs(frame:GetDescendants()) do
            if item:IsA("Pose") and item.Name == name then return item end
        end
        error("That pose name is not present in the selected frame.", 0)
    end

    local function copySequence(sequence)
        local copy = sequence:Clone()
        if not copy then error("This sequence is not Archivable. Enable Archivable before copying.", 0) end
        -- Clone omits non-Archivable descendants; reject a partial copy.
        if #copy:GetDescendants() ~= #sequence:GetDescendants() then
            copy:Destroy()
            error("Some animation data is not Archivable. Enable it before copying.", 0)
        end
        return copy
    end

    local function saveCopy(copy, title)
        local ok, result = pcall(function()
            validateSequence(copy)
            record(title, function() copy.Parent = ServerStorage end)
        end)
        if not ok then copy:Destroy(); error(result, 0) end
        Selection:Set({copy})
        loadSequence(copy)
        ctx.report("Created " .. copy.Name .. " in ServerStorage. Original preserved. Ctrl+Z to undo.\n"
            .. "Preview on the actual rig in Studio before publishing or using event markers.")
    end

    ctx.label("MOTION LAB", 32, 19)
    ctx.label("Edit AI-generated or imported KeyframeSequences. Timeline, pose transforms and reusable variations.", 44, 12)
    ctx.label("01 / LOAD & INSPECT", 28, 13)
    local status = ctx.label("No sequence loaded", 40, 13)
    local timeline = ctx.append("ScrollingFrame", {
        Size = UDim2.new(1, -5, 0, 88), BackgroundColor3 = Color3.fromRGB(20, 20, 22),
        BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X,
    })
    ctx.make("UICorner", timeline, {CornerRadius = UDim.new(0, 9)})
    ctx.make("UIPadding", timeline, {PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)})
    ctx.make("UIListLayout", timeline, {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder})
    local frameTime = ctx.field("Frame time in seconds")
    local jointName = ctx.field("Pose / part name (exact)")
    local rotation = ctx.field("Rotation XYZ degrees: 0, 0, 0")
    local translation = ctx.field("Local translation XYZ studs: 0, 0, 0")
    rotation.Text, translation.Text = "0, 0, 0", "0, 0, 0"

    local function displayPose(pose)
        jointName.Text = pose.Name
        local x, y, z = pose.CFrame:ToEulerAnglesXYZ()
        local position = pose.CFrame.Position
        rotation.Text = ("%.6f, %.6f, %.6f"):format(math.deg(x), math.deg(y), math.deg(z))
        translation.Text = ("%.6f, %.6f, %.6f"):format(position.X, position.Y, position.Z)
    end

    chooseFrame = function(frame)
        activeFrame = frame
        frameTime.Text = ("%.6f"):format(frame.Time)
        for _, entry in ipairs(timelineButtons) do
            entry.button.BackgroundColor3 = entry.frame == frame and Color3.fromRGB(232, 232, 236) or Color3.fromRGB(39, 39, 43)
            entry.button.TextColor3 = entry.frame == frame and Color3.fromRGB(20, 20, 23) or Color3.fromRGB(200, 200, 207)
        end
        local names, first = {}, nil
        for _, pose in ipairs(frame:GetDescendants()) do
            if pose:IsA("Pose") then
                table.insert(names, pose.Name)
                first = first or pose
                if pose.Name == jointName.Text then first = pose end
            end
        end
        table.sort(names)
        if first then displayPose(first) end
        ctx.report(("%s / %.6fs\nPoses: %s\nMarkers: %d"):format(activeSequence.Name, frame.Time, table.concat(names, ", "), #frame:GetMarkers()))
    end

    loadSequence = function(sequence, frame, pose)
        local frames = validateSequence(sequence)
        activeSequence = sequence
        status.Text = ("%s\n%d frames / %.3fs / %s"):format(sequence.Name, #frames, frames[#frames].Time, sequence.Priority.Name)
        for _, entry in ipairs(timelineButtons) do entry.button:Destroy() end
        timelineButtons = {}
        for index, item in ipairs(frames) do
            local b = ctx.make("TextButton", timeline, {
                Size = UDim2.fromOffset(76, 58), LayoutOrder = index, BorderSizePixel = 0,
                Text = ("%03d\n%.3fs"):format(index, item.Time), TextSize = 12,
                Font = Enum.Font.Code, AutoButtonColor = true,
            })
            ctx.make("UICorner", b, {CornerRadius = UDim.new(0, 7)})
            table.insert(timelineButtons, {button = b, frame = item})
            b.MouseButton1Click:Connect(function()
                local ok, err = pcall(function()
                    current()
                    if item.Parent ~= activeSequence then error("Frame changed. Reload the sequence.", 0) end
                    chooseFrame(item)
                    Selection:Set({item})
                end)
                if not ok then ctx.report("Error: " .. tostring(err)) end
            end)
        end
        chooseFrame(frame or frames[1])
        if pose then displayPose(pose) end
    end

    ctx.button("Load Explorer selection", function()
        editMode()
        local selected = Selection:Get()
        if #selected ~= 1 then error("Select exactly one sequence, keyframe or pose in Explorer.", 0) end
        local item = selected[1]
        loadSequence(sequenceOf(item), frameOf(item), item:IsA("Pose") and item or nil)
    end)
    ctx.button("Read pose by name", function()
        local pose = findPose(selectedFrame(), jointName.Text)
        displayPose(pose)
        Selection:Set({pose})
    end)

    ctx.label("02 / EDIT FRAME", 28, 13)
    ctx.label("Edits affect the loaded clip and support Undo. Use Duplicate clip first to keep a separate original.", 40, 12)
    ctx.button("Duplicate clip for editing", function()
        local sequence = current()
        local copy = copySequence(sequence)
        copy.Name = sequence.Name .. "_Edit"
        saveCopy(copy, "duplicate animation")
    end)
    ctx.button("Apply pose transform", function()
        local frame = selectedFrame()
        local pose = findPose(frame, jointName.Text)
        local r, p = values(rotation.Text, 180), values(translation.Text, 10)
        local transform = CFrame.new(p[1], p[2], p[3]) * CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3]))
        record("edit pose", function() pose.CFrame = transform end)
        ctx.report("Updated " .. pose.Name .. " at " .. tostring(frame.Time) .. "s. Ctrl+Z to undo.")
    end)
    ctx.button("Set frame time", function()
        local sequence, frames = current()
        local frame = selectedFrame()
        local value = tonumber(frameTime.Text)
        if not finite(value) or value < 0 or value > 30 then error("Frame time must be 0-30 seconds.", 0) end
        if frame == frames[1] and value ~= 0 then error("The first frame must stay at time 0.", 0) end
        for _, other in ipairs(frames) do
            if other ~= frame and math.abs(other.Time - value) < 0.000001 then error("Another frame already uses this time.", 0) end
        end
        record("retime frame", function() frame.Time = value end)
        loadSequence(sequence, frame)
    end)
    local markerName = ctx.field("Marker name, for example Footstep")
    local markerValue = ctx.field("Marker value (optional)")
    ctx.button("Add marker to current frame", function()
        local sequence = current()
        local frame = selectedFrame()
        if #markerName.Text < 1 or #markerName.Text > 64 or #markerValue.Text > 256
            or markerName.Text:find("\0", 1, true) or markerValue.Text:find("\0", 1, true) then
            error("Use a 1-64 byte marker name and at most 256 byte value without null characters.", 0)
        end
        local total = 0
        for _, f in ipairs(sequence:GetKeyframes()) do total = total + #f:GetMarkers() end
        if #frame:GetMarkers() >= 16 or total >= 128 then error("This clip has reached its marker limit.", 0) end
        record("add animation marker", function()
            local mark = Instance.new("KeyframeMarker")
            mark.Name, mark.Value = markerName.Text, markerValue.Text
            frame:AddMarker(mark)
        end)
        chooseFrame(frame)
    end)

    ctx.label("03 / CREATE A VARIATION", 28, 13)
    local speed = ctx.field("Playback speed multiplier, for example 1.25")
    speed.Text = "1.0"
    ctx.button("Retime as new clip", function()
        local sequence = current()
        local rate = tonumber(speed.Text)
        if not finite(rate) or rate < 0.1 or rate > 8 then error("Use a speed multiplier from 0.1 to 8.", 0) end
        local copy = copySequence(sequence)
        copy.Name = sequence.Name .. "_Retime"
        for _, frame in ipairs(copy:GetKeyframes()) do frame.Time = frame.Time / rate end
        saveCopy(copy, "retime animation copy")
    end)
    ctx.button("Reverse keyframes as new clip", function()
        local sequence, frames = current()
        local copy = copySequence(sequence)
        copy.Name = sequence.Name .. "_Reverse"
        local duration = frames[#frames].Time
        for _, frame in ipairs(copy:GetKeyframes()) do frame.Time = duration - frame.Time end
        saveCopy(copy, "reverse animation copy")
    end)

    local function otherSide(name)
        if name:sub(1, 4) == "Left" then return "Right" .. name:sub(5) end
        if name:sub(1, 5) == "Right" then return "Left" .. name:sub(6) end
        if name:sub(1, 4) == "left" then return "right" .. name:sub(5) end
        if name:sub(1, 5) == "right" then return "left" .. name:sub(6) end
        if name:sub(-2) == ".L" then return name:sub(1, -3) .. ".R" end
        if name:sub(-2) == ".R" then return name:sub(1, -3) .. ".L" end
        if name:sub(-2) == "_L" then return name:sub(1, -3) .. "_R" end
        if name:sub(-2) == "_R" then return name:sub(1, -3) .. "_L" end
        if name:sub(1, 2) == "L_" then return "R_" .. name:sub(3) end
        if name:sub(1, 2) == "R_" then return "L_" .. name:sub(3) end
        return name
    end

    local function reflected(cf)
        -- Reflect local X: p'=D*p, R'=D*R*D, D=diag(-1,1,1).
        local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
        return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
    end

    ctx.button("Mirror left / right as new clip", function()
        local sequence, frames = current()
        for _, frame in ipairs(frames) do
            local names = {}
            for _, pose in ipairs(frame:GetDescendants()) do if pose:IsA("Pose") then names[pose.Name] = true end end
            for name in pairs(names) do
                if not names[otherSide(name)] then error("Missing mirrored pose: " .. otherSide(name) .. ". Use complete symmetric frames.", 0) end
            end
        end
        local copy = copySequence(sequence)
        copy.Name = sequence.Name .. "_Mirror"
        for _, item in ipairs(copy:GetDescendants()) do
            if item:IsA("Pose") then item.Name, item.CFrame = otherSide(item.Name), reflected(item.CFrame) end
        end
        saveCopy(copy, "mirror animation copy")
    end)
    ctx.button("Match loop endpoint as new clip", function()
        local sequence = current()
        local copy = copySequence(sequence)
        copy.Name, copy.Loop = sequence.Name .. "_Loop", true
        local frames = copy:GetKeyframes()
        table.sort(frames, function(a, b) return a.Time < b.Time end)
        local first, last = frames[1], frames[#frames]
        for _, child in ipairs(last:GetChildren()) do if child:IsA("Pose") then child:Destroy() end end
        for _, child in ipairs(first:GetChildren()) do if child:IsA("Pose") then child:Clone().Parent = last end end
        saveCopy(copy, "match animation loop endpoint")
    end)
    ctx.label("Mirror assumes symmetric local joint axes. Reverse preserves authored easing settings. Loop repair matches endpoints; it does not solve foot contact or velocity continuity.", 64, 11)

    ctx.label("04 / IMPORT ANIMATION ASSET", 28, 13)
    local assetId = ctx.field("Animation ID or rbxassetid://123456")
    ctx.button("Import accessible Animation ID", function()
        editMode()
        local text = assetId.Text:match("^%s*(.-)%s*$")
        local id = text:match("^rbxassetid://(%d+)$") or text:match("^(%d+)$")
        if not id or #id > 20 or tonumber(id) == 0 then error("Enter a positive numeric Animation ID.", 0) end
        ctx.report("Loading animation through Roblox. This may take a moment...")
        local ok, clip = pcall(function() return ClipProvider:GetAnimationClipAsync("rbxassetid://" .. id) end)
        if not ok then error("Roblox could not load this animation. Check the ID and account/experience asset permissions.", 0) end
        if not clip:IsA("KeyframeSequence") then
            clip:Destroy()
            error("This asset uses CurveAnimation. Motion Lab currently edits KeyframeSequence animations only.", 0)
        end
        clip.Name = "RoStation_Imported_" .. id
        saveCopy(clip, "import animation asset")
    end)
    ctx.label("Import uses official Studio access. Publish edited animations through Roblox's Animation Editor with your own account or group permissions.", 56, 11)
end
