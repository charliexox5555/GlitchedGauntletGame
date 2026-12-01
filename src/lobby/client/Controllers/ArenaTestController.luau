--!strict
-- Studio only: the ARENA button (and F7) that joins and leaves the arena while the Workspace attribute ArenaTest is on
-- (server: Services/ArenaTestService). Like the RANGE shortcut beside it, a test tool, not game UI.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config.Arena)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)

local ArenaTestController = {}

local REMOTE_NAME = "StudioArenaToggle"
local HOTKEY = Enum.KeyCode.F7

function ArenaTestController.start()
	if not RunService:IsStudio() then
		return
	end
	local lobby = ReplicatedStorage:WaitForChild("Lobby", 10)
	local found = lobby and lobby:WaitForChild(REMOTE_NAME, 10)
	if not found or not found:IsA("RemoteEvent") then
		return
	end
	local remote = found
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "StudioArenaShortcut"
	gui:SetAttribute("LobbyGui", true) -- the match client never clears it
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 26

	local button = Instance.new("TextButton")
	button.Name = "ArenaToggle"
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -18, 0, 54)
	button.Size = UDim2.fromOffset(172, 34)
	button.BackgroundColor3 = Color3.fromHex("171A22")
	button.TextColor3 = Color3.fromHex("F4F6F9")
	button.FontFace = Font.new("rbxassetid://12187365977", Enum.FontWeight.Bold)
	button.TextSize = 14
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = button
	button.Parent = gui

	local function inArena(): boolean
		return PlayZone.get(player) == "Match" and PlayZone.matchId(player) == Config.ID
	end
	local function refresh()
		gui.Enabled = workspace:GetAttribute(Config.TEST_ATTRIBUTE) == true
			and (PlayZone.get(player) == "Lobby" or inArena())
		button.Text = if inArena() then "LEAVE ARENA [F7]" else "JOIN ARENA [F7]"
	end
	local function trigger()
		if
			workspace:GetAttribute(Config.TEST_ATTRIBUTE) == true
			and (PlayZone.get(player) == "Lobby" or inArena())
		then
			remote:FireServer()
		end
	end
	button.Activated:Connect(trigger)
	gui.Parent = player:WaitForChild("PlayerGui")
	refresh()
	player:GetAttributeChangedSignal(PlayZone.ATTRIBUTE):Connect(refresh)
	player:GetAttributeChangedSignal(PlayZone.MATCH_ID):Connect(refresh)
	workspace:GetAttributeChangedSignal(Config.TEST_ATTRIBUTE):Connect(refresh)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == HOTKEY then
			trigger()
		end
	end)
end

return ArenaTestController
