-- HUD (LocalScript) -> put in StarterPlayer > StarterPlayerScripts
-- Speedometer, nitro bar (hold Shift), lap timer, race position, countdown, messages.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local plr = Players.LocalPlayer
local LapEvent = RS:WaitForChild("LapEvent")
local NitroEvent = RS:WaitForChild("NitroEvent")

local gui = Instance.new("ScreenGui"); gui.Name = "CarHUD"; gui.ResetOnSpawn = false
gui.Parent = plr:WaitForChild("PlayerGui")
local function label(pos, size, transp)
	local l = Instance.new("TextLabel")
	l.Position = pos; l.Size = size; l.BackgroundColor3 = Color3.new(0,0,0)
	l.BackgroundTransparency = transp or 0.4; l.TextColor3 = Color3.new(1,1,1)
	l.TextScaled = true; l.Font = Enum.Font.GothamBold; l.Parent = gui
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,8); c.Parent = l
	return l
end

local statusL = label(UDim2.new(0.5,-250,0,10), UDim2.fromOffset(500,40))
local timeL   = label(UDim2.new(0.5,-150,0,56), UDim2.fromOffset(300,36))
local posL    = label(UDim2.new(0,20,0,80), UDim2.fromOffset(170,90))
local msgL    = label(UDim2.new(0.5,-300,0.25,0), UDim2.fromOffset(600,60))
local countL  = label(UDim2.new(0.5,-100,0.4,-100), UDim2.fromOffset(200,200), 1)
countL.TextStrokeTransparency = 0
msgL.Visible = false; countL.Visible = false; posL.Visible = false
timeL.Text = "Drive through the white gate to start a lap"

-- Speedometer + nitro bar
local speedL = label(UDim2.new(1,-240,1,-130), UDim2.fromOffset(220,70))
local nitroBg = Instance.new("Frame")
nitroBg.Position = UDim2.new(1,-240,1,-52); nitroBg.Size = UDim2.fromOffset(220,26)
nitroBg.BackgroundColor3 = Color3.new(0,0,0); nitroBg.BackgroundTransparency = 0.4; nitroBg.Parent = gui
local nitroFill = Instance.new("Frame")
nitroFill.Size = UDim2.fromScale(1,1); nitroFill.BackgroundColor3 = Color3.fromRGB(0,200,255)
nitroFill.BorderSizePixel = 0; nitroFill.Parent = nitroBg
local nitroT = Instance.new("TextLabel")
nitroT.Size = UDim2.fromScale(1,1); nitroT.BackgroundTransparency = 1; nitroT.Text = "NITRO [Shift]"
nitroT.TextColor3 = Color3.new(1,1,1); nitroT.Font = Enum.Font.GothamBold; nitroT.TextScaled = true; nitroT.Parent = nitroBg

local lapStart
local msgToken = 0
local function flash(text, dur)
	msgToken += 1
	local my = msgToken
	msgL.Text = text; msgL.Visible = true
	task.delay(dur or 2.5, function() if msgToken == my then msgL.Visible = false end end)
end
LapEvent.OnClientEvent:Connect(function(kind, a, b)
	if kind == "start" then lapStart = os.clock()
	elseif kind == "lap" then flash(string.format("LAP: %.2fs", a))
	elseif kind == "checkpoint" then flash(string.format("Checkpoint %d/%d", a, b), 1.2)
	elseif kind == "msg" then flash(a, 6) end
end)

-- Nitro input (Shift or ButtonL2 on gamepad)
local function setBoost(on) NitroEvent:FireServer(on) end
UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonL2 then setBoost(true) end
end)
UIS.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonL2 then setBoost(false) end
end)

local function onCountdown()
	local c = RS:GetAttribute("Countdown")
	if c == nil or c == 0 then countL.Visible = false return end
	countL.Visible = true
	if c == -1 then
		countL.Text = "GO!"; countL.TextColor3 = Color3.fromRGB(0,255,120)
		lapStart = nil
	else
		countL.Text = tostring(c); countL.TextColor3 = Color3.fromRGB(255,220,0)
	end
end
RS:GetAttributeChangedSignal("Countdown"):Connect(onCountdown)
onCountdown()

local function ordinal(n)
	local s = ({"st","nd","rd"})[n] or "th"
	if n >= 11 and n <= 13 then s = "th" end
	return n .. s
end

RunService.RenderStepped:Connect(function()
	statusL.Text = RS:GetAttribute("Status") or ""
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local car = seat and seat:IsA("VehicleSeat") and seat.Parent
	speedL.Visible = car ~= nil; nitroBg.Visible = car ~= nil
	if car then
		local sps = seat.AssemblyLinearVelocity.Magnitude
		speedL.Text = string.format("%d MPH", math.floor(sps * 0.6818 + 0.5))
		local n = car:GetAttribute("Nitro") or 0
		nitroFill.Size = UDim2.fromScale(n / 100, 1)
		nitroFill.BackgroundColor3 = car:GetAttribute("Boost") and Color3.fromRGB(255,120,0) or Color3.fromRGB(0,200,255)
	end
	local pos = plr:GetAttribute("RacePos")
	posL.Visible = pos ~= nil
	if pos then
		posL.Text = string.format("%s / %d\nLap %d/%d", ordinal(pos), RS:GetAttribute("RacerCount") or 0,
			plr:GetAttribute("RaceLap") or 1, RS:GetAttribute("TotalLaps") or 3)
	end
	if lapStart then timeL.Text = string.format("Lap time: %.2f", os.clock() - lapStart) end
end)
