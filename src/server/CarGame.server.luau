-- CarGame (Script) -> put in ServerScriptService
-- Winding circuit, 4 car types, nitro, AI opponents, countdown races, laps + leaderboard.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local function remote(name)
	local r = Instance.new("RemoteEvent"); r.Name = name; r.Parent = RS; return r
end
local LapEvent = remote("LapEvent")     -- server -> client messages
local NitroEvent = remote("NitroEvent") -- client -> server (boost on/off)

-- ===== Settings =====
local ROAD = 40
local TOTAL_LAPS = 3
local NUM_BOTS = 4
local AUTO_START = 20       -- seconds a player sits in a car before a race auto-starts
local RACE_TIMEOUT = 300
local NITRO_MULT = 1.6
local NITRO_DRAIN, NITRO_REGEN = 35, 8

local CAR_TYPES = {
	{name="Sport",  color=Color3.fromRGB(230,50,50),  maxSpeed=110, torque=22000, steer=28, R=1.5, density=1.5},
	{name="Muscle", color=Color3.fromRGB(40,120,255), maxSpeed=100, torque=30000, steer=26, R=1.7, density=2.2},
	{name="Truck",  color=Color3.fromRGB(60,180,80),  maxSpeed=80,  torque=40000, steer=30, R=2.3, density=3},
	{name="Kart",   color=Color3.fromRGB(255,200,0),  maxSpeed=90,  torque=15000, steer=36, R=1.2, density=1},
}

-- Track centre-line (closed loop). Waypoint 1 = start/finish.
local WP = {
	Vector3.new(-200,0,-300), Vector3.new(150,0,-300), Vector3.new(300,0,-180), Vector3.new(300,0,0),
	Vector3.new(150,0,80), Vector3.new(150,0,220), Vector3.new(300,0,320), Vector3.new(100,0,400),
	Vector3.new(-150,0,400), Vector3.new(-300,0,250), Vector3.new(-200,0,100), Vector3.new(-320,0,-50),
	Vector3.new(-320,0,-200),
}
local N = #WP
local function nextWP(i) return i % N + 1 end

RS:SetAttribute("Status", "Loading...")
RS:SetAttribute("Countdown", 0)
RS:SetAttribute("TotalLaps", TOTAL_LAPS)

local map = Instance.new("Folder"); map.Name = "Map"; map.Parent = workspace
local carsFolder = Instance.new("Folder"); carsFolder.Name = "Cars"; carsFolder.Parent = workspace

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = p.Parent or map
	return p
end
local function billboard(parentPart, text, h)
	local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(200,50); bb.StudsOffset = Vector3.new(0,h or 4,0)
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1,1); t.BackgroundTransparency = 1
	t.Text = text; t.TextScaled = true; t.TextColor3 = Color3.new(1,1,1); t.Font = Enum.Font.GothamBold
	t.TextStrokeTransparency = 0; t.Parent = bb; bb.Parent = parentPart
end

-- ===== Map =====
part({Name="Ground", Size=Vector3.new(1000,2,1000), Position=Vector3.new(0,-1,50),
	Material=Enum.Material.Grass, Color=Color3.fromRGB(70,140,60)})
for _, w in ipairs({
	{Vector3.new(-501,4,50), Vector3.new(2,8,1000)}, {Vector3.new(501,4,50), Vector3.new(2,8,1000)},
	{Vector3.new(0,4,-451), Vector3.new(1004,8,2)}, {Vector3.new(0,4,551), Vector3.new(1004,8,2)},
}) do part({Name="Wall", Position=w[1], Size=w[2], Color=Color3.fromRGB(220,40,40)}) end

for i = 1, N do
	local a, b = WP[i], WP[nextWP(i)]
	local len = (b - a).Magnitude
	part({Name="Road", Size=Vector3.new(ROAD,0.2,len), CFrame=CFrame.lookAt((a+b)/2 + Vector3.new(0,0.1,0), b + Vector3.new(0,0.1,0)),
		Material=Enum.Material.Asphalt, Color=Color3.fromRGB(45,45,50)})
	part({Name="Corner", Shape=Enum.PartType.Cylinder, Size=Vector3.new(0.2,ROAD,ROAD),
		CFrame=CFrame.new(a + Vector3.new(0,0.12,0)) * CFrame.Angles(0,0,math.rad(90)),
		Material=Enum.Material.Asphalt, Color=Color3.fromRGB(45,45,50)})
	-- centre-line dashes
	for d = 10, len - 10, 20 do
		part({Name="Dash", Size=Vector3.new(0.6,0.05,6), CanCollide=false, Color=Color3.new(1,1,1),
			CFrame=CFrame.lookAt(a + (b-a).Unit*d + Vector3.new(0,0.22,0), b + Vector3.new(0,0.22,0))})
	end
end

-- Ramp on the right-hand straight (WP3 -> WP4)
local ramp = part({Name="Ramp", Size=Vector3.new(ROAD-10,1,30), Material=Enum.Material.WoodPlanks,
	Color=Color3.fromRGB(160,110,60)})
ramp.CFrame = CFrame.new(300, 4, -100) * CFrame.Angles(math.rad(-15),0,0)

-- Checkpoint gates (one per waypoint)
local checkpoints = {}
for i = 1, N do
	local dir = (WP[nextWP(i)] - WP[i]).Unit
	local pos = WP[i] + Vector3.new(0,5,0)
	checkpoints[i] = part({Name="Checkpoint"..i, Size=Vector3.new(ROAD+6,10,2), CFrame=CFrame.lookAt(pos, pos+dir),
		Transparency=(i==1) and 0.5 or 0.9, CanCollide=false, Material=Enum.Material.Neon,
		Color=(i==1) and Color3.new(1,1,1) or Color3.fromRGB(255,220,0)})
end
-- Finish banner
local startDir = (WP[2] - WP[1]).Unit
local banner = part({Name="Banner", Size=Vector3.new(ROAD+10,3,1), Color=Color3.new(0,0,0),
	CFrame=CFrame.lookAt(WP[1] + Vector3.new(0,14,0), WP[1] + Vector3.new(0,14,0) + startDir)})
billboard(banner, "START / FINISH", 2)

local spawnLoc = Instance.new("SpawnLocation")
spawnLoc.Anchored = true; spawnLoc.Size = Vector3.new(12,1,12)
spawnLoc.Position = Vector3.new(-200, 0.5, -410); spawnLoc.Parent = map

-- ===== Car builder =====
local function weld(a, b)
	local w = Instance.new("WeldConstraint"); w.Part0 = a; w.Part1 = b; w.Parent = a
end
local function noCollide(a, b)
	local n = Instance.new("NoCollisionConstraint"); n.Part0 = a; n.Part1 = b; n.Parent = a
end
local function att(parent, pos, axisUp)
	local a = Instance.new("Attachment")
	if axisUp then a.CFrame = CFrame.fromMatrix(pos, Vector3.yAxis, Vector3.xAxis)
	else a.Position = pos end
	a.Parent = parent
	return a
end

-- controller(car) -> throttle (-1..1), steer (-1..1), wantBoost (bool)
local function buildCar(cf, spec, color, controller)
	local model = Instance.new("Model"); model.Name = "Car"
	local R = spec.R
	local lift = R - 1.6
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"; chassis.Size = Vector3.new(6,1,10)
	chassis.Color = color; chassis.Material = Enum.Material.SmoothPlastic
	chassis.CFrame = cf * CFrame.new(0,lift,0); chassis.Parent = model
	chassis.CustomPhysicalProperties = PhysicalProperties.new(spec.density, 0.3, 0.5)
	local base = chassis.CFrame

	local function deco(size, offset, col, transp, mat)
		local p = Instance.new("Part")
		p.Size = size; p.Color = col; p.Transparency = transp or 0; p.Massless = true
		p.Material = mat or Enum.Material.SmoothPlastic; p.CanCollide = false
		p.CFrame = base * offset; p.Parent = model
		weld(chassis, p); return p
	end
	local tall = spec.name == "Truck"
	deco(Vector3.new(5.6, tall and 2.6 or 1.6, 6), CFrame.new(0, tall and 1.8 or 1.3, 0.8), color)
	deco(Vector3.new(5.2,1.4,3), CFrame.new(0, tall and 3.8 or 2.8, 1.2), Color3.fromRGB(120,180,255), 0.4, Enum.Material.Glass)
	if spec.name == "Sport" then deco(Vector3.new(6,0.3,1.5), CFrame.new(0,2.6,4.6), Color3.new(0.1,0.1,0.1)) end
	for _, x in ipairs({-2.2, 2.2}) do
		deco(Vector3.new(1,0.5,0.2), CFrame.new(x,0.4,-5.05), Color3.new(1,1,0.8), 0, Enum.Material.Neon)
		deco(Vector3.new(1,0.5,0.2), CFrame.new(x,0.4,5.05), Color3.new(1,0,0), 0, Enum.Material.Neon)
	end
	local exhaust = deco(Vector3.new(0.6,0.6,0.6), CFrame.new(0,0,5.6), Color3.new(0.2,0.2,0.2), 1)
	local fire = Instance.new("Fire"); fire.Size = 4; fire.Heat = 15; fire.Enabled = false; fire.Parent = exhaust

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriveSeat"; seat.Size = Vector3.new(2,1,2); seat.Massless = true
	seat.MaxSpeed = spec.maxSpeed; seat.HeadsUpDisplay = false
	seat.CFrame = base * CFrame.new(0, tall and 3.2 or 2.2, 1.5); seat.Parent = model
	weld(chassis, seat)

	local motors, servos = {}, {}
	local function wheel(x, z, front)
		local w = Instance.new("Part")
		w.Name = "Wheel"; w.Shape = Enum.PartType.Cylinder
		w.Size = Vector3.new(1.2, R*2, R*2); w.Color = Color3.fromRGB(25,25,25)
		w.CustomPhysicalProperties = PhysicalProperties.new(1, 2, 0.1, 1, 1)
		w.CFrame = base * CFrame.new(x, -0.3, z); w.Parent = model
		noCollide(w, chassis)
		local mount, mountPos = chassis, Vector3.new(x, -0.3, z)
		if front then
			local knuckle = Instance.new("Part")
			knuckle.Size = Vector3.new(0.4,0.4,0.4); knuckle.Transparency = 1
			knuckle.CanCollide = false; knuckle.Massless = true
			knuckle.CFrame = base * CFrame.new(x, -0.3, z); knuckle.Parent = model
			local s = Instance.new("HingeConstraint")
			s.ActuatorType = Enum.ActuatorType.Servo
			s.ServoMaxTorque = 1e6; s.AngularSpeed = 4
			s.LimitsEnabled = true; s.UpperAngle = spec.steer; s.LowerAngle = -spec.steer
			s.Attachment0 = att(chassis, mountPos, true)
			s.Attachment1 = att(knuckle, Vector3.zero, true)
			s.Parent = chassis
			table.insert(servos, s)
			mount, mountPos = knuckle, Vector3.zero
		end
		local h = Instance.new("HingeConstraint")
		h.ActuatorType = Enum.ActuatorType.Motor
		h.MotorMaxTorque = spec.torque
		h.Attachment0 = att(mount, mountPos)
		h.Attachment1 = att(w, Vector3.zero)
		h.Parent = mount
		table.insert(motors, h)
	end
	wheel(-3.7, -3.5, true); wheel(3.7, -3.5, true)
	wheel(-3.7, 3.5, false); wheel(3.7, 3.5, false)

	model.PrimaryPart = chassis
	model:SetAttribute("Nitro", 100)
	model:SetAttribute("Boost", false)
	model:SetAttribute("Type", spec.name)
	model.Parent = carsFolder

	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		if not model.Parent then conn:Disconnect() return end
		local throttle, steer, wantBoost = controller(model)
		local nitro = model:GetAttribute("Nitro")
		local boosting = wantBoost and nitro > 0 and throttle > 0
		if boosting then nitro = math.max(0, nitro - NITRO_DRAIN*dt)
		else nitro = math.min(100, nitro + NITRO_REGEN*dt) end
		model:SetAttribute("Nitro", nitro)
		model:SetAttribute("Boost", boosting)
		fire.Enabled = boosting
		local mult = boosting and NITRO_MULT or 1
		local speed = -throttle * spec.maxSpeed * mult / R
		for _, m in ipairs(motors) do
			m.AngularVelocity = speed
			m.MotorMaxTorque = spec.torque * mult
		end
		for _, s in ipairs(servos) do s.TargetAngle = -steer * spec.steer end
		if chassis.Position.Y < -50 then model:Destroy() end
	end)
	return model, seat
end

-- ===== Racers / laps =====
local state = {}    -- [player] = racer
local bots = {}     -- [carModel] = racer
local race = {running = false, finishOrder = {}}

local function newRacer(name)
	return {name = name, next = 1, start = nil, laps = 0, passed = 0, finished = false, inRace = false}
end
local function resetRacer(r)
	r.next, r.start, r.laps, r.passed, r.finished = 1, nil, 0, 0, false
end

local function playerCar(plr) return carsFolder:FindFirstChild("Car_"..plr.UserId) end
local function isDriving(plr)
	local car = playerCar(plr)
	local seat = car and car:FindFirstChild("DriveSeat")
	return seat and seat.Occupant and seat.Occupant.Parent == plr.Character
end

Players.PlayerAdded:Connect(function(plr)
	local ls = Instance.new("Folder"); ls.Name = "leaderstats"; ls.Parent = plr
	Instance.new("IntValue", ls).Name = "Wins"
	Instance.new("IntValue", ls).Name = "Laps"
	local best = Instance.new("NumberValue"); best.Name = "Best Lap"; best.Parent = ls
	state[plr] = newRacer(plr.DisplayName)
end)
Players.PlayerRemoving:Connect(function(plr)
	state[plr] = nil
	local car = playerCar(plr); if car then car:Destroy() end
end)

local function broadcast(text) LapEvent:FireAllClients("msg", text) end

local function onFinish(r, plr)
	r.finished = true
	table.insert(race.finishOrder, r)
	local place = #race.finishOrder
	broadcast(string.format("%s finished P%d!", r.name, place))
	if plr and place == 1 then plr.leaderstats.Wins.Value += 1 end
end

for i, cp in ipairs(checkpoints) do
	cp.Touched:Connect(function(hit)
		local car = hit:FindFirstAncestorOfClass("Model")
		if not car or car.Parent ~= carsFolder then return end
		local r, plr = bots[car], nil
		if not r then
			local seat = car:FindFirstChild("DriveSeat")
			local hum = seat and seat.Occupant
			plr = hum and Players:GetPlayerFromCharacter(hum.Parent)
			r = plr and state[plr]
		end
		if not r or r.next ~= i or r.finished then return end
		local now = os.clock()
		r.passed += 1
		if i == 1 then
			if r.start then
				local t = now - r.start
				r.laps += 1
				if plr then
					local ls = plr.leaderstats
					ls.Laps.Value += 1
					if ls["Best Lap"].Value == 0 or t < ls["Best Lap"].Value then
						ls["Best Lap"].Value = math.floor(t*100)/100
					end
					LapEvent:FireClient(plr, "lap", t)
				end
				if race.running and r.inRace and r.laps >= TOTAL_LAPS then onFinish(r, plr) end
			end
			r.start = now
			if plr then LapEvent:FireClient(plr, "start") end
		elseif plr then
			LapEvent:FireClient(plr, "checkpoint", i - 1, N - 1)
		end
		r.next = nextWP(i)
	end)
end

-- ===== Player controls / nitro =====
local boostWanted = {}
NitroEvent.OnServerEvent:Connect(function(plr, on) boostWanted[plr] = on == true end)

local function playerController(plr)
	return function(car)
		local seat = car.DriveSeat
		local hum = seat.Occupant
		if not hum or hum.Parent ~= plr.Character then return 0, 0, false end
		return seat.ThrottleFloat, seat.SteerFloat, boostWanted[plr]
	end
end

-- ===== Car spawn pads (one per type) =====
for i, spec in ipairs(CAR_TYPES) do
	local padPos = Vector3.new(-290 + (i-1)*22, 0.6, -380)
	local pad = part({Name="CarPad", Size=Vector3.new(12,0.4,12), Position=padPos, Color=spec.color, Material=Enum.Material.Neon})
	billboard(pad, string.format("%s\nSpd %d  Steer %d", spec.name, spec.maxSpeed, spec.steer), 5)
	local cooldown = {}
	pad.Touched:Connect(function(hit)
		local plr = Players:GetPlayerFromCharacter(hit.Parent)
		if not plr or cooldown[plr] then return end
		if race.running and state[plr] and state[plr].inRace then return end
		cooldown[plr] = true
		local old = playerCar(plr); if old then old:Destroy() end
		local car = buildCar(CFrame.new(padPos.X, 4, -345), spec, spec.color, playerController(plr))
		car.Name = "Car_"..plr.UserId
		car.DriveSeat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local hum = car.DriveSeat.Occupant
			pcall(function() car.Chassis:SetNetworkOwner(hum and Players:GetPlayerFromCharacter(hum.Parent)) end)
		end)
		task.wait(0.2)
		local hum = hit.Parent:FindFirstChildOfClass("Humanoid")
		if hum then car.DriveSeat:Sit(hum) end
		task.wait(3); cooldown[plr] = nil
	end)
end

-- ===== AI opponents =====
local function botController(r)
	r.wp = 1; r.stuckTime = 0
	return function(car)
		local chassis = car.Chassis
		if not race.running or r.finished or chassis.Anchored then return 0, 0, false end
		local target = WP[r.wp]
		local flat = Vector3.new(chassis.Position.X, 0, chassis.Position.Z)
		if (flat - target).Magnitude < 30 then r.wp = nextWP(r.wp); target = WP[r.wp] end
		local rel = chassis.CFrame:PointToObjectSpace(target + Vector3.new(0, chassis.Position.Y, 0))
		local angle = math.deg(math.atan2(rel.X, -rel.Z))
		local steer = math.clamp(angle / 25, -1, 1)
		local speed = chassis.AssemblyLinearVelocity.Magnitude
		local throttle = r.skill
		if math.abs(angle) > 35 and speed > 45 then throttle = 0.35 end
		local boost = math.abs(angle) < 6 and car:GetAttribute("Nitro") > 50 and (flat - target).Magnitude > 120
		-- stuck recovery
		if speed < 4 then r.stuckTime += 1/60 else r.stuckTime = 0 end
		if r.stuckTime > 3 or chassis.Position.Y < -20 then
			r.stuckTime = 0
			local prev = WP[(r.wp - 2) % N + 1]
			car:PivotTo(CFrame.lookAt(prev + Vector3.new(0,4,0), target + Vector3.new(0,4,0)))
			chassis.AssemblyLinearVelocity = Vector3.zero
		end
		return throttle, steer, boost
	end
end

local BOT_NAMES = {"Turbo Tom", "Drift Queen", "Rusty", "Nitro Nina", "Max Gear", "Speedy Sam"}
local function spawnBot(idx, cf)
	local spec = CAR_TYPES[(idx - 1) % #CAR_TYPES + 1]
	local r = newRacer(BOT_NAMES[(idx - 1) % #BOT_NAMES + 1] .. " (AI)")
	r.isBot = true; r.inRace = true
	r.skill = 0.82 + math.random() * 0.13
	local color = spec.color:Lerp(Color3.new(1,1,1), 0.35)
	local car, seat = buildCar(cf, spec, color, botController(r))
	car.Name = "Bot_"..idx
	car:SetAttribute("Bot", true)
	seat.Disabled = true
	billboard(car.Chassis, r.name, 6)
	pcall(function() car.Chassis:SetNetworkOwner(nil) end)
	r.car = car
	bots[car] = r
	return car
end

local function clearBots()
	for car in pairs(bots) do car:Destroy() end
	bots = {}
end

-- ===== Race manager =====
local startRequested = false
local startPad = part({Name="StartRacePad", Size=Vector3.new(14,0.4,14), Position=Vector3.new(-120,0.6,-390),
	Color=Color3.fromRGB(0,255,120), Material=Enum.Material.Neon})
billboard(startPad, "START RACE\n(get in a car first)", 5)
startPad.Touched:Connect(function(hit)
	if Players:GetPlayerFromCharacter(hit.Parent) and not race.running then startRequested = true end
end)

local function gridCFrame(slot)
	local right = startDir:Cross(Vector3.yAxis)
	local row = math.floor((slot - 1) / 2)
	local side = ((slot - 1) % 2 == 0) and -9 or 9
	local pos = WP[1] - startDir * (25 + row * 16) + right * side + Vector3.new(0, 4, 0)
	return CFrame.lookAt(pos, pos + startDir)
end

local function racerProgress(r, car)
	if r.finished then return math.huge end
	local chassis = car and car:FindFirstChild("Chassis")
	if not chassis then return r.passed end
	local target = WP[r.next]
	local prev = WP[(r.next - 2) % N + 1]
	local segLen = (target - prev).Magnitude
	local d = (Vector3.new(chassis.Position.X, 0, chassis.Position.Z) - target).Magnitude
	return r.passed + math.clamp(1 - d / segLen, 0, 1)
end

local function updatePositions(entries)
	table.sort(entries, function(a, b)
		local ia, ib = table.find(race.finishOrder, a.r), table.find(race.finishOrder, b.r)
		if ia and ib then return ia < ib end
		if ia or ib then return ia ~= nil end
		return racerProgress(a.r, a.car) > racerProgress(b.r, b.car)
	end)
	for pos, e in ipairs(entries) do
		if e.plr then
			e.plr:SetAttribute("RacePos", pos)
			e.plr:SetAttribute("RaceLap", math.min(e.r.laps + 1, TOTAL_LAPS))
		end
	end
	RS:SetAttribute("RacerCount", #entries)
end

task.spawn(function()
	while true do
		-- Lobby
		startRequested = false
		local waited = 0
		while not startRequested do
			local anyone = false
			for _, plr in ipairs(Players:GetPlayers()) do if isDriving(plr) then anyone = true end end
			if anyone then waited += 1 else waited = 0 end
			RS:SetAttribute("Status", anyone
				and string.format("Race starts in %ds (or hit START RACE pad)", AUTO_START - waited)
				or "Free drive: spawn a car on a pad to join the next race")
			if waited >= AUTO_START then break end
			task.wait(1)
		end

		-- Gather racers
		local entries = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			if isDriving(plr) and state[plr] then
				local r = state[plr]; resetRacer(r); r.inRace = true
				table.insert(entries, {r = r, car = playerCar(plr), plr = plr})
			end
		end
		if #entries == 0 then
			broadcast("Get in a car first!")
			task.wait(2)
			continue
		end
		race.finishOrder = {}
		clearBots()
		local slot = 0
		for _, e in ipairs(entries) do
			slot += 1
			e.car:PivotTo(gridCFrame(slot))
			e.car.Chassis.AssemblyLinearVelocity = Vector3.zero
		end
		for b = 1, NUM_BOTS do
			slot += 1
			local car = spawnBot(b, gridCFrame(slot))
			table.insert(entries, {r = bots[car], car = car})
		end
		for _, e in ipairs(entries) do e.car.Chassis.Anchored = true; e.car:SetAttribute("Nitro", 100) end

		-- Countdown
		race.running = true
		for c = 3, 1, -1 do
			RS:SetAttribute("Countdown", c); RS:SetAttribute("Status", "Get ready...")
			task.wait(1)
		end
		RS:SetAttribute("Countdown", -1) -- GO
		for _, e in ipairs(entries) do
			if e.car.Parent then e.car.Chassis.Anchored = false end
		end
		task.delay(1, function() RS:SetAttribute("Countdown", 0) end)

		-- Race
		local t0 = os.clock()
		local firstFinish
		while true do
			-- drop players who left / exited their car
			for k = #entries, 1, -1 do
				local e = entries[k]
				if not e.car.Parent or (e.plr and (not e.plr.Parent or not isDriving(e.plr))) then
					if e.plr then e.plr:SetAttribute("RacePos", nil); e.r.inRace = false end
					table.remove(entries, k)
				end
			end
			updatePositions(entries)
			local humansLeft = 0
			for _, e in ipairs(entries) do if e.plr and not e.r.finished then humansLeft += 1 end end
			if #race.finishOrder > 0 and not firstFinish then firstFinish = os.clock() end
			local elapsed = os.clock() - t0
			RS:SetAttribute("Status", string.format("RACE  %d:%04.1f", elapsed // 60, elapsed % 60))
			if humansLeft == 0 or elapsed > RACE_TIMEOUT or (firstFinish and os.clock() - firstFinish > 45) then break end
			task.wait(0.25)
		end

		-- Results
		race.running = false
		local lines = {}
		for p, r in ipairs(race.finishOrder) do table.insert(lines, string.format("P%d %s", p, r.name)) end
		broadcast(#lines > 0 and ("RESULTS: " .. table.concat(lines, "  |  ")) or "Race over - nobody finished")
		RS:SetAttribute("Status", "Race over!")
		for _, plr in ipairs(Players:GetPlayers()) do
			plr:SetAttribute("RacePos", nil)
			if state[plr] then state[plr].inRace = false; resetRacer(state[plr]) end
		end
		task.wait(8)
		clearBots()
	end
end)
