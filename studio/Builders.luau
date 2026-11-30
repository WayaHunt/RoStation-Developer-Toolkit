-- Deterministic offline geometry tools. No scripts or network calls are generated.
return function(ctx)
    ctx.setTab("Build")
    local Selection, History, RunService = ctx.Selection, ctx.History, ctx.RunService
    local Http = game:GetService("HttpService")
    local MAX_PARTS = 3000
    local pendingRoad, pendingBuilding

    local function finite(n)
        return type(n) == "number" and n == n and math.abs(n) < math.huge
    end

    local function number(box, label, minimum, maximum, integer)
        local n = tonumber(box.Text)
        if not finite(n) or n < minimum or n > maximum or (integer and n % 1 ~= 0) then
            error(label .. " must be " .. (integer and "an integer " or "") .. minimum .. "-" .. maximum .. ".", 0)
        end
        return n
    end

    local function editMode()
        if RunService:IsRunning() then error("Stop play testing before planning or building.", 0) end
    end

    local function positionOK(p)
        return finite(p.X) and finite(p.Y) and finite(p.Z)
            and math.abs(p.X) <= 100000 and math.abs(p.Y) <= 100000 and math.abs(p.Z) <= 100000
    end

    local function add(plan, name, size, cf, material, color, options)
        if #plan.parts >= MAX_PARTS then error("Build exceeds " .. MAX_PARTS .. " Parts; reduce size or detail.", 0) end
        if size.X <= 0 or size.Y <= 0 or size.Z <= 0
            or size.X > 2048 or size.Y > 2048 or size.Z > 2048 or not positionOK(cf.Position) then
            error("Generated geometry exceeds supported bounds.", 0)
        end
        table.insert(plan.parts, {name=name, size=size, cf=cf, material=material, color=color, options=options or {}})
    end

    local function build(plan)
        editMode()
        local model = Instance.new("Model")
        model.Name = "RoStation_" .. plan.kind
        local recording
        local ok, err = pcall(function()
            model:SetAttribute("RoStationGenerated", plan.kind)
            model:SetAttribute("RoStationVersion", "1.0.0")
            for _, item in ipairs(plan.parts) do
                local part = Instance.new("Part")
                part.Name = item.name
                part.Size = item.size
                part.CFrame = item.cf
                part.Material = item.material
                part.Color = item.color
                part.Anchored = true
                part.CanCollide = item.options.collide ~= false
                part.CanTouch = false
                part.CanQuery = true
                part.CastShadow = item.options.shadow ~= false
                part.Transparency = item.options.transparency or 0
                part.TopSurface = Enum.SurfaceType.Smooth
                part.BottomSurface = Enum.SurfaceType.Smooth
                part.Parent = model
            end
            recording = History:TryBeginRecording("RoStationBuild", "RoStation " .. plan.kind .. " build")
            if not recording then error("Unable to begin undo recording.", 0) end
            model.Parent = workspace
            History:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
            recording = nil
        end)
        if not ok then
            model:Destroy()
            if recording then pcall(function() History:FinishRecording(recording, Enum.FinishRecordingOperation.Cancel) end) end
            error(err, 0)
        end
        Selection:Set({model})
        ctx.report("Created " .. model.Name .. " | " .. #plan.parts .. " anchored Parts. Undo with Ctrl+Z.\n\n"
            .. plan.summary .. "\n\n" .. plan.limitations)
    end

    local function input(label, placeholder, default)
        ctx.label(label, 20, 12)
        local box = ctx.field(placeholder)
        box.Text = tostring(default)
        box:GetPropertyChangedSignal("Text"):Connect(function() pendingRoad=nil; pendingBuilding=nil end)
        return box
    end

    ctx.label("ROAD / SPLINE BUILDER", 28, 16)
    ctx.label("Select 2-48 waypoint Parts. Give every point a unique numeric RouteIndex, or use distinct sortable names such as 01, 02, 03. Front/back heights follow your points.", 72, 12)
    local roadWidth = input("Road width (studs)", "8-64", 24)
    local roadLanes = input("Lane count", "1-4", 2)
    local roadStep = input("Sample spacing (studs)", "2-16", 6)
    local walkWidth = input("Sidewalk width per side (0 disables)", "0-8", 4)

    local function routePoints()
        local selected = Selection:Get()
        if #selected < 2 or #selected > 48 then error("Select 2-48 waypoint BaseParts.", 0) end
        local points, indexed, plain = {}, 0, 0
        for _, obj in ipairs(selected) do
            if not obj:IsA("BasePart") or not obj:IsDescendantOf(workspace) then error("Waypoints must be BaseParts in Workspace.", 0) end
            local order = obj:GetAttribute("RouteIndex")
            if order ~= nil then
                if not finite(order) then error("RouteIndex must be a finite number.", 0) end
                indexed = indexed + 1
            else
                plain = plain + 1
            end
            if not positionOK(obj.Position) then error("Waypoint is outside supported world coordinates.", 0) end
            table.insert(points, {object=obj, position=obj.Position, order=order, name=obj.Name})
        end
        if indexed > 0 and plain > 0 then error("Set RouteIndex on every selected point, or on none of them.", 0) end
        table.sort(points, function(a,b)
            if indexed > 0 then return a.order < b.order end
            return a.name < b.name
        end)
        for i = 2, #points do
            if (indexed > 0 and points[i].order == points[i-1].order)
                or (indexed == 0 and points[i].name == points[i-1].name) then
                error("Waypoint order is ambiguous: use unique RouteIndex values or distinct names.", 0)
            end
            if (points[i].position - points[i-1].position).Magnitude < 2 then
                error("Consecutive waypoints must be at least 2 studs apart.", 0)
            end
        end
        return points
    end

    local function catmull(p0,p1,p2,p3,t)
        local t2, t3 = t*t, t*t*t
        return (p1*2 + (p2-p0)*t + (p0*2-p1*5+p2*4-p3)*t2 + (-p0+p1*3-p2*3+p3)*t3)*0.5
    end

    local function planRoad()
        editMode()
        local width = number(roadWidth,"Road width",8,64)
        local lanes = number(roadLanes,"Lane count",1,4,true)
        local spacing = number(roadStep,"Sample spacing",2,16)
        local sidewalk = number(walkWidth,"Sidewalk width",0,8)
        if width/lanes < 4 then error("Each lane needs at least 4 studs of width.", 0) end
        local points = routePoints()
        local signature = {width,lanes,spacing,sidewalk}
        for _, point in ipairs(points) do
            table.insert(signature, {point.object:GetFullName(),point.position.X,point.position.Y,point.position.Z,point.order or point.name})
        end
        local plan = {kind="Road",parts={},signature=Http:JSONEncode(signature)}
        local samples = {points[1].position}
        for i = 1, #points-1 do
            local p1,p2 = points[i].position,points[i+1].position
            local p0 = i>1 and points[i-1].position or (p1*2-p2)
            local p3 = i+2<=#points and points[i+2].position or (p2*2-p1)
            local count = math.max(2,math.ceil((p2-p1).Magnitude/spacing))
            if #samples + count > 481 then error("Road exceeds 480 segments; increase sample spacing or shorten the route.", 0) end
            for j = 1,count do table.insert(samples,catmull(p0,p1,p2,p3,j/count)) end
        end
        local asphalt = Color3.fromRGB(46,48,52)
        local concrete = Color3.fromRGB(177,179,183)
        local paint = Color3.fromRGB(230,231,233)
        local length = 0
        for i = 1,#samples-1 do
            local a,b = samples[i],samples[i+1]
            local delta = b-a
            local distance = delta.Magnitude
            local horizontal = Vector3.new(delta.X,0,delta.Z).Magnitude
            if distance < 0.1 or horizontal < 0.1 then error("Route folds or becomes vertical; spread the waypoints apart.", 0) end
            if math.abs(delta.Y)/horizontal > 0.45 then error("Road grade exceeds 45%; adjust waypoint heights.", 0) end
            if distance > 40 then error("Curve sampling is too sparse; reduce sample spacing.", 0) end
            length = length + distance
            if length > 5000 then error("Road exceeds 5000 studs; split it into sections.", 0) end
            local frame = CFrame.lookAt((a+b)/2,b,Vector3.new(0,1,0))
            add(plan,"RoadSurface",Vector3.new(width,0.4,distance+0.18),frame,Enum.Material.Asphalt,asphalt)
            if sidewalk > 0 then
                for _, side in ipairs({-1,1}) do
                    add(plan,"Sidewalk",Vector3.new(sidewalk,0.6,distance+0.18),
                        frame*CFrame.new(side*(width+sidewalk)/2,0.2,0),Enum.Material.Concrete,concrete)
                end
            end
            for lane = 1,lanes-1 do
                local x = -width/2 + width*lane/lanes
                add(plan,"LaneDash",Vector3.new(0.14,0.025,math.min(distance*0.58,4)),
                    frame*CFrame.new(x,0.215,0),Enum.Material.SmoothPlastic,paint,{collide=false,shadow=false})
            end
            for _, side in ipairs({-1,1}) do
                add(plan,"RoadEdge",Vector3.new(0.14,0.025,distance+0.1),
                    frame*CFrame.new(side*(width/2-0.4),0.215,0),Enum.Material.SmoothPlastic,paint,{collide=false,shadow=false})
            end
        end
        plan.summary = ("%d waypoints | %d spline segments | %.1f studs | %d lanes | width %.1f | sidewalks %.1f per side.")
            :format(#points,#samples-1,length,lanes,width,sidewalk)
        plan.limitations = "Roadway geometry only. Intersections, terrain grading, traffic AI, drainage and collision clearance against existing objects are not solved. Inspect sharp bends and crossings in Studio. Temporary waypoint Parts stay in place; move or hide those guides after checking the road."
        return plan
    end

    ctx.button("Preview road plan", function()
        pendingRoad = planRoad()
        ctx.report("ROAD PLAN | " .. #pendingRoad.parts .. " Parts\n" .. pendingRoad.summary .. "\n\nNo objects changed. Build after reviewing the plan.\n" .. pendingRoad.limitations)
    end)
    ctx.button("Build previewed road", function()
        if not pendingRoad then error("Preview the road plan first.", 0) end
        local fresh = planRoad()
        if fresh.signature ~= pendingRoad.signature then pendingRoad=nil; error("Waypoints or inputs changed; preview again.", 0) end
        pendingRoad=nil
        build(fresh)
    end)

    ctx.label("BUILDING / MODULAR SHELL", 30, 16)
    ctx.label("Select one upright placement Part. The building starts on its upper face, facing the Part's front (-Z). Or clear selection to build at the world origin. Includes hollow rooms, a front entry, glazed windows and walkable switchback stairs.", 88, 12)
    local buildingWidth = input("Building width (studs)", "24-128", 48)
    local buildingDepth = input("Building depth (studs)", "32-128", 48)
    local buildingFloors = input("Floor count", "1-6", 3)
    local buildingHeight = input("Floor height (studs)", "10-20", 12)

    local function buildingOrigin()
        local selected = Selection:Get()
        if #selected == 0 then return CFrame.new(), "World origin" end
        if #selected ~= 1 or not selected[1]:IsA("BasePart") or not selected[1]:IsDescendantOf(workspace) then
            error("Select one upright placement BasePart, or clear selection.", 0)
        end
        local obj = selected[1]
        if obj.CFrame.UpVector:Dot(Vector3.new(0,1,0)) < 0.9999 then error("Placement Part must be upright; only yaw rotation is supported.", 0) end
        if not positionOK(obj.Position) then error("Placement Part is outside supported coordinates.", 0) end
        return obj.CFrame*CFrame.new(0,obj.Size.Y/2,0), obj:GetFullName()
    end

    local function planBuilding()
        editMode()
        local width = number(buildingWidth,"Building width",24,128)
        local depth = number(buildingDepth,"Building depth",32,128)
        local floors = number(buildingFloors,"Floor count",1,6,true)
        local height = number(buildingHeight,"Floor height",10,20)
        local origin, originName = buildingOrigin()
        local signature = {width,depth,floors,height,originName,{origin:GetComponents()}}
        local plan = {kind="Building",parts={},signature=Http:JSONEncode(signature)}
        local wall = Color3.fromRGB(216,217,220)
        local structure = Color3.fromRGB(164,166,171)
        local glass = Color3.fromRGB(185,194,203)
        local floorColor = Color3.fromRGB(193,194,197)
        local railColor = Color3.fromRGB(62,64,70)
        local function box(name,x,y,z,sx,sy,sz,material,color,options)
            add(plan,name,Vector3.new(sx,sy,sz),origin*CFrame.new(x,y,z),material,color,options)
        end
        local flightWidth, gap, entry, landing = 4,0.6,3,3
        local stairWidth = flightWidth*2+gap+0.4
        local risers = math.ceil((height/2)/0.5)
        local rise = height/(risers*2)
        local tread = 0.9
        local run = risers*tread
        local stairDepth = entry+run+landing
        if stairDepth > depth-8 then error("Depth is too small for this floor height; enlarge the building or lower the floor height.", 0) end
        local left = width/2-0.5-stairWidth
        local right = width/2-0.5
        local start = depth/2-0.5-stairDepth
        local holeFront, holeBack = start+entry, depth/2-0.5
        local halfLeft = left+0.2+flightWidth/2
        local halfRight = right-0.2-flightWidth/2

        local function railing(x1,z1,x2,z2,y)
            local a,b = Vector3.new(x1,y+3,z1),Vector3.new(x2,y+3,z2)
            local distance = (b-a).Magnitude
            if distance < 0.1 then return end
            add(plan,"GuardRail",Vector3.new(0.12,0.12,distance),origin*CFrame.lookAt((a+b)/2,b),Enum.Material.Metal,railColor)
            local count = math.max(1,math.ceil(distance/4))
            for n = 0,count do
                local p = a:Lerp(b,n/count)
                box("GuardPost",p.X,y+1.5,p.Z,0.12,3,0.12,Enum.Material.Metal,railColor)
            end
        end

        -- Ground and roof are full slabs. Upper occupied floors have an actual
        -- stairwell void, with a front landing aligned to the final stair tread.
        box("GroundSlab",0,0.25,0,width,0.5,depth,Enum.Material.Concrete,floorColor)
        box("RoofSlab",0,floors*height+0.25,0,width,0.5,depth,Enum.Material.Concrete,structure)
        for f = 1,floors-1 do
            local y = f*height+0.25
            local leftWidth = left+width/2
            box("FloorSlab",-width/2+leftWidth/2,y,0,leftWidth,0.5,depth,Enum.Material.Concrete,floorColor)
            local stripWidth = width/2-left
            local frontDepth = holeFront+depth/2
            box("StairEntryLanding",left+stripWidth/2,y,-depth/2+frontDepth/2,stripWidth,0.5,frontDepth,Enum.Material.Concrete,floorColor)
            box("RearSlabEdge",left+stripWidth/2,y,depth/2-0.25,stripWidth,0.5,0.5,Enum.Material.Concrete,floorColor)
            box("RightSlabEdge",width/2-0.25,y,(holeFront+holeBack)/2,0.5,0.5,holeBack-holeFront,Enum.Material.Concrete,floorColor)
            railing(left,holeFront,left,holeBack,f*height+0.5)
            railing(left,holeFront,left+flightWidth+0.4,holeFront,f*height+0.5)
        end

        -- Four facade strips, with columns and separate sill/header/glass pieces.
        -- The central ground-floor front bay remains open as the entry.
        local function facade(frontBack, side, f)
            local span = frontBack and width or depth
            local bays = math.max(3,math.floor(span/8))
            if bays % 2 == 0 then bays = bays+1 end
            local bayWidth = span/bays
            local base, wallHeight = f*height+0.5,height-0.5
            local center = frontBack and side*depth/2 or side*width/2
            local function piece(name,along,y,sAlong,sy,thickness,material,color,options)
                if frontBack then box(name,along,y,center,sAlong,sy,thickness,material,color,options)
                else box(name,center,y,along,thickness,sy,sAlong,material,color,options) end
            end
            for n = 0,bays do
                piece("FacadeColumn",-span/2+n*bayWidth,base+wallHeight/2,0.5,wallHeight,0.55,Enum.Material.Concrete,structure)
            end
            for n = 1,bays do
                local along = -span/2+(n-0.5)*bayWidth
                local openingWidth = bayWidth-0.5
                local door = frontBack and side == -1 and f == 0 and n == (bays+1)/2
                if door then
                    local lintel = wallHeight-8
                    piece("EntryLintel",along,base+8+lintel/2,openingWidth,lintel,0.5,Enum.Material.Concrete,wall)
                else
                    piece("WindowSillWall",along,base+1.5,openingWidth,3,0.5,Enum.Material.Concrete,wall)
                    piece("WindowHeader",along,base+wallHeight-1,openingWidth,2,0.5,Enum.Material.Concrete,wall)
                    piece("WindowGlass",along,base+3+(wallHeight-5)/2,openingWidth,wallHeight-5,0.12,Enum.Material.Glass,glass,{transparency=0.5,shadow=false})
                end
            end
        end
        for f = 0,floors-1 do
            facade(true,-1,f); facade(true,1,f); facade(false,-1,f); facade(false,1,f)
        end

        for f = 0,floors-2 do
            local floorTop = f*height+0.5
            for n = 1,risers do
                local stepHeight = n*rise
                box("StairUpA",halfLeft,floorTop+stepHeight/2,holeFront+(n-0.5)*tread,
                    flightWidth,stepHeight,tread+0.015,Enum.Material.Concrete,floorColor)
                box("StairUpB",halfRight,floorTop+height/2+stepHeight/2,holeFront+run-(n-0.5)*tread,
                    flightWidth,stepHeight,tread+0.015,Enum.Material.Concrete,floorColor)
            end
            box("HalfLanding",(left+right)/2,floorTop+height/2-0.25,holeFront+run+landing/2,
                stairWidth,0.5,landing,Enum.Material.Concrete,floorColor)
            -- Simple central handrails follow the slopes; the rear facade closes
            -- the landing edge. Stairs and guardrails are ordinary editable Parts.
            for flight = 1,2 do
                local x = flight == 1 and (halfLeft+flightWidth/2-0.1) or (halfRight-flightWidth/2+0.1)
                local a = flight == 1 and Vector3.new(x,floorTop+2.8,holeFront)
                    or Vector3.new(x,floorTop+height/2+2.8,holeFront+run)
                local b = flight == 1 and Vector3.new(x,floorTop+height/2+2.8,holeFront+run)
                    or Vector3.new(x,floorTop+height+2.8,holeFront)
                add(plan,"StairHandrail",Vector3.new(0.12,0.12,(b-a).Magnitude),origin*CFrame.lookAt((a+b)/2,b),Enum.Material.Metal,railColor)
            end
        end
        plan.summary = ("%.1f x %.1f studs | %d floor(s) | %.1f studs per floor | placement: %s\nStair tread %.2f, riser %.2f, flight width %.1f studs.")
            :format(width,depth,floors,height,originName,tread,rise,flightWidth)
        plan.limitations = "Editable building shell with an open front entry and internal stairs. No automatic furniture, elevators, door scripts, terrain clearance, custom meshes or textures. Walk-test stairs and entry with the game's actual character before use."
        return plan
    end

    ctx.button("Preview building plan", function()
        pendingBuilding = planBuilding()
        ctx.report("BUILDING PLAN | " .. #pendingBuilding.parts .. " Parts\n" .. pendingBuilding.summary .. "\n\nNo objects changed. Build after reviewing the plan.\n" .. pendingBuilding.limitations)
    end)
    ctx.button("Build previewed building", function()
        if not pendingBuilding then error("Preview the building plan first.", 0) end
        local fresh = planBuilding()
        if fresh.signature ~= pendingBuilding.signature then pendingBuilding=nil; error("Placement or inputs changed; preview again.", 0) end
        pendingBuilding=nil
        build(fresh)
    end)
    local selectionConnection = Selection.SelectionChanged:Connect(function() pendingRoad=nil; pendingBuilding=nil end)
    ctx.onUnload(function() selectionConnection:Disconnect() end)
end
