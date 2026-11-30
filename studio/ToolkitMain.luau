-- RoStation Developer Toolkit v1.0.0
-- Install as a local Roblox Studio plugin, not a runtime game script.
local Selection = game:GetService("Selection")
local History = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local Editor = game:GetService("ScriptEditorService")
local toolbar = plugin:CreateToolbar("RoStation")
local toggle = toolbar:CreateButton("RoStationToolkit", "Open developer toolkit", "", "Toolkit")
local widget = plugin:CreateDockWidgetPluginGuiAsync("RoStationToolkit_v1", DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 480, 820, 360, 600))
widget.Title = "RoStation | Developer Toolkit 1.0"
local function make(class, parent, props)
    local obj = Instance.new(class)
    for k, v in pairs(props) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local bg = Color3.fromRGB(15, 15, 17)
local panel = Color3.fromRGB(37, 37, 40)
local fg = Color3.fromRGB(240, 240, 242)
local muted = Color3.fromRGB(166, 166, 173)
local shell = make("Frame",widget,{Size=UDim2.fromScale(1,1),BackgroundColor3=bg,BorderSizePixel=0})
make("UIGradient",shell,{Color=ColorSequence.new(Color3.fromRGB(28,28,31),Color3.fromRGB(11,11,13)),Rotation=90})
make("TextLabel",shell,{Position=UDim2.fromOffset(16,12),Size=UDim2.new(1,-32,0,30),BackgroundTransparency=1,Text="ROSTATION",TextColor3=fg,TextSize=23,Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left})
make("TextLabel",shell,{Position=UDim2.fromOffset(17,43),Size=UDim2.new(1,-34,0,18),BackgroundTransparency=1,Text="DEVELOPER TOOLKIT / 1.0",TextColor3=muted,TextSize=11,Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left})
local nav = make("Frame",shell,{Position=UDim2.fromOffset(14,74),Size=UDim2.new(1,-28,0,68),BackgroundTransparency=1})
make("UIGridLayout",nav,{CellPadding=UDim2.fromOffset(6,6),CellSize=UDim2.new(1/3,-4,0,30),SortOrder=Enum.SortOrder.LayoutOrder})
local status = make("TextLabel",shell,{Position=UDim2.fromOffset(16,147),Size=UDim2.new(1,-32,0,24),BackgroundTransparency=1,Text="Select objects in Explorer to begin.",TextColor3=muted,TextSize=12,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
local pageHost = make("Frame",shell,{Position=UDim2.fromOffset(14,178),Size=UDim2.new(1,-28,1,-400),BackgroundTransparency=1})
local pages, navButtons, pageOrder = {}, {}, {}
local root
local activeTab = "World"
local function showTab(name)
    if not pages[name] then error("Unknown toolkit tab: "..tostring(name),0) end
    activeTab = name
    for key, page in pairs(pages) do
        page.Visible = key == name
        navButtons[key].BackgroundColor3 = key == name and Color3.fromRGB(230,230,233) or panel
        navButtons[key].TextColor3 = key == name and Color3.fromRGB(20,20,22) or muted
    end
end
local function setTab(name)
    if not pages[name] then error("Unknown toolkit tab: "..tostring(name),0) end
    root = pages[name]
end
for i, name in ipairs({"World","Build","Motion","Inspect","UI","Data"}) do
    local page = make("ScrollingFrame",pageHost,{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,ScrollBarImageColor3=Color3.fromRGB(116,116,123),Visible=name==activeTab})
    make("UIListLayout",page,{Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder})
    make("UIPadding",page,{PaddingBottom=UDim.new(0,12),PaddingRight=UDim.new(0,8)})
    pages[name], pageOrder[page] = page, 0
    local tabName = name
    local b = make("TextButton",nav,{LayoutOrder=i,BackgroundColor3=panel,TextColor3=muted,BorderSizePixel=0,Text=tabName,TextSize=12,Font=Enum.Font.GothamMedium,AutoButtonColor=true})
    make("UICorner",b,{CornerRadius=UDim.new(0,6)})
    navButtons[name] = b
    b.Activated:Connect(function() showTab(tabName) end)
end
setTab("World")
showTab("World")
local function append(class, props)
    pageOrder[root] = pageOrder[root] + 1
    props.LayoutOrder = pageOrder[root]
    return make(class, root, props)
end
local function label(text, height, size, color)
    return append("TextLabel",{Size=UDim2.new(1,-5,0,height or 28),BackgroundTransparency=1,Text=text,TextColor3=color or fg,TextSize=size or 14,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true})
end
local output
local lastReport = "Reports appear here."
local filter
local assetQuery
local function report(s)
    s = tostring(s)
    if #s > 48000 then
        local boundary = utf8.offset(s,0,48001)
        s = s:sub(1,(boundary or 48001)-1) .. "\n\n[Report truncated. Select fewer objects.]"
    end
    lastReport = s
    if filter then filter.Text = "" end
    if output then output.Text = s end
    status.Text = "Complete / " .. tostring(#Selection:Get()) .. " selected"
end
local function button(text, fn)
    local b = append("TextButton",{Size=UDim2.new(1,-5,0,36),BackgroundColor3=panel,TextColor3=fg,BorderSizePixel=0,Text=text,TextSize=13,Font=Enum.Font.GothamMedium,TextWrapped=true})
    make("UICorner",b,{CornerRadius=UDim.new(0,7)})
    make("UIStroke",b,{Color=Color3.fromRGB(64,64,69),Thickness=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
    make("UIGradient",b,{Color=ColorSequence.new(Color3.fromRGB(255,255,255),Color3.fromRGB(208,208,214)),Rotation=90})
    b.Activated:Connect(function()
        local ok, err = pcall(fn)
        if not ok then report("Error: "..tostring(err)); status.Text="Action failed / see report" end
    end)
    return b
end
local function field(placeholder)
    local box = append("TextBox",{Size=UDim2.new(1,-5,0,34),BackgroundColor3=Color3.fromRGB(24,24,27),TextColor3=fg,PlaceholderColor3=muted,TextSize=13,Font=Enum.Font.Gotham,PlaceholderText=placeholder,ClearTextOnFocus=false,Text="",TextXAlignment=Enum.TextXAlignment.Left})
    make("UICorner",box,{CornerRadius=UDim.new(0,6)})
    make("UIStroke",box,{Color=Color3.fromRGB(61,61,67),Thickness=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
    make("UIPadding",box,{PaddingLeft=UDim.new(0,10),PaddingRight=UDim.new(0,8)})
    return box
end
-- BEGIN WHAT_IF_ENGINE
local WorldLab = {}
do
    local LIMITATIONS = "A model of declared capabilities only; it does not execute scripts, measure runtime behavior, infer undeclared dependencies, or edit the live game."
    local function list(value, maximum, title)
        if type(value) ~= "table" or #value > maximum then error(title.." must be an array of at most "..maximum.." entries",0) end
        local n = #value
        local count = 0
        for k in pairs(value) do
            if type(k) ~= "number" or k % 1 ~= 0 or k < 1 or k > n then error(title.." must be a dense array",0) end
            count = count + 1
        end
        if count ~= n then error(title.." must be a dense array",0) end
        return n
    end
    local function text(value, maximum, title, empty)
        if type(value) ~= "string" or #value > maximum or (not empty and #value == 0) or value:find("\0",1,true) then error("Invalid "..title,0) end
        return value
    end
    local function keys(set)
        local result = {}
        for key, present in pairs(set) do if present then result[#result+1] = key end end
        table.sort(result)
        return result
    end
    local function difference(a,b)
        local result = {}
        for key in pairs(a) do if not b[key] then result[key] = true end end
        return result
    end
    local function capabilities(value,title)
        if value == nil then value = {} end
        list(value,32,title)
        local seen = {}
        for _, cap in ipairs(value) do
            if type(cap) ~= "string" or #cap > 64 or not cap:match("^[a-z][a-z0-9_.:%-]*$") or seen[cap] then error("Invalid or duplicate capability in "..title,0) end
            seen[cap] = true
        end
        return keys(seen)
    end
    function WorldLab.validate(snapshot)
        if type(snapshot) ~= "table" or snapshot.schema ~= "rostation.world.v1" then error("Expected rostation.world.v1",0) end
        if list(snapshot.systems,256,"systems") < 1 then error("World needs at least one declared system",0) end
        local systems, seen = {}, {}
        for _, item in ipairs(snapshot.systems) do
            if type(item) ~= "table" then error("Each system must be an object",0) end
            local id = text(item.id,80,"system id")
            if seen[id] then error("Duplicate system id: "..id,0) end
            seen[id] = true
            local enabled = item.enabled
            if enabled == nil then enabled = true end
            if type(enabled) ~= "boolean" then error("System enabled must be boolean",0) end
            local name, path = item.name,item.path
            if name == nil then name = id end
            if path == nil then path = "" end
            systems[#systems+1] = {id=id,name=text(name,256,"system name"),path=text(path,1024,"system path",true),enabled=enabled,provides=capabilities(item.provides,"provides"),requires=capabilities(item.requires,"requires")}
        end
        table.sort(systems,function(a,b) return a.id < b.id end)
        return {schema="rostation.world.v1",systems=systems}
    end
    local function disabledSet(disabled, byId)
        if disabled == nil then disabled = {} end
        list(disabled,256,"disabled ids")
        local result = {}
        for _, id in ipairs(disabled) do
            if type(id) ~= "string" or not byId[id] or result[id] then error("Disabled ids must be unique declared system ids",0) end
            result[id] = true
        end
        return result
    end
    local function evaluate(systems, disabled)
        local active,caps,byId,remaining,waiting,queue = {},{},{},{},{},{}
        for _, item in ipairs(systems) do
            byId[item.id] = item
            if item.enabled and not disabled[item.id] then
                remaining[item.id] = #item.requires
                if #item.requires == 0 then queue[#queue+1] = item.id end
                for _, cap in ipairs(item.requires) do
                    waiting[cap] = waiting[cap] or {}
                    waiting[cap][#waiting[cap]+1] = item.id
                end
            end
        end
        local head = 1
        while head <= #queue do
            local id = queue[head]
            head = head+1
            active[id] = true
            for _, cap in ipairs(byId[id].provides) do
                if not caps[cap] then
                    caps[cap] = true
                    for _, consumer in ipairs(waiting[cap] or {}) do
                        remaining[consumer] = remaining[consumer]-1
                        if remaining[consumer] == 0 then queue[#queue+1] = consumer end
                    end
                end
            end
        end
        return active,caps
    end
    local function index(systems)
        local byId, providers, all = {}, {}, {}
        for _, item in ipairs(systems) do
            byId[item.id],all[item.id] = item,true
            for _, cap in ipairs(item.provides) do
                providers[cap] = providers[cap] or {}
                providers[cap][#providers[cap]+1] = item.id
            end
        end
        return byId,providers,all
    end
    local function extended(path,step)
        local copy = {}
        for i,item in ipairs(path) do copy[i]=item end
        copy[#copy+1] = step
        return copy
    end
    local function providerSample(items)
        local result = {}
        for i = 1,math.min(16,#items) do result[i] = items[i] end
        return result
    end
    local function blockingPath(start,byId,providers,active,caps,disabled)
        local queue,seen,head,examined = {{id=start,path={}}},{[start]=true},1,0
        while head <= #queue do
            local entry = queue[head]
            head = head+1
            local id,path = entry.id,entry.path
            if #path >= 32 then
                return extended(path,{system_id=id,reason="dependency_trace_limit",note="Trace limited to 32 links; availability calculation remains exact."})
            end
            local item = byId[id]
            if disabled[id] then return extended(path,{system_id=id,reason="scenario_disabled"}) end
            if not item.enabled then return extended(path,{system_id=id,reason="baseline_disabled"}) end
            for _, cap in ipairs(item.requires) do
                if not caps[cap] then
                    local nextPath = extended(path,{system_id=id,missing_capability=cap})
                    local candidates = providers[cap] or {}
                    if #candidates == 0 then return extended(nextPath,{capability=cap,reason="no_declared_provider"}) end
                    for _, provider in ipairs(candidates) do
                        examined = examined+1
                        if examined > 2048 then return {{system_id=start,reason="dependency_trace_limit",note="See capability_providers for all alternatives in this dense graph."}} end
                        if not active[provider] and not seen[provider] then
                            seen[provider] = true
                            queue[#queue+1] = {id=provider,path=nextPath}
                        end
                    end
                end
            end
        end
        return {{system_id=start,reason="ungrounded_dependency_cycle"}}
    end
    function WorldLab.simulate(snapshot, disabled)
        local systems = WorldLab.validate(snapshot).systems
        local byId,providers,all = index(systems)
        local failures = disabledSet(disabled,byId)
        local baselineActive,baselineCaps = evaluate(systems,{})
        local active,caps = evaluate(systems,failures)
        local affected = difference(baselineActive,active)
        local preexisting = difference(all,baselineActive)
        local states = {}
        for _, item in ipairs(systems) do
            local id,state = item.id,"cascade_blocked"
            if active[id] then state="active"
            elseif failures[id] then state="disabled"
            elseif preexisting[id] then state="preexisting_blocked" end
            local missing = {}
            for _, cap in ipairs(item.requires) do
                if not caps[cap] then
                    local candidates,disabledProviders,blockedProviders = providers[cap] or {},{},{}
                    for _, provider in ipairs(candidates) do
                        if failures[provider] then disabledProviders[#disabledProviders+1] = provider
                        elseif not active[provider] then blockedProviders[#blockedProviders+1] = provider end
                    end
                    missing[#missing+1] = {capability=cap,provider_ids=providerSample(candidates),provider_count=#candidates,providers_truncated=#candidates>16,disabled_provider_ids=providerSample(disabledProviders),disabled_provider_count=#disabledProviders,blocked_provider_ids=providerSample(blockedProviders),blocked_provider_count=#blockedProviders}
                end
            end
            states[#states+1] = {id=id,name=item.name,path=item.path,status=state,missing_capabilities=missing,cause_path=active[id] and {} or blockingPath(id,byId,providers,active,caps,failures)}
        end
        return {schema="rostation.scenario.v1",disabled_system_ids=keys(failures),active_system_ids=keys(active),unavailable_system_ids=keys(difference(all,active)),affected_system_ids=keys(affected),newly_impacted_system_ids=keys(difference(affected,failures)),preexisting_blocked_system_ids=keys(preexisting),available_capabilities=keys(caps),lost_capabilities=keys(difference(baselineCaps,caps)),system_states=states,capability_providers=providers,baseline={active_system_ids=keys(baselineActive),unavailable_system_ids=keys(preexisting),available_capabilities=keys(baselineCaps)},cause_path_note="One illustrative obstruction path per unavailable system, at most 32 links. Per-system provider lists sample up to 16 ids; capability_providers contains all declared alternatives. A path alone does not prove all alternative failures.",limitations=LIMITATIONS}
    end
    function WorldLab.rank(snapshot, yieldFn)
        local systems = WorldLab.validate(snapshot).systems
        local _,_,all = index(systems)
        local baselineActive,baselineCaps = evaluate(systems,{})
        local rows = {}
        for _, id in ipairs(keys(baselineActive)) do
            local active,caps = evaluate(systems,{[id]=true})
            local affected = difference(baselineActive,active)
            local downstream = difference(affected,{[id]=true})
            rows[#rows+1] = {system_id=id,affected_system_ids=keys(affected),newly_impacted_system_ids=keys(downstream),downstream_count=#keys(downstream),affected_count=#keys(affected),lost_capabilities=keys(difference(baselineCaps,caps))}
            if yieldFn then yieldFn(#rows) end
        end
        table.sort(rows,function(a,b)
            if a.downstream_count ~= b.downstream_count then return a.downstream_count > b.downstream_count end
            if #a.lost_capabilities ~= #b.lost_capabilities then return #a.lost_capabilities > #b.lost_capabilities end
            return a.system_id < b.system_id
        end)
        return {schema="rostation.failure-ranking.v1",rankings=rows,excluded_preexisting_blocked_system_ids=keys(difference(all,baselineActive)),ranking_basis="Cascade count, then number of lost declared capabilities; not runtime risk or failure probability.",limitations=LIMITATIONS}
    end
end
-- END WHAT_IF_ENGINE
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
do
    setTab("World")
    local Http = game:GetService("HttpService")
    local Storage = game:GetService("ServerStorage")
    local scopeRoots, scopeVersion = {},0
    local lastDisabled = nil
    label("WHAT-IF LAB",30,18)
    label("Rehearse system failures and see the chain of impact before changing your game.",48,13,muted)
    local summary = label("NO WORLD CAPTURED\nStart with the example or select your registered scope.",56,13)
    local function trim(value) return value:match("^%s*(.-)%s*$") end
    local function commaList(value)
        if type(value) ~= "string" then error("Capability metadata must be comma-separated text.",0) end
        if trim(value) == "" then return {} end
        local result = {}
        for _, part in ipairs(string.split(value,",")) do
            local item = trim(part)
            if item == "" then error("Remove empty entries between commas.",0) end
            table.insert(result,item)
        end
        return result
    end
    local function live(obj) return obj == game or obj:IsDescendantOf(game) end
    local function collect()
        if #scopeRoots == 0 then error("Capture a scope first. Its registered systems are used even after the selection changes.",0) end
        local seen,systems,objects,inspected = {},{},{},0
        local function inspect(obj)
            if seen[obj] then return end
            seen[obj] = true
            inspected = inspected + 1
            if inspected > 100000 then error("Scope exceeds 100,000 objects. Capture a smaller scope.",0) end
            local id = obj:GetAttribute("RoStationSystemId")
            if id ~= nil then
                local enabled = obj:GetAttribute("RoStationEnabled")
                if enabled == nil then enabled = true end
                local provides = obj:GetAttribute("RoStationProvides")
                local requires = obj:GetAttribute("RoStationRequires")
                table.insert(systems,{id=id,name=obj.Name,path=obj:GetFullName(),enabled=enabled,provides=commaList(provides == nil and "" or provides),requires=commaList(requires == nil and "" or requires)})
                if type(id)=="string" then objects[id]=obj end
            end
        end
        for _, scope in ipairs(scopeRoots) do
            if not live(scope) then error("A captured root was removed. Capture the scope again.",0) end
            inspect(scope)
            for _, obj in ipairs(scope:GetDescendants()) do inspect(obj) end
        end
        return WorldLab.validate({schema="rostation.world.v1",systems=systems}),objects
    end
    local function fingerprint(world)
        local chunks = {}
        local function add(value) chunks[#chunks+1] = tostring(#value)..":"..value end
        for _, item in ipairs(world.systems) do
            add(item.id); add(item.name); add(item.path); add(tostring(item.enabled))
            add(table.concat(item.provides,",")); add(table.concat(item.requires,","))
        end
        return table.concat(chunks,"|")
    end
    local function render(result)
        summary.Text = ("%d ACTIVE / %d CASCADE / %d ALREADY BLOCKED\n%d disabled in rehearsal; live objects unchanged."):format(#result.active_system_ids,#result.newly_impacted_system_ids,#result.preexisting_blocked_system_ids,#result.disabled_system_ids)
        local rows = {"WHAT-IF REHEARSAL",summary.Text,"","Declared capabilities only. No scripts ran and no gameplay objects were disabled.",""}
        for _, state in ipairs(result.system_states) do
            local missing = {}
            for _, item in ipairs(state.missing_capabilities) do table.insert(missing,item.capability) end
            table.insert(rows,("[%s] %s | %s%s"):format(state.status,state.id,state.name,#missing>0 and (" | missing: "..table.concat(missing,", ")) or ""))
        end
        table.insert(rows,"\nLost capabilities: "..(#result.lost_capabilities>0 and table.concat(result.lost_capabilities,", ") or "none"))
        table.insert(rows,"\nRequires = ALL. Providers = ANY. Unsupported cycles stay blocked.")
        report(table.concat(rows,"\n"))
    end
    local function simulate(disabled)
        local world,objects = collect()
        local result = WorldLab.simulate(world,disabled)
        lastDisabled = result.disabled_system_ids
        render(result)
        return result,objects
    end
    button("Create example world",function()
        if RunService:IsRunning() then error("Stop play testing before creating the example.",0) end
        local demo = Instance.new("Folder")
        demo.Name = "RoStation_WhatIf_Demo"
        local n = 1
        while Storage:FindFirstChild(demo.Name) do n = n + 1; demo.Name="RoStation_WhatIf_Demo_"..n end
        local definitions = {
            {"fuel","FuelReserve","fuel",""},
            {"grid","MainPower","power",""},
            {"backup","BackupGenerator","power","fuel"},
            {"hospital","RecoveryStation","healing","power"},
            {"garage","VehicleBay","vehicles","power"},
            {"dispatch","ResponseHub","response","power,vehicles"},
        }
        for _, item in ipairs(definitions) do
            local child = Instance.new("Folder")
            child.Name = item[2]
            child:SetAttribute("RoStationSystemId",item[1])
            child:SetAttribute("RoStationProvides",item[3])
            child:SetAttribute("RoStationRequires",item[4])
            child:SetAttribute("RoStationEnabled",true)
            child.Parent = demo
        end
        local recording = History:TryBeginRecording("RoStationWhatIfDemo","RoStation example world")
        if not recording then demo:Destroy(); error("Unable to begin undo recording.",0) end
        local ok,err = pcall(function() demo.Parent=Storage end)
        History:FinishRecording(recording,ok and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel)
        if not ok then demo:Destroy(); error(err,0) end
        scopeRoots,scopeVersion = {demo},scopeVersion+1
        Selection:Set({demo})
        simulate({})
        status.Text = "Example ready / try disabling grid, then grid + backup"
    end)
    button("Capture selected scope",function()
        local selected = Selection:Get()
        if #selected == 0 then error("Select a model or folder containing registered systems.",0) end
        local previous = scopeRoots
        scopeRoots = selected
        local ok,err = pcall(collect)
        if not ok then scopeRoots=previous; error(err,0) end
        scopeVersion = scopeVersion + 1
        simulate({})
    end)
    button("Run baseline",function() simulate({}) end)
    local failureIds = field("Disable IDs: grid, backup (or select registered systems)")
    button("Rehearse selected failures",function()
        local disabled = commaList(failureIds.Text)
        if #disabled == 0 then
            local _,objects = collect()
            local seen = {}
            for _, obj in ipairs(Selection:Get()) do
                local id = obj:GetAttribute("RoStationSystemId")
                if type(id)~="string" or objects[id]~=obj then error("Select registered systems inside the captured scope, or enter their IDs.",0) end
                if not seen[id] then seen[id]=true; table.insert(disabled,id) end
            end
        end
        if #disabled == 0 then error("Select systems to fail, or enter IDs.",0) end
        simulate(disabled)
    end)
    button("Select newly impacted objects",function()
        if not lastDisabled then error("Run a rehearsal first.",0) end
        local result,objects = simulate(lastDisabled)
        local selection = {}
        for _, id in ipairs(result.newly_impacted_system_ids) do table.insert(selection,objects[id]) end
        if #selection>0 then Selection:Set(selection) else status.Text="No cascade impact / selection unchanged" end
    end)
    local rankingBusy = false
    button("Rank single-system failure impact",function()
        if rankingBusy then error("A ranking is already running.",0) end
        local world = collect()
        local version = scopeVersion
        local signature = fingerprint(world)
        rankingBusy = true
        local ok,result = pcall(function()
            return WorldLab.rank(world,function(count)
                if count%4==0 then
                    status.Text = ("Rehearsing single failures / %d checked"):format(count)
                    task.wait()
                    if scopeVersion~=version then error("Scope changed during ranking. Run it again.",0) end
                end
            end)
        end)
        rankingBusy = false
        if not ok then error(result,0) end
        local current = collect()
        if scopeVersion~=version or fingerprint(current)~=signature then error("World metadata changed during ranking. Run it again.",0) end
        local rows = {"SINGLE-SYSTEM FAILURE RANKING","Sorted by downstream affected systems, then lost capabilities.","Declared dependency impact; not failure probability.",""}
        for i,item in ipairs(result.rankings) do
            table.insert(rows,("%d. %s | %d downstream | %d total | lost: %s"):format(i,item.system_id,item.downstream_count,item.affected_count,table.concat(item.lost_capabilities,", ")))
        end
        report(table.concat(rows,"\n"))
    end)
    button("Export captured world JSON",function()
        local world = collect()
        local encoded = Http:JSONEncode(world)
        if #encoded>47000 then error("World JSON exceeds the report limit. Capture a smaller scope.",0) end
        report(encoded)
    end)
    button("Clear captured scope",function()
        scopeRoots,lastDisabled,scopeVersion = {},nil,scopeVersion+1
        summary.Text="NO WORLD CAPTURED\nRegister systems, then capture their containing folder."
        report("Captured scope cleared. Registered metadata and live objects are unchanged.")
    end)
    label("REGISTER A SYSTEM",30,15)
    label("Select one object. Declare its capabilities and requirements. Saving changes only its RoStation metadata and supports undo.",62,12,muted)
    local systemId = field("System ID (unique within captured scope)")
    local provides = field("Provides: power, vehicles")
    local requires = field("Requires: fuel (all required; blank = independent)")
    local enabled = field("Baseline enabled: true or false")
    enabled.Text = "true"
    local function selectedObject()
        local selected = Selection:Get()
        if #selected~=1 or not selected[1]:IsDescendantOf(game) or selected[1].Parent==game then error("Select one live object below a service; service roots are excluded.",0) end
        return selected[1]
    end
    button("Load selected system metadata",function()
        local obj = selectedObject()
        systemId.Text = tostring(obj:GetAttribute("RoStationSystemId") or "")
        provides.Text = tostring(obj:GetAttribute("RoStationProvides") or "")
        requires.Text = tostring(obj:GetAttribute("RoStationRequires") or "")
        local value = obj:GetAttribute("RoStationEnabled")
        enabled.Text = value==false and "false" or "true"
        report("Loaded metadata from "..obj:GetFullName()..". Edit fields, then Save.")
    end)
    button("Save selected system metadata",function()
        if RunService:IsRunning() then error("Stop play testing before editing system metadata.",0) end
        local obj = selectedObject()
        local value = trim(enabled.Text):lower()
        if value~="true" and value~="false" then error("Baseline enabled must be true or false.",0) end
        local item = WorldLab.validate({schema="rostation.world.v1",systems={{id=trim(systemId.Text),name=obj.Name,path=obj:GetFullName(),enabled=value=="true",provides=commaList(provides.Text),requires=commaList(requires.Text)}}}).systems[1]
        local recording = History:TryBeginRecording("RoStationWorldMetadata","RoStation system metadata")
        if not recording then error("Unable to begin undo recording.",0) end
        local ok,err = pcall(function()
            obj:SetAttribute("RoStationSystemId",item.id)
            obj:SetAttribute("RoStationProvides",table.concat(item.provides,","))
            obj:SetAttribute("RoStationRequires",table.concat(item.requires,","))
            obj:SetAttribute("RoStationEnabled",item.enabled)
            if #scopeRoots>0 then collect() end
        end)
        History:FinishRecording(recording,ok and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel)
        if not ok then error(err,0) end
        scopeVersion = scopeVersion + 1
        lastDisabled = nil
        summary.Text="METADATA UPDATED\nRun baseline or rehearse failures to refresh results."
        report("Saved declared capabilities for "..item.id..". Undo with Ctrl+Z. This does not enable or disable scripts.")
    end)
    label("Capability keys use lowercase letters, digits, _, ., :, or -. Requirements are AND; alternative providers are OR. Capture is refreshed on every run.",64,11,muted)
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
setTab("Inspect")
label("PROJECT INSPECTOR",28,16)
label("Local read-only reports for the current selection.",36,12,muted)
button("Scan asset references", function()
    local refs, counts = collectAssets(targets())
    local rows, repeated, unique = {}, {}, 0
    for value, count in pairs(counts) do
        unique = unique + 1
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
                total = total + lines
                table.insert(rows, ("%s | %s | %d lines%s"):format(obj:GetFullName(), obj.ClassName, lines, #flags>0 and (" | "..table.concat(flags,", ")) or ""))
            else
                unreadable = unreadable + 1
                table.insert(rows,obj:GetFullName() .. " | Source unavailable")
            end
        end
    end
    table.sort(rows)
    report(("Scripts: %d | Readable lines: %d | Unreadable: %d\nHeuristic review only; not a Luau linter.\n\n"):format(#rows,total,unreadable)..table.concat(rows,"\n"))
end)
button("Inspect scene counts", function()
    local counts, total = {}, 0
    for _, obj in ipairs(targets()) do counts[obj.ClassName]=(counts[obj.ClassName] or 0)+1; total = total + 1 end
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
            if obj:IsA("RemoteEvent") then events = events + 1
            elseif obj:IsA("RemoteFunction") then functions = functions + 1
            else unreliable = unreliable + 1 end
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
                inspected = inspected + 1
                for lineNumber, line in ipairs(string.split(src,"\n")) do
                    for _, rule in ipairs(rules) do
                        if line:find(rule.pattern) then
                            table.insert(rows,("%s:%d | %s"):format(obj:GetFullName(),lineNumber,rule.label))
                        end
                    end
                end
            else
                unavailable = unavailable + 1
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
            total = total + 1
            local flags = {}
            if not obj.Visible then hidden = hidden + 1; table.insert(flags,"Visible=false") end
            if obj.AbsoluteSize.X <= 0 or obj.AbsoluteSize.Y <= 0 then
                zero = zero + 1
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
        for _, item in ipairs(snapshots) do occupied = occupied + item.span end
        local gap = (maxEdge-minEdge-occupied)/(#snapshots-1)
        if gap < 0 then error("Not enough space for non-overlapping distribution.",0) end
        local nextStart = minEdge
        for _, item in ipairs(snapshots) do
            item.delta = nextStart-item.start
            nextStart = nextStart + item.span+gap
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
setTab("UI")
label("LAYOUT STUDIO",28,16)
label("Align and distribute selected sibling UI objects with undo.",38,12,muted)
for _, mode in ipairs({"left", "top", "right", "bottom", "center X", "center Y", "distribute X", "distribute Y"}) do
    local alignmentMode = mode
    button("Align selected UI " .. alignmentMode,function() align(alignmentMode) end)
end
setTab("Inspect")
label("OBJECT SEARCH / BATCH EDIT",28,15)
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
            parts = parts + 1
            if not obj.Anchored then unanchored = unanchored + 1 end
            if not obj.CanCollide then noncolliding = noncolliding + 1 end
            if not obj.Anchored or not obj.CanCollide then
                table.insert(rows,("%s | Anchored=%s | CanCollide=%s"):format(obj:GetFullName(),tostring(obj.Anchored),tostring(obj.CanCollide)))
            end
        end
    end
    table.sort(rows)
    report(("Parts: %d | Unanchored: %d | Non-colliding: %d\nConfiguration inventory only; these settings may be intentional.\n\n"):format(parts,unanchored,noncolliding)..table.concat(rows,"\n"))
end)
setTab("Data")
label("LOCAL AI DIRECTOR",28,16)
label("Open Start-Director.bat from your release folder (Python 3.10+). Enter your own API key in the local workspace's Connection panel. Export a world or rig below, then import generated animation JSON here.",94,12,muted)
button("Show AI workspace workflow",function()
    report("OPTIONAL AI WORKSPACE\n\n1. Run Start-Director.bat, or python3 mcp/director_app.py.\n2. Open http://127.0.0.1:8766 on that computer.\n3. Enter your own API key in Connection. AI generation uses your API billing.\n4. World: export the World tab's registered scope and explore a branching rehearsal.\n5. Motion: export the actual selected rig, generate a clip, and paste its JSON below.\n6. Edit the imported KeyframeSequence in Motion.\n\nRoad, building, motion editing and What-If tools work without an API key. The API key stays in the local companion process, not in this place.")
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
        c.instances = c.instances + 1
        if obj:IsA("BasePart") then
            c.parts = c.parts + 1
            if not obj.Anchored then c.unanchored = c.unanchored + 1; example("unanchored",obj) end
            if obj.CanCollide then c.collidable = c.collidable + 1 end
            if obj.CastShadow then c.shadowParts = c.shadowParts + 1; example("shadowParts",obj) end
        end
        local meshId
        if obj:IsA("MeshPart") then c.meshParts = c.meshParts + 1; meshId = obj.MeshId
        elseif obj:IsA("SpecialMesh") then c.specialMeshes = c.specialMeshes + 1; meshId = obj.MeshId end
        if meshId and meshId ~= "" then
            ids[meshId] = (ids[meshId] or 0) + 1
        end
        if obj:IsA("Light") and obj.Enabled then c.lights = c.lights + 1; example("lights",obj) end
        if obj:IsA("ParticleEmitter") and obj.Enabled then
            c.emitters = c.emitters + 1
            c.particleRate = c.particleRate + obj.Rate
            example("emitters",obj)
        end
        if obj:IsA("Animation") then c.animations = c.animations + 1 end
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
            if id == "" then missing = missing + 1 else ids[id] = (ids[id] or 0) + 1 end
            table.insert(rows,obj:GetFullName().." | "..(id == "" and "[empty]" or id))
        elseif obj:IsA("KeyframeSequence") then
            sequences = sequences + 1
            local duration = 0
            local frames = obj:GetKeyframes()
            for _, frame in ipairs(frames) do duration = math.max(duration,frame.Time) end
            table.insert(rows,("%s | %d frames | %.3fs | Loop=%s"):format(obj:GetFullName(),#frames,duration,tostring(obj.Loop)))
        end
    end
    local unique = 0
    for _ in pairs(ids) do unique = unique + 1 end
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
            if not a or not b or not a:IsDescendantOf(rig) or not b:IsDescendantOf(rig) then
                error("Every Motor6D must connect two parts inside the selected rig: "..motor:GetFullName(),0)
            end
            if incoming[b] or b == rootPart then error("Unsupported multiple-parent or cyclic rig.",0) end
            incoming[b] = motor
            edges[a] = edges[a] or {}
            table.insert(edges[a],b)
        end
    end
    local function visit(part,parent)
        if #part.Name<1 or #part.Name>100 or part.Name:find("\0",1,true) then error("Rig part names must contain 1-100 UTF-8 bytes without null characters.",0) end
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
        local children = edges[part] or {}
        table.sort(children,function(a,b) return a.Name < b.Name end)
        for _, child in ipairs(children) do visit(child,part.Name) end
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
    local function arraySize(value,minCount,maxCount,title)
        if type(value)~="table" or #value<minCount or #value>maxCount then error("Invalid "..title.." length.",0) end
        local count = 0
        for key in pairs(value) do
            if type(key)~="number" or key%1~=0 or key<1 or key>#value then error(title.." must be a dense JSON array.",0) end
            count = count+1
        end
        if count~=#value then error(title.." must be a dense JSON array.",0) end
    end
    arraySize(data.frames,2,240,"frames")
    if type(data.name)~="string" or #data.name<1 or #data.name>80 or data.name:find("\0",1,true) or type(data.loop)~="boolean" then error("Invalid animation name or loop.",0) end
    local priorities = {Idle=true,Movement=true,Action=true,Action2=true,Action3=true,Action4=true,Core=true}
    local priority = data.priority
    if priority == nil then priority = "Action" end
    if type(priority)~="string" or not priorities[priority] then error("Invalid animation priority.",0) end
    local nodes = rigTree()
    local allowed = {}
    for _, node in ipairs(nodes) do if node.parent ~= "" then allowed[node.name] = true end end
    local previous = -1
    local function finite(n) return type(n) == "number" and n == n and math.abs(n) < math.huge end
    local function validateVectors(vectors,limit)
        if type(vectors) ~= "table" then error("Expected joint vector map.",0) end
        for name, vector in pairs(vectors) do
            if not allowed[name] then error("Unknown joint: "..tostring(name),0) end
            arraySize(vector,3,3,"joint vector")
            for axis = 1,3 do
                if not finite(vector[axis]) or math.abs(vector[axis]) > limit then error("Joint vector outside permitted range.",0) end
            end
        end
    end
    local markerCount = 0
    for i, frame in ipairs(data.frames) do
        if type(frame) ~= "table" or not finite(frame.time) or frame.time < 0 or frame.time > 30 or frame.time <= previous or (i>1 and frame.time-previous<0.000001) or (i == 1 and frame.time ~= 0) or type(frame.rotations) ~= "table" then error("Invalid frame time or rotations.",0) end
        previous = frame.time
        validateVectors(frame.rotations,180)
        if frame.translations ~= nil then validateVectors(frame.translations,10) end
        if frame.markers ~= nil then
            arraySize(frame.markers,0,16,"frame markers")
            for _, mark in ipairs(frame.markers) do
                markerCount = markerCount + 1
                if markerCount > 128 or type(mark) ~= "table" or type(mark.name) ~= "string" or #mark.name < 1 or #mark.name > 64 or type(mark.value) ~= "string" or #mark.value > 256 or mark.name:find("\0",1,true) or mark.value:find("\0",1,true) then error("Invalid animation marker.",0) end
            end
        end
    end
    if data.loop then
        local first,last = data.frames[1],data.frames[#data.frames]
        for name in pairs(allowed) do
            for _, channel in ipairs({"rotations","translations"}) do
                local start = (first[channel] or {})[name] or {0,0,0}
                local finish = (last[channel] or {})[name] or {0,0,0}
                for axis=1,3 do
                    if math.abs(start[axis]-finish[axis])>0.000001 then error("Loop endpoints must match for every joint rotation and translation.",0) end
                end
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
local unloadCallbacks = {}
local extensionContext = {append=append,label=label,button=button,field=field,report=report,make=make,Selection=Selection,History=History,RunService=RunService,setTab=setTab,showTab=showTab,onUnload=function(fn) table.insert(unloadCallbacks,fn) end}
-- ROSTATION_EXTENSIONS
local reportPanel = make("Frame",shell,{Position=UDim2.new(0,14,1,-210),Size=UDim2.new(1,-28,0,198),BackgroundTransparency=1})
make("Frame",reportPanel,{Size=UDim2.new(1,0,0,1),BackgroundColor3=Color3.fromRGB(62,62,67),BorderSizePixel=0})
make("TextLabel",reportPanel,{Position=UDim2.fromOffset(0,8),Size=UDim2.new(1,-72,0,22),BackgroundTransparency=1,Text="REPORT / select text to copy",TextColor3=muted,TextSize=11,Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left})
local clearReport = make("TextButton",reportPanel,{Position=UDim2.new(1,-64,0,6),Size=UDim2.fromOffset(64,24),BackgroundColor3=panel,TextColor3=fg,Text="Clear",TextSize=11,BorderSizePixel=0,Font=Enum.Font.Gotham})
make("UICorner",clearReport,{CornerRadius=UDim.new(0,4)})
clearReport.Activated:Connect(function() clearRename(); report("Reports appear here.") end)
filter = make("TextBox",reportPanel,{Position=UDim2.fromOffset(0,36),Size=UDim2.new(1,0,0,28),BackgroundColor3=panel,TextColor3=fg,PlaceholderColor3=muted,TextSize=12,Font=Enum.Font.Gotham,PlaceholderText="Filter report lines...",ClearTextOnFocus=false,Text=""})
make("UICorner",filter,{CornerRadius=UDim.new(0,5)})
local reportScroll = make("ScrollingFrame",reportPanel,{Position=UDim2.fromOffset(0,71),Size=UDim2.new(1,0,1,-71),BackgroundColor3=Color3.fromRGB(19,19,22),BorderSizePixel=0,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,ScrollBarImageColor3=muted})
make("UICorner",reportScroll,{CornerRadius=UDim.new(0,5)})
output = make("TextBox",reportScroll,{Position=UDim2.fromOffset(8,7),Size=UDim2.new(1,-24,0,110),BackgroundTransparency=1,TextColor3=fg,TextSize=12,Font=Enum.Font.Code,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,TextWrapped=true,MultiLine=true,ClearTextOnFocus=false,TextEditable=false,Text=lastReport})
output:GetPropertyChangedSignal("TextBounds"):Connect(function() output.Size=UDim2.new(1,-24,0,math.max(110,output.TextBounds.Y+14)) end)
filter:GetPropertyChangedSignal("Text"):Connect(function()
    local query = string.lower(filter.Text)
    if query == "" then output.Text=lastReport; return end
    local matches = {}
    for _, line in ipairs(string.split(lastReport,"\n")) do
        if string.find(string.lower(line),query,1,true) then table.insert(matches,line) end
    end
    output.Text = #matches>0 and table.concat(matches,"\n") or "No matching lines."
end)
showTab("World")
local connection = Selection.SelectionChanged:Connect(function() clearRename(); status.Text=("%d object(s) selected"):format(#Selection:Get()) end)
toggle.Click:Connect(function() widget.Enabled=not widget.Enabled end)
widget:GetPropertyChangedSignal("Enabled"):Connect(function() toggle:SetActive(widget.Enabled) end)
toggle:SetActive(widget.Enabled)
plugin.Unloading:Connect(function()
    connection:Disconnect()
    for _, cleanup in ipairs(unloadCallbacks) do pcall(cleanup) end
    widget:Destroy()
end)
