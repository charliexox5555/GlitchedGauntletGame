--!strict
-- The top-right bar in a match and in the range: SETTINGS, and in the range LEAVE (owner 2026-11-26: "a button to
-- leave ... a little leave thing ... L on computer and then some other keybind on controllers"). Leave, the L key
-- and D-pad left (Config/Input RangeLeave, rebindable in Settings) send you back to the lobby behind the loading
-- card (Util/RangeTransition; the server's RangeService checks the trip). The buttons are the Studio template
-- UI.Match.MatchSettingsTopbar (Leave added by tools/studio/AddLeaveButton.luau).
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local RS = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(RS.Shared.Config.Arena)
local ArenaIcons = require(RS.Shared.Config.ArenaIcons)
local Net = require(RS.Shared.Net)
local PlayZone = require(RS.Shared.PlayZone)
local UiMotion = require(RS.Shared.UiMotion)
local UiLayout = require(RS.Shared.UiLayout)
local InputMode = require(RS.Shared.InputMode)
local RangeTransition = require(script.Parent.Parent.Util.RangeTransition)
local Router = require(script.Parent.Parent.Util.Router)

local MatchSettingsButton = {}
local player = Players.LocalPlayer
local GAP = 12
local ROW_GAP = 8 -- px after the touch row's last button
local RELAYOUT_EVERY = 0.5 -- s: the touch row moves with the device and the touch layout editor

local function shownIn(zone: string): boolean
	return zone == "Match" or zone == "Range"
end

-- The last visible button of the touch row under Roblox's buttons (scoreboard, inspect), if touch shows.
local function touchRowEnd(playerGui: Instance): GuiObject?
	local touch = playerGui:FindFirstChild("Touch")
	local root = touch and touch:FindFirstChild("Root")
	local topLeft = root and root:FindFirstChild("TopLeft")
	-- (The row keeps its spot while the controls hide between rounds and the Touch screen is off, so Settings
	-- doesn't jump back up and push the scorebug down.)
	if not touch or not touch:IsA("ScreenGui") or not root or not topLeft then
		return nil
	end
	local last: GuiObject? = nil
	for _, name in { "ScoreboardButton", "InspectButton" } do
		local b = topLeft:FindFirstChild(name)
		if
			b
			and b:IsA("GuiObject")
			and (b.Visible or name == "ScoreboardButton")
			and b.AbsoluteSize.X > 0
		then
			if not last or b.AbsolutePosition.X > last.AbsolutePosition.X then
				last = b
			end
		end
	end
	return last
end

-- The arena: in and out any time (Services/ArenaService).
local function inArena(): boolean
	return PlayZone.get(player) == "Match" and PlayZone.matchId(player) == ArenaConfig.ID
end

-- Back to the lobby from the range (a menu open closes first).
local function leaveRange()
	if inArena() then
		Net.event("Arena"):FireServer("Leave")
		return
	end
	if PlayZone.get(player) ~= "Range" or UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	if Router.current() ~= nil then
		Router.close()
	end
	RangeTransition.travel()
end

function MatchSettingsButton.start()
	local playerGui = player:WaitForChild("PlayerGui")
	local sizeConn: RBXScriptConnection? = nil
	local viewportConn: RBXScriptConnection? = nil
	local settingsImage: string? = nil

	local function layout()
		local screen = playerGui:FindFirstChild("MatchSettingsTopbar")
		local bar = screen and screen:FindFirstChild("Bar")
		if not screen or not screen:IsA("ScreenGui") or not bar or not bar:IsA("Frame") then
			return
		end
		local family = UiLayout.family()
		local camera = Workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize
		local mobile = family == "Phone"
			or family == "Tablet"
			or (
				UserInputService.TouchEnabled
				and viewport ~= nil
				and math.min(viewport.X, viewport.Y) < UiLayout.PHONE_SHORT_SIDE
			)

		local inset = GuiService.TopbarInset
		local row = if mobile then touchRowEnd(playerGui) else nil
		local btnSize = if row
			then math.max(math.floor(row.AbsoluteSize.Y), 36) -- the touch row's size
			elseif inset.Height > 0 then math.clamp(math.floor(inset.Height), 36, 44)
			else 44
		local inRange = PlayZone.get(player) == "Range"
		local arena = inArena()
		local count = 0
		for _, name in { "Leave", "Settings" } do
			local button = bar:FindFirstChild(name)
			if button and button:IsA("GuiButton") then
				button.Visible = name ~= "Leave" or inRange or (arena and mobile) -- (desktop: ArenaHudController)
				if button.Visible then
					count += 1
				end
				button.Size = UDim2.fromOffset(btnSize, btnSize)
				local glyph = button:FindFirstChild("Glyph", true)
				local icon = button:FindFirstChild("Icon", true)
				if glyph and glyph:IsA("GuiObject") then
					local usePicture = arena and ArenaIcons.Leave ~= ""
					if usePicture and not icon then
						local made = Instance.new("ImageLabel")
						made.Name = "Icon"
						made.AnchorPoint = Vector2.new(0.5, 0.5)
						made.Position = UDim2.fromScale(0.5, 0.5)
						made.BackgroundTransparency = 1
						made.ScaleType = Enum.ScaleType.Fit
						made.Image = ArenaIcons.Leave
						made.ZIndex = glyph.ZIndex
						made.Parent = glyph.Parent
						icon = made
					end
					glyph.Visible = not usePicture
					local glyphSize = math.round(btnSize * 24 / 44)
					glyph.Size = UDim2.fromOffset(glyphSize, glyphSize)
					if icon and icon:IsA("ImageLabel") then
						icon.Visible = usePicture
					end
				end
				if icon and icon:IsA("ImageLabel") then
					local iconSize = math.round(btnSize * 26 / 44)
					icon.Size = UDim2.fromOffset(iconSize, iconSize)
					if name == "Settings" and settingsImage then
						icon.Image = if arena and ArenaIcons.Settings ~= ""
							then ArenaIcons.Settings
							else settingsImage
					end
				end
			end
		end
		count = math.max(count, 1)
		bar.Size = UDim2.fromOffset(btnSize * count + GAP * (count - 1), btnSize)

		local listLayout = bar:FindFirstChildOfClass("UIListLayout")
		if listLayout then
			listLayout.HorizontalAlignment = if mobile
				then Enum.HorizontalAlignment.Left
				else Enum.HorizontalAlignment.Right
		end

		-- Touch: the bar joins the scoreboard / inspect row under Roblox's buttons (Controllers/TouchController),
		-- which leaves the top row to Roblox's buttons, the scorebug and the weapon slots (owner 2026-11-27, phone:
		-- "the settings button and also the top bar button overlapped with ... the scoreboard").
		if row and screen:IsA("ScreenGui") then
			local at = row.AbsolutePosition
				+ Vector2.new(row.AbsoluteSize.X + ROW_GAP, row.AbsoluteSize.Y / 2)
			local rel = at - screen.AbsolutePosition
			bar.AnchorPoint = Vector2.new(0, 0.5)
			bar.Position = UDim2.fromOffset(math.round(rel.X), math.round(rel.Y))
			return
		end
		bar.AnchorPoint = Vector2.new(if mobile then 0 else 1, 0.5)
		bar.Position = if mobile then UDim2.new(0, 12, 0.5, 0) else UDim2.new(1, -12, 0.5, 0)
	end

	local function watchCamera()
		if viewportConn then
			viewportConn:Disconnect()
			viewportConn = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			viewportConn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
		end
	end

	local function mount(screen: Instance)
		if screen.Name ~= "MatchSettingsTopbar" or not screen:IsA("ScreenGui") then
			return
		end
		if sizeConn then
			sizeConn:Disconnect()
			sizeConn = nil
		end
		sizeConn = screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
		local button = screen:FindFirstChild("Settings", true)
		local icon = button and button:FindFirstChild("Icon", true)
		settingsImage = if icon and icon:IsA("ImageLabel") then icon.Image else nil
		local settingsFace = button and button:FindFirstChild("Face")
		local pop = button and button:FindFirstChild("Pop", true)
		if button and button:IsA("GuiButton") and pop and pop:IsA("UIScale") then
			UiMotion.button(button, pop, function()
				if shownIn(PlayZone.get(player)) then
					if inArena() and settingsFace and settingsFace:IsA("GuiObject") then
						UiMotion.confirmPress(settingsFace)
					end
					Router.toggle("Settings")
				end
			end)
		end
		local leave = screen:FindFirstChild("Leave", true)
		local leaveFace = leave and leave:FindFirstChild("Face")
		local leavePop = leave and leave:FindFirstChild("Pop", true)
		if leave and leave:IsA("GuiButton") and leavePop and leavePop:IsA("UIScale") then
			UiMotion.button(leave, leavePop, function()
				if inArena() and leaveFace and leaveFace:IsA("GuiObject") then
					UiMotion.confirmPress(leaveFace)
				end
				leaveRange()
			end)
		end
		screen.Enabled = shownIn(PlayZone.get(player))
		layout()
	end

	watchCamera()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		watchCamera()
		layout()
	end)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout)
	InputMode.changed:Connect(layout)
	player:GetAttributeChangedSignal(PlayZone.MATCH_ID):Connect(layout)
	-- the touch row moves with the device, the controls showing and the touch layout editor
	task.spawn(function()
		while true do
			task.wait(RELAYOUT_EVERY)
			local screen = playerGui:FindFirstChild("MatchSettingsTopbar")
			if screen and screen:IsA("ScreenGui") and screen.Enabled then
				layout()
			end
		end
	end)
	playerGui.ChildAdded:Connect(mount)
	local current = playerGui:FindFirstChild("MatchSettingsTopbar")
	if current then
		mount(current)
	end
	PlayZone.onLocalChanged(function(zone)
		if Router.current() == "Settings" then
			Router.close()
		end
		local screen = playerGui:FindFirstChild("MatchSettingsTopbar")
		if screen and screen:IsA("ScreenGui") then
			screen.Enabled = shownIn(zone)
			if screen.Enabled then
				layout()
			end
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local zone = PlayZone.get(player)
		-- D-pad right opens the gun terminal in the range (LoadoutController), so it's Settings in a match only
		if
			(input.KeyCode == Enum.KeyCode.F10 and shownIn(zone))
			or (input.KeyCode == Enum.KeyCode.DPadRight and zone == "Match")
		then
			Router.toggle("Settings")
		end
	end)
	-- L / D-pad left (Config/Input RangeLeave: an InputAction, so a rebind in Settings applies)
	task.spawn(function()
		local ctx = player:WaitForChild("PlayContext", 60)
		if not ctx then
			return
		end
		local function hook(a: Instance)
			if a:IsA("InputAction") and a.Name == "RangeLeave" then
				a.Pressed:Connect(function()
					-- (the arena leaves by its button: L and D-pad left are too easy to press in a fight)
					if Router.current() == nil and PlayZone.get(player) == "Range" then
						leaveRange()
					end
				end)
			end
		end
		for _, a in ctx:GetChildren() do
			hook(a)
		end
		ctx.ChildAdded:Connect(hook)
	end)
	RangeTransition.start()
end

return MatchSettingsButton
