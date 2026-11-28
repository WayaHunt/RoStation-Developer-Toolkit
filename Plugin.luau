-- RoStation Developer Toolkit v0.6.5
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
label("v0.6.5  •  Local-only Studio utilities", 24, 13, Color3.fromRGB(156,174,200))
local status = label("Select objects in Explorer to begin.", 40, 13)
local output
local lastReport = "Reports appear here."
local filter
local assetQuery
local function report(s)
    if #s > 48000 then
        local boundary = utf8.offset(s,0,48001)
        s = s:sub(1,(boundary or 48001)-1) .. "\n\n[Report truncated. Select fewer objects.]"
    end
    lastReport = s
    if filter then filter.Text = "" end
    output.Text = s
    status.Text = "Complete • " .. tostring(#Selection:Get()) .. " selected"
end
local function button(text, fn)
    local b = append("TextButton", {Size=UDim2.new(1,-5,0,36), BackgroundColor3=panel, TextColor3=fg, BorderSizePixel=0, Text=text, TextSize=14, Font=Enum.Font.GothamMedium})
    make("UICorner", b, {CornerRadius=UDim.new(0,7)})
    b.Activated:Connect(function()
        local ok, err = pcall(fn)
        if not ok then
            report("Error: " .. tostring(err))
            status.Text = "Action failed"
        end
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
local function collectAssets(objects)
    local rows, counts = {}, {}
    for _, obj in ipairs(objects) do
        local seenProperties = {}
        for _, rule in ipairs(assetProperties) do
            if obj:IsA(rule[1]) then
                for _, prop in ipairs(rule[2]) do
                    if not seenProperties[prop] then
                        seenProperties[prop] = true
                        local ok, value = pcall(function() return obj[prop] end)
                        if ok and type(value) == "string" and value ~= "" then
                            counts[value] = (counts[value] or 0) + 1
                            table.insert(rows,{object=obj,property=prop,value=value})
                        end
                    end
                end
            end
        end
    end
    return rows, counts
end
button("Scan asset references", function()
    local refs, counts = collectAssets(targets())
    local rows, repeated, unique = {}, {}, 0
    for value, count in pairs(counts) do
        unique += 1
        if count > 1 then table.insert(repeated,("%d references | %s"):format(count,value)) end
    end
    for _, ref in ipairs(refs) do
        table.insert(rows,ref.object:GetFullName().." | "..ref.property.." | "..ref.value)
    end
    table.sort(rows)
    table.sort(repeated)
    report(("Asset references: %d | Unique values: %d | Repeated values: %d\n\nREPEATED VALUES (may be intentional)\n"):format(#rows,unique,#repeated)
        .. (#repeated > 0 and table.concat(repeated,"\n") or "None")
        .. "\n\nALL REFERENCES\n" .. table.concat(rows,"\n"))
end)
assetQuery = append("TextBox",{Size=UDim2.new(1,-5,0,32),BackgroundColor3=panel,TextColor3=fg,TextSize=13,Font=Enum.Font.Gotham,PlaceholderText="Asset ID or exact reference URL...",ClearTextOnFocus=false,Text=""})
make("UICorner",assetQuery,{CornerRadius=UDim.new(0,7)})
local function numericId(value)
    return value:match("^%s*(%d+)%s*$") or value:match("^rbxassetid://(%d+)$")
        or value:match("^https?://www%.roblox%.com/asset/%?id=(%d+)$")
end
button("Select objects using asset",function()
    local query = assetQuery.Text:match("^%s*(.-)%s*$")
    if query == "" then error("Enter an asset ID or reference URL.",0) end
    local queryId = numericId(query)
    local refs = collectAssets(targets())
    local matches, seen, lines = {}, {}, {}
    for _, ref in ipairs(refs) do
        if ref.value == query or (queryId and numericId(ref.value) == queryId) then
            if not seen[ref.object] then
                seen[ref.object] = true
                table.insert(matches,ref.object)
            end
            table.insert(lines,ref.object:GetFullName().." | "..ref.property)
        end
    end
    table.sort(lines)
    if #matches > 0 then Selection:Set(matches) end
    report(("Matched objects: %d | Matching properties: %d\nNo matches leaves selection unchanged.\n\n"):format(#matches,#lines)..table.concat(lines,"\n"))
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
button("Find duplicate sibling names", function()
    local groups, rows = {}, {}
    for _, obj in ipairs(targets()) do
        local parent = obj.Parent
        if parent then
            groups[parent] = groups[parent] or {}
            local names = groups[parent]
            names[obj.Name] = (names[obj.Name] or 0) + 1
        end
    end
    for parent, names in pairs(groups) do
        for name, count in pairs(names) do
            if count > 1 then
                table.insert(rows, ("%s | %s | %d selected-scope siblings"):format(parent:GetFullName(), name, count))
            end
        end
    end
    table.sort(rows)
    report(("Duplicate name groups: %d\nRead-only; duplicate names may be intentional.\n\n"):format(#rows)..table.concat(rows,"\n"))
end)
button("Inspect remote events and functions", function()
    local rows, events, functions, unreliable = {}, 0, 0, 0
    for _, obj in ipairs(targets()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") or obj:IsA("UnreliableRemoteEvent") then
            if obj:IsA("RemoteEvent") then events += 1
            elseif obj:IsA("RemoteFunction") then functions += 1
            else unreliable += 1 end
            table.insert(rows, obj:GetFullName() .. " | " .. obj.ClassName)
        end
    end
    table.sort(rows)
    report(("RemoteEvents: %d | RemoteFunctions: %d | Unreliable: %d\nInventory only; server validation must be reviewed separately.\n\n"):format(events,functions,unreliable)..table.concat(rows,"\n"))
end)
button("Review sensitive script patterns",function()
    local rules = {
        {label="Dynamic code execution",pattern="%f[%w_]loadstring%s*%("},
        {label="Numeric module require",pattern="%f[%w_]require%s*%(%s*%d+"},
        {label="HTTP request call",pattern=":%s*RequestAsync%s*%("},
        {label="HTTP GET call",pattern=":%s*GetAsync%s*%("},
        {label="HTTP POST call",pattern=":%s*PostAsync%s*%("},
    }
    local rows, inspected, unavailable = {}, 0, 0
    for _, obj in ipairs(targets()) do
        if obj:IsA("LuaSourceContainer") then
            local ok, src = pcall(function() return Editor:GetEditorSource(obj) end)
            if not ok then ok, src = pcall(function() return obj.Source end) end
            if ok and type(src) == "string" then
                inspected += 1
                for lineNumber, line in ipairs(string.split(src,"\n")) do
                    for _, rule in ipairs(rules) do
                        if line:find(rule.pattern) then
                            table.insert(rows,("%s:%d | %s"):format(obj:GetFullName(),lineNumber,rule.label))
                        end
                    end
                end
            else
                unavailable += 1
            end
        end
    end
    table.sort(rows)
    report(("Scripts inspected: %d | Unavailable: %d | Pattern matches: %d\nText heuristics only. Comments and benign calls may match; multiline or indirect calls may be missed. Source text is not included in this report.\n\n"):format(inspected,unavailable,#rows)..table.concat(rows,"\n"))
end)
button("Inspect UI visibility and size",function()
    local rows, total, hidden, zero = {}, 0, 0, 0
    for _, obj in ipairs(targets()) do
        if obj:IsA("GuiObject") then
            total += 1
            local flags = {}
            if not obj.Visible then hidden += 1; table.insert(flags,"Visible=false") end
            if obj.AbsoluteSize.X <= 0 or obj.AbsoluteSize.Y <= 0 then
                zero += 1
                table.insert(flags,"Zero size in preview")
            end
            if #flags > 0 then table.insert(rows,obj:GetFullName().." | "..table.concat(flags,", ")) end
        end
    end
    table.sort(rows)
    report(("UI objects: %d | Explicitly hidden: %d | Zero-sized: %d\nPreview observations, not necessarily errors.\n\n"):format(total,hidden,zero)..table.concat(rows,"\n"))
end)
local function align(mode)
    if RunService:IsRunning() then error("Stop play testing before editing UI.",0) end
    local selected = Selection:Get()
    local distribute = mode == "distribute X" or mode == "distribute Y"
    if #selected < (distribute and 3 or 2) then error(distribute and "Select at least three sibling GuiObjects." or "Select at least two sibling GuiObjects.",0) end
    local parent = selected[1].Parent
    if not parent or not (parent:IsA("GuiObject") or parent:IsA("LayerCollector")) then error("Unsupported UI parent.",0) end
    for _, obj in ipairs(selected) do
        if not obj:IsA("GuiObject") or obj.Parent ~= parent or obj.AbsoluteRotation ~= 0 then error("Select unrotated GuiObjects with the same parent.",0) end
        if obj.AbsoluteSize.X <= 0 or obj.AbsoluteSize.Y <= 0 then error("Selected UI must have a positive rendered size.",0) end
        for _, child in ipairs(obj:GetChildren()) do
            if child:IsA("UIScale") then error("Selected GuiObjects must not contain UIScale.",0) end
        end
    end
    local ancestor = parent
    while ancestor do
        for _, child in ipairs(ancestor:GetChildren()) do
            if child:IsA("UIScale") or (ancestor == parent and child:IsA("UIGridStyleLayout")) then
                error("Alignment is unavailable under automatic layout or UIScale.",0)
            end
        end
        if ancestor:IsA("LayerCollector") then break end
        ancestor = ancestor.Parent
    end
    if parent:IsA("GuiObject") and parent.AutomaticSize ~= Enum.AutomaticSize.None then error("Use a parent with fixed size.",0) end
    local horizontal = mode == "left" or mode == "right" or mode == "center X" or mode == "distribute X"
    local far = mode == "right" or mode == "bottom"
    local center = mode == "center X" or mode == "center Y"
    local edge = far and -math.huge or math.huge
    local minEdge, maxEdge = math.huge, -math.huge
    local snapshots = {}
    for _, obj in ipairs(selected) do
        local pos, size = obj.AbsolutePosition, obj.AbsoluteSize
        local start = horizontal and pos.X or pos.Y
        local span = horizontal and size.X or size.Y
        local anchor = start + (far and span or (center and span/2 or 0))
        minEdge, maxEdge = math.min(minEdge,start), math.max(maxEdge,start+span)
        edge = far and math.max(edge,anchor) or math.min(edge,anchor)
        table.insert(snapshots,{object=obj,position=obj.Position,anchor=anchor,start=start,span=span})
    end
    if center then edge = (minEdge+maxEdge)/2 end
    if distribute then
        table.sort(snapshots,function(a,b) if a.start == b.start then return a.span > b.span end; return a.start < b.start end)
        local occupied = 0
        for _, item in ipairs(snapshots) do occupied += item.span end
        local gap = (maxEdge-minEdge-occupied)/(#snapshots-1)
        if gap < 0 then error("Not enough space for non-overlapping distribution.",0) end
        local nextStart = minEdge
        for _, item in ipairs(snapshots) do
            item.delta = nextStart-item.start
            nextStart += item.span+gap
        end
    end
    local recording = History:TryBeginRecording("RoStationAlign", "RoStation UI alignment")
    if not recording then error("Unable to begin undo recording.",0) end
    local ok, err = pcall(function()
        for _, item in ipairs(snapshots) do
            local p = item.position
            local delta = item.delta or (edge - item.anchor)
            if horizontal then item.object.Position=UDim2.new(p.X.Scale,p.X.Offset+delta,p.Y.Scale,p.Y.Offset)
            else item.object.Position=UDim2.new(p.X.Scale,p.X.Offset,p.Y.Scale,p.Y.Offset+delta) end
        end
    end)
    History:FinishRecording(recording,ok and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel)
    if not ok then error(err,0) end
    report(("Updated %d UI objects: %s. Undo with Ctrl+Z."):format(#selected,mode))
end
for _, mode in ipairs({"left", "top", "right", "bottom", "center X", "center Y", "distribute X", "distribute Y"}) do
    local alignmentMode = mode
    button("Align selected UI " .. alignmentMode,function() align(alignmentMode) end)
end
label("OBJECT SEARCH / BATCH EDIT",28,15)
local function field(placeholder)
    local box = append("TextBox",{Size=UDim2.new(1,-5,0,32),BackgroundColor3=panel,TextColor3=fg,TextSize=13,Font=Enum.Font.Gotham,PlaceholderText=placeholder,ClearTextOnFocus=false,Text=""})
    make("UICorner",box,{CornerRadius=UDim.new(0,7)})
    return box
end
local nameQuery = field("Object name contains...")
local classQuery = field("Class name (optional, exact)...")
button("Find and select objects",function()
    local name = nameQuery.Text:match("^%s*(.-)%s*$"):lower()
    local class = classQuery.Text:match("^%s*(.-)%s*$"):lower()
    if name == "" and class == "" then error("Enter a name or class to search.",0) end
    local matches, rows = {}, {}
    for _, obj in ipairs(targets()) do
        if (name == "" or obj.Name:lower():find(name,1,true))
            and (class == "" or obj.ClassName:lower() == class) then
            table.insert(matches,obj)
            table.insert(rows,obj:GetFullName().." | "..obj.ClassName)
        end
    end
    table.sort(rows)
    if #matches > 0 then Selection:Set(matches) end
    report(("Matched objects: %d\nNo matches leaves selection unchanged.\n\n"):format(#matches)..table.concat(rows,"\n"))
end)
local prefix = field("Rename prefix (optional)")
local suffix = field("Rename suffix (optional)")
local pendingRename
local function clearRename()
    pendingRename = nil
end
prefix:GetPropertyChangedSignal("Text"):Connect(clearRename)
suffix:GetPropertyChangedSignal("Text"):Connect(clearRename)
button("Preview rename selected objects",function()
    clearRename()
    if RunService:IsRunning() then error("Stop play testing before editing.",0) end
    local selected = Selection:Get()
    if #selected == 0 then error("Select objects to rename.",0) end
    if prefix.Text == "" and suffix.Text == "" then error("Enter a prefix or suffix.",0) end
    local plan, rows, proposed = {}, {}, {}
    for _, obj in ipairs(selected) do
        if not obj.Parent or obj.Parent == game or obj == game then
            error("Services and detached objects cannot be renamed here.",0)
        end
        local newName = prefix.Text .. obj.Name .. suffix.Text
        if #newName > 100 then error("Proposed names must be at most 100 bytes.",0) end
        local item = {object=obj,parent=obj.Parent,old=obj.Name,new=newName}
        table.insert(plan,item)
        proposed[obj] = newName
        table.insert(rows,obj:GetFullName().." -> "..newName)
    end
    -- Reject collisions instead of producing ambiguous sibling names.
    for _, item in ipairs(plan) do
        for _, sibling in ipairs(item.parent:GetChildren()) do
            if sibling ~= item.object and (proposed[sibling] or sibling.Name) == item.new then
                error("Rename would create duplicate siblings: "..item.new,0)
            end
        end
    end
    table.sort(rows)
    pendingRename = plan
    report(("Preview: %d selected objects. No objects changed.\nClick Apply previewed rename to commit.\n\n"):format(#plan)..table.concat(rows,"\n"))
end)
button("Apply previewed rename",function()
    if RunService:IsRunning() then error("Stop play testing before editing.",0) end
    local plan = pendingRename
    pendingRename = nil
    if not plan then error("Generate a fresh rename preview first.",0) end
    local selected, proposed = {}, {}
    local current = Selection:Get()
    for _, obj in ipairs(current) do selected[obj] = true end
    if #current ~= #plan then error("Selection changed; preview again.",0) end
    for _, item in ipairs(plan) do
        if not selected[item.object] or item.object.Parent ~= item.parent or item.object.Name ~= item.old then
            error("Selection or hierarchy changed; preview again.",0)
        end
        proposed[item.object] = item.new
    end
    for _, item in ipairs(plan) do
        for _, sibling in ipairs(item.parent:GetChildren()) do
            if sibling ~= item.object and (proposed[sibling] or sibling.Name) == item.new then
                error("Sibling name conflict; preview again.",0)
            end
        end
    end
    local recording = History:TryBeginRecording("RoStationRename","RoStation batch rename")
    if not recording then error("Unable to begin undo recording.",0) end
    local ok, err = pcall(function()
        for _, item in ipairs(plan) do item.object.Name = item.new end
    end)
    History:FinishRecording(recording,ok and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel)
    if not ok then error(err,0) end
    report(("Renamed %d selected objects. Undo with Ctrl+Z.\nName-based script references are not automatically updated."):format(#plan))
end)
button("Inspect part configuration",function()
    local rows, parts, unanchored, noncolliding = {}, 0, 0, 0
    for _, obj in ipairs(targets()) do
        if obj:IsA("BasePart") then
            parts += 1
            if not obj.Anchored then unanchored += 1 end
            if not obj.CanCollide then noncolliding += 1 end
            if not obj.Anchored or not obj.CanCollide then
                table.insert(rows,("%s | Anchored=%s | CanCollide=%s"):format(obj:GetFullName(),tostring(obj.Anchored),tostring(obj.CanCollide)))
            end
        end
    end
    table.sort(rows)
    report(("Parts: %d | Unanchored: %d | Non-colliding: %d\nConfiguration inventory only; these settings may be intentional.\n\n"):format(parts,unanchored,noncolliding)..table.concat(rows,"\n"))
end)
label("MESH / MAP / ANIMATION",28,15)
local Http = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local function mapSnapshot()
    local data = {schema="rostation.map.v1",counts={instances=0,parts=0,meshParts=0,specialMeshes=0,unanchored=0,collidable=0,shadowParts=0,lights=0,emitters=0,particleRate=0,animations=0},meshes={},examples={}}
    local ids = {}
    local function example(kind,obj)
        data.examples[kind] = data.examples[kind] or {}
        local list = data.examples[kind]
        if #list < 10 then table.insert(list,obj:GetFullName()) end
    end
    local c = data.counts
    for _, obj in ipairs(targets()) do
        c.instances += 1
        if obj:IsA("BasePart") then
            c.parts += 1
            if not obj.Anchored then c.unanchored += 1; example("unanchored",obj) end
            if obj.CanCollide then c.collidable += 1 end
            if obj.CastShadow then c.shadowParts += 1; example("shadowParts",obj) end
        end
        local meshId
        if obj:IsA("MeshPart") then c.meshParts += 1; meshId = obj.MeshId
        elseif obj:IsA("SpecialMesh") then c.specialMeshes += 1; meshId = obj.MeshId end
        if meshId and meshId ~= "" then
            ids[meshId] = (ids[meshId] or 0) + 1
        end
        if obj:IsA("Light") and obj.Enabled then c.lights += 1; example("lights",obj) end
        if obj:IsA("ParticleEmitter") and obj.Enabled then
            c.emitters += 1
            c.particleRate += obj.Rate
            example("emitters",obj)
        end
        if obj:IsA("Animation") then c.animations += 1 end
    end
    for id, count in pairs(ids) do table.insert(data.meshes,{id=id,count=count}) end
    table.sort(data.meshes,function(a,b) if a.count == b.count then return a.id < b.id end; return a.count > b.count end)
    c.uniqueMeshReferences = #data.meshes
    while #data.meshes > 100 do table.remove(data.meshes) end
    data.meshListTruncated = c.uniqueMeshReferences > #data.meshes
    return data
end
button("Mesh and map statistics",function()
    local data = mapSnapshot()
    local lines = {}
    for name,value in pairs(data.counts) do table.insert(lines,name..": "..tostring(value)) end
    table.sort(lines)
    table.insert(lines,"")
    table.insert(lines,"Most repeated mesh reference values:")
    for i = 1, math.min(20,#data.meshes) do
        local item = data.meshes[i]
        table.insert(lines,("%d | %s"):format(item.count,item.id))
    end
    report(table.concat(lines,"\n").."\n\nInventory only. No triangle, FPS, memory or draw-call measurement.")
end)
button("Export map audit JSON",function()
    local encoded = Http:JSONEncode(mapSnapshot())
    if #encoded > 47000 then error("Select a smaller scope for JSON export.",0) end
    report(encoded)
end)
button("Animation inventory",function()
    local rows, ids, missing, sequences = {}, {}, 0, 0
    for _, obj in ipairs(targets()) do
        if obj:IsA("Animation") then
            local id = obj.AnimationId
            if id == "" then missing += 1 else ids[id] = (ids[id] or 0) + 1 end
            table.insert(rows,obj:GetFullName().." | "..(id == "" and "[empty]" or id))
        elseif obj:IsA("KeyframeSequence") then
            sequences += 1
            local duration = 0
            local frames = obj:GetKeyframes()
            for _, frame in ipairs(frames) do duration = math.max(duration,frame.Time) end
            table.insert(rows,("%s | %d frames | %.3fs | Loop=%s"):format(obj:GetFullName(),#frames,duration,tostring(obj.Loop)))
        end
    end
    local unique = 0
    for _ in pairs(ids) do unique += 1 end
    table.sort(rows)
    report(("Animation objects: %d | Unique IDs: %d | Empty IDs: %d | Sequences: %d\n\n"):format(#rows-sequences,unique,missing,sequences)..table.concat(rows,"\n"))
end)
local function rigTree()
    local selected = Selection:Get()
    if #selected ~= 1 or not selected[1]:IsA("Model") then error("Select one Motor6D rig Model.",0) end
    local rig = selected[1]
    local rootPart = rig:FindFirstChild("HumanoidRootPart")
    if not rootPart or not rootPart:IsA("BasePart") then error("Rig needs HumanoidRootPart.",0) end
    local edges, incoming, names, nodes, visited = {}, {}, {}, {}, {}
    for _, motor in ipairs(rig:GetDescendants()) do
        if motor:IsA("Motor6D") then
            local a,b = motor.Part0,motor.Part1
            if a and b and a:IsDescendantOf(rig) and b:IsDescendantOf(rig) then
                if incoming[b] or b == rootPart then error("Unsupported multiple-parent or cyclic rig.",0) end
                incoming[b] = motor
                edges[a] = edges[a] or {}
                table.insert(edges[a],b)
            end
        end
    end
    local function visit(part,parent)
        if visited[part] or names[part.Name] then error("Rig tree must be acyclic with unique part names.",0) end
        visited[part] = true
        names[part.Name] = true
        local node = {name=part.Name,parent=parent,size={part.Size.X,part.Size.Y,part.Size.Z}}
        local motor = incoming[part]
        if motor then
            node.motor = motor.Name
            node.c0 = {motor.C0:GetComponents()}
            node.c1 = {motor.C1:GetComponents()}
        end
        table.insert(nodes,node)
        if #nodes > 64 then error("Rig exceeds 64 connected parts.",0) end
        for _, child in ipairs(edges[part] or {}) do visit(child,part.Name) end
    end
    visit(rootPart,"")
    if #nodes < 2 then error("No connected Motor6D joints found.",0) end
    for part in pairs(incoming) do if not visited[part] then error("Disconnected Motor6D tree.",0) end end
    return nodes
end
button("Export selected rig JSON",function()
    local encoded = Http:JSONEncode({schema="rostation.rig.v1",nodes=rigTree()})
    if #encoded > 47000 then error("Rig export too large; use a smaller supported rig.",0) end
    report(encoded)
end)
label("AI keyframe JSON / import",28,13)
local animationInput = append("TextBox",{Size=UDim2.new(1,-5,0,130),BackgroundColor3=panel,TextColor3=fg,TextSize=13,Font=Enum.Font.Code,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,TextWrapped=true,MultiLine=true,ClearTextOnFocus=false,PlaceholderText="Paste rostation.animation.v1 or v2 JSON here...",Text=""})
make("UICorner",animationInput,{CornerRadius=UDim.new(0,7)})
button("Import keyframe sequence to ServerStorage",function()
    if RunService:IsRunning() then error("Stop play testing before importing.",0) end
    if #animationInput.Text > 1500000 then error("Animation JSON exceeds size limit.",0) end
    local data = Http:JSONDecode(animationInput.Text)
    if type(data) ~= "table" or (data.schema ~= "rostation.animation.v1" and data.schema ~= "rostation.animation.v2") or type(data.frames) ~= "table" then error("Invalid animation schema.",0) end
    if #data.frames < 2 or #data.frames > 240 then error("Use 2-240 frames.",0) end
    if type(data.name) ~= "string" or #data.name < 1 or #data.name > 80 or type(data.loop) ~= "boolean" then error("Invalid animation name or loop.",0) end
    local priorities = {Idle=true,Movement=true,Action=true,Action2=true,Action3=true,Action4=true,Core=true}
    local priority = data.priority or "Action"
    if not priorities[priority] then error("Invalid animation priority.",0) end
    local nodes = rigTree()
    local allowed = {}
    for _, node in ipairs(nodes) do if node.parent ~= "" then allowed[node.name] = true end end
    local previous = -1
    local function finite(n) return type(n) == "number" and n == n and math.abs(n) < math.huge end
    local function validateVectors(vectors,limit)
        if type(vectors) ~= "table" then error("Expected joint vector map.",0) end
        for name, vector in pairs(vectors) do
            if not allowed[name] or type(vector) ~= "table" or #vector ~= 3 then error("Unknown joint or invalid vector: "..tostring(name),0) end
            for axis = 1,3 do
                if not finite(vector[axis]) or math.abs(vector[axis]) > limit then error("Joint vector outside permitted range.",0) end
            end
        end
    end
    local markerCount = 0
    for i, frame in ipairs(data.frames) do
        if type(frame) ~= "table" or not finite(frame.time) or frame.time < 0 or frame.time > 30 or frame.time <= previous or (i == 1 and frame.time ~= 0) or type(frame.rotations) ~= "table" then error("Invalid frame time or rotations.",0) end
        previous = frame.time
        validateVectors(frame.rotations,180)
        if frame.translations ~= nil then validateVectors(frame.translations,10) end
        if frame.markers ~= nil then
            if type(frame.markers) ~= "table" or #frame.markers > 16 then error("Invalid frame markers.",0) end
            for _, mark in ipairs(frame.markers) do
                markerCount += 1
                if markerCount > 128 or type(mark) ~= "table" or type(mark.name) ~= "string" or #mark.name < 1 or #mark.name > 64 or type(mark.value) ~= "string" or #mark.value > 256 then error("Invalid animation marker.",0) end
            end
        end
    end
    local sequence = Instance.new("KeyframeSequence")
    local recording
    local ok, err = pcall(function()
        sequence.Name = "RoStation_"..data.name
        sequence.Loop = data.loop
        sequence.Priority = Enum.AnimationPriority[priority]
        for _, frame in ipairs(data.frames) do
            local key = Instance.new("Keyframe")
            key.Time = frame.time
            key.Parent = sequence
            for _, item in ipairs(frame.markers or {}) do
                local mark = Instance.new("KeyframeMarker")
                mark.Name = item.name
                mark.Value = item.value
                key:AddMarker(mark)
            end
            local poses = {}
            for _, node in ipairs(nodes) do
                local pose = Instance.new("Pose")
                pose.Name = node.name
                local angles = frame.rotations[node.name] or {0,0,0}
                local shift = (frame.translations or {})[node.name] or {0,0,0}
                pose.CFrame = CFrame.new(shift[1],shift[2],shift[3]) * CFrame.Angles(math.rad(angles[1]),math.rad(angles[2]),math.rad(angles[3]))
                pose.EasingStyle = Enum.PoseEasingStyle.Linear
                pose.Parent = node.parent == "" and key or poses[node.parent]
                poses[node.name] = pose
            end
        end
        recording = History:TryBeginRecording("RoStationAnimationImport","RoStation animation import")
        if not recording then error("Unable to begin undo recording.",0) end
        sequence.Parent = ServerStorage
    end)
    if recording then History:FinishRecording(recording,ok and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel) end
    if not ok then sequence:Destroy(); error(err,0) end
    report(("Created %s | %d frames. Review in Studio; no asset published. Undo with Ctrl+Z."):format(sequence.Name,#data.frames))
end)
button("Clear report", function() clearRename(); report("Reports appear here.") end)
label("REPORT  /  Select text to copy",26,13)
filter = append("TextBox", {Size=UDim2.new(1,-5,0,32), BackgroundColor3=panel, TextColor3=fg, TextSize=13, Font=Enum.Font.Gotham, PlaceholderText="Filter report lines...", ClearTextOnFocus=false, Text=""})
make("UICorner",filter,{CornerRadius=UDim.new(0,7)})
output = append("TextBox", {Size=UDim2.new(1,-5,0,300), BackgroundColor3=panel, TextColor3=fg, TextSize=13, Font=Enum.Font.Code, TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top, TextWrapped=true, MultiLine=true, ClearTextOnFocus=false, TextEditable=false, Text="Reports appear here."})
make("UICorner",output,{CornerRadius=UDim.new(0,7)})
make("UIPadding",output,{PaddingTop=UDim.new(0,8),PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8)})
output:GetPropertyChangedSignal("TextBounds"):Connect(function() output.Size=UDim2.new(1,-5,0,math.max(300,output.TextBounds.Y+24)) end)
filter:GetPropertyChangedSignal("Text"):Connect(function()
    local query = string.lower(filter.Text)
    if query == "" then output.Text = lastReport; return end
    local matches = {}
    for _, line in ipairs(string.split(lastReport,"\n")) do
        if string.find(string.lower(line),query,1,true) then table.insert(matches,line) end
    end
    output.Text = #matches > 0 and table.concat(matches,"\n") or "No matching lines."
end)
local connection = Selection.SelectionChanged:Connect(function() clearRename(); status.Text=("%d object(s) selected"):format(#Selection:Get()) end)
toggle.Click:Connect(function() widget.Enabled=not widget.Enabled end)
widget:GetPropertyChangedSignal("Enabled"):Connect(function() toggle:SetActive(widget.Enabled) end)
toggle:SetActive(widget.Enabled)
plugin.Unloading:Connect(function() connection:Disconnect(); widget:Destroy() end)
