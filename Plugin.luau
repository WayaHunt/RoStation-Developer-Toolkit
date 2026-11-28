-- RoStation Developer Toolkit v0.2.0
-- Install as a local Roblox Studio plugin, not a runtime game script.
local Selection = game:GetService("Selection")
local History = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local Editor = game:GetService("ScriptEditorService")
local toolbar = plugin:CreateToolbar("RoStation")
local toggle = toolbar:CreateButton("RoStationToolkit", "Open developer toolkit", "", "Toolkit")
local widget = plugin:CreateDockWidgetPluginGuiAsync("RoStationToolkit_v1", DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 400, 620, 300, 400))
widget.Title = "RoStation | Developer Toolkit"
local function make(class, parent, props)
    local obj = Instance.new(class)
    for k, v in pairs(props) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local bg = Color3.fromRGB(19, 23, 31)
local panel = Color3.fromRGB(34, 41, 54)
local fg = Color3.fromRGB(235, 240, 250)
local root = make("ScrollingFrame", widget, {Size=UDim2.fromScale(1,1), BackgroundColor3=bg, BorderSizePixel=0, CanvasSize=UDim2.new(), AutomaticCanvasSize=Enum.AutomaticSize.Y, ScrollBarThickness=5})
make("UIPadding", root, {PaddingTop=UDim.new(0,12), PaddingBottom=UDim.new(0,12), PaddingLeft=UDim.new(0,12), PaddingRight=UDim.new(0,12)})
make("UIListLayout", root, {Padding=UDim.new(0,8), SortOrder=Enum.SortOrder.LayoutOrder})
local order = 0
local function append(class, props)
    order += 1
    props.LayoutOrder = order
    return make(class, root, props)
end
local function label(text, height, size, color)
    return append("TextLabel", {Size=UDim2.new(1,-5,0,height), BackgroundTransparency=1, Text=text, TextColor3=color or fg, TextSize=size, Font=Enum.Font.Gotham, TextXAlignment=Enum.TextXAlignment.Left, TextWrapped=true})
end
label("ROSTATION / TOOLKIT", 32, 21)
label("v0.2.0  •  Local-only Studio utilities", 24, 13, Color3.fromRGB(156,174,200))
local status = label("Select objects in Explorer to begin.", 40, 13)
local output
local function report(s)
    local limit = 24000
    if #s > limit then
        local boundary = utf8.offset(s, 0, limit + 1)
        s = s:sub(1, (boundary or limit + 1) - 1) .. "\n\n[Report truncated. Select fewer objects.]"
    end
    output.Text = s
    status.Text = (s:sub(1,6) == "Error:" and "Error" or "Complete") .. " • " .. tostring(#Selection:Get()) .. " selected"
end
local function button(text, fn)
    local b = append("TextButton", {Size=UDim2.new(1,-5,0,36), BackgroundColor3=panel, TextColor3=fg, BorderSizePixel=0, Text=text, TextSize=14, Font=Enum.Font.GothamMedium})
    make("UICorner", b, {CornerRadius=UDim.new(0,7)})
    b.Activated:Connect(function()
        local ok, err = pcall(fn)
        if not ok then report("Error: " .. tostring(err)) end
    end)
end
local function targets()
    local roots = Selection:Get()
    if #roots == 0 then error("Select one or more objects first.", 0) end
    local seen, result = {}, {}
    local function add(obj)
        if not seen[obj] then seen[obj] = true; table.insert(result,obj) end
    end
    for _, obj in ipairs(roots) do
        add(obj)
        for _, child in ipairs(obj:GetDescendants()) do add(child) end
    end
    return result
end
local assetProperties = {
    {"ImageLabel", {"Image"}}, {"ImageButton", {"Image"}},
    {"Decal", {"Texture"}}, {"Texture", {"Texture"}},
    {"MeshPart", {"MeshId", "TextureID"}}, {"SpecialMesh", {"MeshId", "TextureId"}},
    {"Sound", {"SoundId"}}, {"Animation", {"AnimationId"}},
    {"ParticleEmitter", {"Texture"}}, {"Trail", {"Texture"}}, {"Beam", {"Texture"}},
    {"SurfaceAppearance", {"ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap"}},
}
button("Scan asset references", function()
    local rows, unique = {}, {}
    for _, obj in ipairs(targets()) do
        for _, rule in ipairs(assetProperties) do
            if obj:IsA(rule[1]) then
                for _, prop in ipairs(rule[2]) do
                    local ok, value = pcall(function() return obj[prop] end)
                    if ok and type(value) == "string" and value ~= "" then
                        local key = obj:GetFullName() .. " | " .. prop .. " | " .. value
                        unique[value] = (unique[value] or 0) + 1
                        table.insert(rows, key)
                    end
                end
            end
        end
    end
    table.sort(rows)
    local count, repeated = 0, {}
    for value, references in pairs(unique) do
        count += 1
        if references > 1 then
            table.insert(repeated, ("%d references | %s"):format(references, value))
        end
    end
    table.sort(repeated)
    report(("Asset references: %d | Unique values: %d | Repeated values: %d\n\nREPEATED REFERENCES (not necessarily problems)\n"):format(#rows,count,#repeated)
        .. (#repeated > 0 and table.concat(repeated,"\n") or "None")
        .. "\n\nALL REFERENCES\n" .. table.concat(rows,"\n"))
end)
button("Audit scripts (read-only)", function()
    local rows, total, unreadable = {}, 0, 0
    for _, obj in ipairs(targets()) do
        if obj:IsA("LuaSourceContainer") then
            local ok, src = pcall(function() return Editor:GetEditorSource(obj) end)
            if not ok then ok, src = pcall(function() return obj.Source end) end
            if ok and type(src) == "string" then
                local _, breaks = src:gsub("\n", "")
                local lines = #src == 0 and 0 or breaks + 1
                local flags = {}
                if lines > 500 then table.insert(flags,"large file") end
                if src:find("TODO",1,true) then table.insert(flags,"TODO marker") end
                if src:find("FIXME",1,true) then table.insert(flags,"FIXME marker") end
                if src:find("while%s+true%s+do") then table.insert(flags,"review loop") end
                total += lines
                table.insert(rows, ("%s | %s | %d lines%s"):format(obj:GetFullName(), obj.ClassName, lines, #flags>0 and (" | "..table.concat(flags,", ")) or ""))
            else
                unreadable += 1
                table.insert(rows,obj:GetFullName() .. " | Source unavailable")
            end
        end
    end
    table.sort(rows)
    report(("Scripts: %d | Readable lines: %d | Unreadable: %d\nHeuristic review only; not a Luau linter.\n\n"):format(#rows,total,unreadable)..table.concat(rows,"\n"))
end)
button("Inspect scene counts", function()
    local counts, total = {}, 0
    for _, obj in ipairs(targets()) do counts[obj.ClassName]=(counts[obj.ClassName] or 0)+1; total += 1 end
    local rows = {}; for class, n in pairs(counts) do table.insert(rows, {class=class,n=n}) end
    table.sort(rows,function(a,b) if a.n==b.n then return a.class<b.class end; return a.n>b.n end)
    local lines = {}; for _, row in ipairs(rows) do table.insert(lines, row.class .. ": " .. row.n) end
    report("Instances: "..total.."\nNot a runtime performance benchmark.\n\n"..table.concat(lines,"\n"))
end)
button("Inspect hierarchy (read-only)", function()
    local objects = targets()
    local groups, issues = {}, {}
    local emptyFolders = 0
    for _, obj in ipairs(objects) do
        local parent = obj.Parent
        if parent then
            local byName = groups[parent]
            if not byName then byName = {}; groups[parent] = byName end
            byName[obj.Name] = (byName[obj.Name] or 0) + 1
        end
        if obj:IsA("Folder") and #obj:GetChildren() == 0 then
            emptyFolders += 1
            table.insert(issues, "Empty folder | " .. obj:GetFullName())
        end
    end
    local duplicateGroups = 0
    for parent, byName in pairs(groups) do
        for name, count in pairs(byName) do
            if count > 1 then
                duplicateGroups += 1
                table.insert(issues, ("%d same-name siblings | %s | %s"):format(count, parent:GetFullName(), name))
            end
        end
    end
    table.sort(issues)
    report(("Inspected: %d | Duplicate name groups: %d | Empty folders: %d\nOnly selected objects and descendants are included. Findings may be intentional.\n\n"):format(#objects,duplicateGroups,emptyFolders)
        .. (#issues > 0 and table.concat(issues,"\n") or "No matching findings."))
end)
button("Inspect UI (read-only)", function()
    local count, hidden, zero, rows = 0, 0, 0, {}
    for _, obj in ipairs(targets()) do
        if obj:IsA("GuiObject") then
            count += 1
            local flags = {}
            if not obj.Visible then
                hidden += 1
                table.insert(flags, "Visible=false")
            end
            if obj.AbsoluteSize.X <= 0 or obj.AbsoluteSize.Y <= 0 then
                zero += 1
                table.insert(flags, "zero-sized in current preview")
            end
            if #flags > 0 then
                table.insert(rows, obj:GetFullName() .. " | " .. table.concat(flags,", "))
            end
        end
    end
    table.sort(rows)
    report(("GuiObjects: %d | Visible=false: %d | Zero-sized: %d\nPreview-dependent observations, not errors. Hidden objects may be intentional.\n\n"):format(count,hidden,zero)
        .. (#rows > 0 and table.concat(rows,"\n") or "No matching findings."))
end)
local function align(horizontal)
    if RunService:IsRunning() then error("Stop play testing before editing UI.",0) end
    local selected = Selection:Get()
    if #selected < 2 then error("Select at least two sibling GuiObjects.",0) end
    local parent = selected[1].Parent
    for _, obj in ipairs(selected) do
        if not obj:IsA("GuiObject") or obj.Parent ~= parent or obj.Rotation ~= 0 then error("Select unrotated GuiObjects with the same parent.",0) end
    end
    if not parent or not (parent:IsA("GuiObject") or parent:IsA("LayerCollector")) then error("Unsupported UI parent.",0) end
    for _, child in ipairs(parent:GetChildren()) do
        if child:IsA("UIGridStyleLayout") or child:IsA("UIScale") then error("Alignment is unavailable under a layout or UIScale.",0) end
    end
    local ancestor = parent
    while ancestor do
        if ancestor:IsA("GuiObject") and ancestor.Rotation ~= 0 then
            error("Alignment is unavailable under rotated ancestors.",0)
        end
        for _, child in ipairs(ancestor:GetChildren()) do
            if child:IsA("UIScale") then error("Alignment is unavailable under scaled ancestors.",0) end
        end
        if ancestor:IsA("LayerCollector") then break end
        ancestor = ancestor.Parent
    end
    local edge = math.huge
    local positions = {}
    for _, obj in ipairs(selected) do
        for _, child in ipairs(obj:GetChildren()) do
            if child:IsA("UIScale") then error("Selected GuiObjects must not contain UIScale.",0) end
        end
        positions[obj] = horizontal and obj.AbsolutePosition.X or obj.AbsolutePosition.Y
        edge = math.min(edge,positions[obj])
    end
    local recording = History:TryBeginRecording("RoStationAlign", "RoStation UI alignment")
    if not recording then error("Unable to begin undo recording.",0) end
    local ok, err = pcall(function()
        for _, obj in ipairs(selected) do
            local p = obj.Position
            local delta = edge - positions[obj]
            if horizontal then obj.Position=UDim2.new(p.X.Scale,p.X.Offset+delta,p.Y.Scale,p.Y.Offset)
            else obj.Position=UDim2.new(p.X.Scale,p.X.Offset,p.Y.Scale,p.Y.Offset+delta) end
        end
    end)
    History:FinishRecording(recording,ok and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel)
    if not ok then error(err,0) end
    report(("Aligned %d UI objects to the %s edge. Undo with Ctrl+Z."):format(#selected,horizontal and "left" or "top"))
end
button("Align selected UI left",function() align(true) end)
button("Align selected UI top",function() align(false) end)
label("REPORT  /  Select text to copy",26,13)
output = append("TextBox", {Size=UDim2.new(1,-5,0,300), BackgroundColor3=panel, TextColor3=fg, TextSize=13, Font=Enum.Font.Code, TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top, TextWrapped=true, MultiLine=true, ClearTextOnFocus=false, TextEditable=false, Text="Reports appear here."})
make("UICorner",output,{CornerRadius=UDim.new(0,7)})
make("UIPadding",output,{PaddingTop=UDim.new(0,8),PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8)})
output:GetPropertyChangedSignal("TextBounds"):Connect(function() output.Size=UDim2.new(1,-5,0,math.max(300,output.TextBounds.Y+24)) end)
local connection = Selection.SelectionChanged:Connect(function() status.Text=("%d object(s) selected"):format(#Selection:Get()) end)
toggle.Click:Connect(function() widget.Enabled=not widget.Enabled end)
widget:GetPropertyChangedSignal("Enabled"):Connect(function() toggle:SetActive(widget.Enabled) end)
toggle:SetActive(widget.Enabled)
plugin.Unloading:Connect(function() connection:Disconnect(); widget:Destroy() end)
