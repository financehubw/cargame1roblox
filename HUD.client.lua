-- HUD (LocalScript) -> put in StarterPlayer > StarterPlayerScripts
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local plr = Players.LocalPlayer
local LapEvent = RS:WaitForChild("LapEvent")

local gui = Instance.new("ScreenGui"); gui.Name = "CarHUD"; gui.ResetOnSpawn = false
gui.Parent = plr:WaitForChild("PlayerGui")
local function label(pos, size)
	local l = Instance.new("TextLabel")
	l.Position = pos; l.Size = size; l.BackgroundColor3 = Color3.new(0,0,0)
	l.BackgroundTransparency = 0.4; l.TextColor3 = Color3.new(1,1,1)
	l.TextScaled = true; l.Font = Enum.Font.GothamBold; l.Parent = gui
	return l
end
local speedL = label(UDim2.new(1,-220,1,-90), UDim2.fromOffset(200,70))
local timeL  = label(UDim2.new(0.5,-150,0,10), UDim2.fromOffset(300,50))
local msgL   = label(UDim2.new(0.5,-200,0.3,0), UDim2.fromOffset(400,60))
msgL.Visible = false
timeL.Text = "Drive through the white gate to start!"

local lapStart
local function flash(text)
	msgL.Text = text; msgL.Visible = true
	task.delay(2, function() msgL.Visible = false end)
end
LapEvent.OnClientEvent:Connect(function(kind, v)
	if kind == "start" then lapStart = os.clock()
	elseif kind == "lap" then flash(string.format("LAP: %.2fs", v))
	elseif kind == "checkpoint" then flash("Checkpoint "..(v-1).."/3") end
end)

RunService.RenderStepped:Connect(function()
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat and seat:IsA("VehicleSeat") then
		speedL.Visible = true
		speedL.Text = math.floor(seat.AssemblyLinearVelocity.Magnitude) .. " SPS"
	else
		speedL.Visible = false
	end
	if lapStart then timeL.Text = string.format("Lap time: %.2f", os.clock() - lapStart) end
end)
