-- CarGame (Script) -> put in ServerScriptService
-- Builds a race track, car spawners, drivable cars, laps + leaderboard.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LapEvent = Instance.new("RemoteEvent")
LapEvent.Name = "LapEvent"
LapEvent.Parent = RS

-- ===== Settings =====
local MAX_SPEED = 90        -- studs/sec
local TORQUE = 20000
local STEER_ANGLE = 30
local TRACK_W, TRACK_L, ROAD = 260, 460, 44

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

-- ===== Map =====
part({Name="Ground", Size=Vector3.new(800,2,800), Position=Vector3.new(0,-1,0),
	Material=Enum.Material.Grass, Color=Color3.fromRGB(70,140,60)})

local hw, hl = TRACK_W/2, TRACK_L/2
local roads = {
	{Vector3.new(-hw,0.1,0), Vector3.new(ROAD,0.2,TRACK_L+ROAD)},
	{Vector3.new( hw,0.1,0), Vector3.new(ROAD,0.2,TRACK_L+ROAD)},
	{Vector3.new(0,0.1,-hl), Vector3.new(TRACK_W+ROAD,0.2,ROAD)},
	{Vector3.new(0,0.1, hl), Vector3.new(TRACK_W+ROAD,0.2,ROAD)},
}
for _, r in ipairs(roads) do
	part({Name="Road", Position=r[1], Size=r[2], Material=Enum.Material.Asphalt, Color=Color3.fromRGB(45,45,50)})
end

-- Outer walls
local oW, oL = TRACK_W+ROAD, TRACK_L+ROAD
for _, w in ipairs({
	{Vector3.new(-oW/2-1,3,0), Vector3.new(2,6,oL+4)}, {Vector3.new(oW/2+1,3,0), Vector3.new(2,6,oL+4)},
	{Vector3.new(0,3,-oL/2-1), Vector3.new(oW+4,6,2)}, {Vector3.new(0,3,oL/2+1), Vector3.new(oW+4,6,2)},
}) do part({Name="Wall", Position=w[1], Size=w[2], Color=Color3.fromRGB(220,40,40)}) end
-- Inner island wall
local iW, iL = TRACK_W-ROAD, TRACK_L-ROAD
part({Name="Infield", Position=Vector3.new(0,1.5,0), Size=Vector3.new(iW,3,iL), Color=Color3.fromRGB(240,240,240)})

-- Ramp on right straight
local ramp = part({Name="Ramp", Size=Vector3.new(ROAD-6,1,30), Material=Enum.Material.WoodPlanks,
	Color=Color3.fromRGB(160,110,60)})
ramp.CFrame = CFrame.new(hw, 4, 60) * CFrame.Angles(math.rad(-15),0,0)

-- Checkpoints (index 1 = start/finish)
local cpPositions = {
	Vector3.new(-hw,5,0), Vector3.new(0,5,-hl), Vector3.new(hw,5,0), Vector3.new(0,5,hl),
}
local checkpoints = {}
for i, pos in ipairs(cpPositions) do
	local vertical = (i % 2 == 1)
	local cp = part({Name="Checkpoint"..i, Position=pos,
		Size = vertical and Vector3.new(ROAD,10,2) or Vector3.new(2,10,ROAD),
		Transparency = (i==1) and 0.5 or 0.85, CanCollide=false,
		Color = (i==1) and Color3.new(1,1,1) or Color3.fromRGB(255,220,0),
		Material=Enum.Material.Neon})
	checkpoints[i] = cp
end

-- Spawn location
local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true; spawn.Size = Vector3.new(12,1,12)
spawn.Position = Vector3.new(-hw-ROAD/2-20, 0.5, 30); spawn.Parent = map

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

local function buildCar(cf, color)
	local model = Instance.new("Model"); model.Name = "Car"
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"; chassis.Size = Vector3.new(6,1,10)
	chassis.Color = color; chassis.Material = Enum.Material.SmoothPlastic
	chassis.CFrame = cf; chassis.Parent = model
	chassis.CustomPhysicalProperties = PhysicalProperties.new(2, 0.3, 0.5)

	local body = Instance.new("Part")
	body.Name = "Body"; body.Size = Vector3.new(5.6,1.6,6); body.Color = color
	body.CFrame = cf * CFrame.new(0,1.3,0.8); body.Massless = true; body.Parent = model
	weld(chassis, body)
	local glass = Instance.new("Part")
	glass.Size = Vector3.new(5.2,1.4,3); glass.Color = Color3.fromRGB(120,180,255)
	glass.Transparency = 0.4; glass.Massless = true
	glass.CFrame = cf * CFrame.new(0,2.8,1.2); glass.Parent = model
	weld(chassis, glass)

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriveSeat"; seat.Size = Vector3.new(2,1,2); seat.Massless = true
	seat.MaxSpeed = MAX_SPEED; seat.HeadsUpDisplay = false
	seat.CFrame = cf * CFrame.new(0,2.2,1.5); seat.Parent = model
	weld(chassis, seat)

	local R = 1.6
	local motors, servos = {}, {}
	local function wheel(x, z, front)
		local w = Instance.new("Part")
		w.Name = "Wheel"; w.Shape = Enum.PartType.Cylinder
		w.Size = Vector3.new(1.2, R*2, R*2); w.Color = Color3.fromRGB(25,25,25)
		w.CustomPhysicalProperties = PhysicalProperties.new(1, 2, 0.1, 1, 1)
		w.CFrame = cf * CFrame.new(x, -0.3, z); w.Parent = model
		noCollide(w, chassis)
		local mount = chassis
		local mountPos = Vector3.new(x, -0.3, z)
		if front then
			local knuckle = Instance.new("Part")
			knuckle.Size = Vector3.new(0.4,0.4,0.4); knuckle.Transparency = 1
			knuckle.CanCollide = false; knuckle.Massless = true
			knuckle.CFrame = cf * CFrame.new(x, -0.3, z); knuckle.Parent = model
			local s = Instance.new("HingeConstraint")
			s.ActuatorType = Enum.ActuatorType.Servo
			s.ServoMaxTorque = 1e6; s.AngularSpeed = 4
			s.LimitsEnabled = true; s.UpperAngle = STEER_ANGLE; s.LowerAngle = -STEER_ANGLE
			s.Attachment0 = att(chassis, mountPos, true)
			s.Attachment1 = att(knuckle, Vector3.zero, true)
			s.Parent = chassis
			table.insert(servos, s)
			mount = knuckle; mountPos = Vector3.zero
		end
		local h = Instance.new("HingeConstraint")
		h.ActuatorType = Enum.ActuatorType.Motor
		h.MotorMaxTorque = TORQUE
		h.Attachment0 = att(mount, mountPos)
		h.Attachment1 = att(w, Vector3.zero)
		h.Parent = mount
		table.insert(motors, h)
	end
	wheel(-3.7, -3.5, true); wheel(3.7, -3.5, true)
	wheel(-3.7, 3.5, false); wheel(3.7, 3.5, false)

	model.PrimaryPart = chassis
	model.Parent = carsFolder

	-- Drive loop
	local conn
	conn = RunService.Heartbeat:Connect(function()
		if not model.Parent then conn:Disconnect() return end
		local speed = -seat.ThrottleFloat * MAX_SPEED / R
		for _, m in ipairs(motors) do m.AngularVelocity = speed end
		for _, s in ipairs(servos) do s.TargetAngle = -seat.SteerFloat * STEER_ANGLE end
		-- auto-delete if fallen
		if chassis.Position.Y < -50 then model:Destroy() end
	end)

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local hum = seat.Occupant
		local plr = hum and Players:GetPlayerFromCharacter(hum.Parent)
		pcall(function() chassis:SetNetworkOwner(plr) end)
	end)
	return model
end

-- ===== Car spawn pads =====
local colors = {Color3.fromRGB(230,50,50), Color3.fromRGB(40,120,255), Color3.fromRGB(255,200,0), Color3.fromRGB(60,200,90)}
for i, c in ipairs(colors) do
	local padPos = Vector3.new(-hw-ROAD/2-20, 0.6, -20 - (i-1)*16)
	local pad = part({Name="CarPad", Size=Vector3.new(10,0.4,10), Position=padPos, Color=c, Material=Enum.Material.Neon})
	local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(160,40); bb.StudsOffset = Vector3.new(0,4,0)
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1,1); t.BackgroundTransparency = 1
	t.Text = "Step here: Spawn Car"; t.TextScaled = true; t.TextColor3 = Color3.new(1,1,1); t.Parent = bb; bb.Parent = pad
	local cooldown = {}
	pad.Touched:Connect(function(hit)
		local plr = Players:GetPlayerFromCharacter(hit.Parent)
		if not plr or cooldown[plr] then return end
		cooldown[plr] = true
		local old = carsFolder:FindFirstChild("Car_"..plr.UserId)
		if old then old:Destroy() end
		local car = buildCar(CFrame.new(-hw, 4, 20 + i*14), c)
		car.Name = "Car_"..plr.UserId
		task.wait(0.2)
		local hum = hit.Parent:FindFirstChildOfClass("Humanoid")
		if hum then car.DriveSeat:Sit(hum) end
		task.wait(3); cooldown[plr] = nil
	end)
end

-- ===== Laps =====
local state = {}
Players.PlayerAdded:Connect(function(plr)
	local ls = Instance.new("Folder"); ls.Name = "leaderstats"; ls.Parent = plr
	local laps = Instance.new("IntValue"); laps.Name = "Laps"; laps.Parent = ls
	local best = Instance.new("NumberValue"); best.Name = "Best Lap"; best.Value = 0; best.Parent = ls
	state[plr] = {next = 1, start = nil}
end)
Players.PlayerRemoving:Connect(function(plr)
	state[plr] = nil
	local car = carsFolder:FindFirstChild("Car_"..plr.UserId); if car then car:Destroy() end
end)

for i, cp in ipairs(checkpoints) do
	cp.Touched:Connect(function(hit)
		local car = hit:FindFirstAncestorOfClass("Model")
		if not car or car.Parent ~= carsFolder then return end
		local seat = car:FindFirstChild("DriveSeat")
		local hum = seat and seat.Occupant
		local plr = hum and Players:GetPlayerFromCharacter(hum.Parent)
		local s = plr and state[plr]
		if not s or s.next ~= i then return end
		local now = os.clock()
		if i == 1 then
			if s.start then
				local t = now - s.start
				local ls = plr.leaderstats
				ls.Laps.Value += 1
				if ls["Best Lap"].Value == 0 or t < ls["Best Lap"].Value then
					ls["Best Lap"].Value = math.floor(t*100)/100
				end
				LapEvent:FireClient(plr, "lap", t)
			end
			s.start = now
			LapEvent:FireClient(plr, "start", now)
		else
			LapEvent:FireClient(plr, "checkpoint", i)
		end
		s.next = i % #checkpoints + 1
	end)
end
