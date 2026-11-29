--!strict
-- Floor hold (owner 2026-11-22: "the player would just be in a void and the game would start but just every
-- round ends right away in a draw"). A match map is sent to each client on its own schedule; a fighter spawned
-- before it arrived fell through the void, died below the map's kill depth, and the round started with that
-- side empty (MatchService counts it as a draw). Right after each spawn this checks for floor under the
-- character; while there is none it holds the root still (anchored on this client, which owns its movement)
-- and asks Roblox to stream that spot, then lets go as soon as floor appears, or after FLOOR_HOLD.max seconds (in a
-- match matchMax: letting go over no floor is the void). In a match it also puts the body on its spawn spot itself
-- when the server's move never took (owner 2026-11-28: map loaded, "I was just in the void").
-- Only the first moments after a spawn: a jump over a gap mid-round is never held.
-- Once the fighter is on this screen with floor under it, it tells the server (BodyReady) until the
-- server confirms (BodySeen),
-- which keeps the round's barrier up until every player's has (owner 2026-11-25: "camera in the void, spectate
-- the other bots for a second, and then finally load in"; Config/Match BODY_READY_WAIT).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Match)
local HealthLog = require(ReplicatedStorage.Shared.HealthLog)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)

local FloorHoldController = {}

local HOLD = Config.FLOOR_HOLD
local player = Players.LocalPlayer
local tokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local FACE_FRAMES = 4 -- frames the first look is held (the camera scripts set their own on a new body)
local REPORTS = 40 -- BodyReady sends at most, per hold
local HELD = "FloorHeld" -- local attribute on a root this controller anchored (client-set, never replicated)

-- Lets go of a hold this controller put on `root` (any runner's): only roots carrying the HELD mark, so an anchor
-- someone else owns (the lobby's match lift) is left alone.
local function release(root: BasePart)
	if root:GetAttribute(HELD) ~= true then
		return
	end
	root:SetAttribute(HELD, nil)
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = false
end

-- The round's spot for `character`, as the server last set it (nil: a lobby body, or not placed yet).
local function spotOf(character: Model): CFrame?
	local at = character:GetAttribute("ArenaSpawn")
	if typeof(at) ~= "Vector3" then
		return nil
	end
	local facing = character:GetAttribute("ArenaCFrame")
	return if typeof(facing) == "CFrame" then facing else CFrame.new(at)
end

-- The server has this screen's word (BodyReady): said until it confirms, so one lost or early message can't leave
-- it waiting.
local function report(character: Model, spot: CFrame?, my: number)
	if not spot then
		return
	end
	local tries = 0
	while
		tokens[character] == my
		and player.Character == character
		and character.Parent
		and character:GetAttribute("BodySeen") ~= true
		and PlayZone.get(player) == "Match"
		and tries < REPORTS
	do
		tries += 1
		Net.event("BodyReady"):FireServer(character, spot.Position)
		task.wait(HOLD.resend)
	end
end

-- Looking down the spawn's own way (at the enemy's end) as the fighter first stands there, once per body: the
-- first-person camera keeps whatever way it was looking before the body moved.
local faced: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function face(character: Model, spot: CFrame)
	if faced[character] then
		return
	end
	faced[character] = true
	local look = spot.LookVector
	for _ = 1, FACE_FRAMES do
		local camera = workspace.CurrentCamera
		if
			not camera
			or camera.CameraType == Enum.CameraType.Scriptable
			or player.Character ~= character
			or not MatchState.isSpawnHold()
		then
			return
		end
		camera.CFrame = CFrame.lookAt(camera.CFrame.Position, camera.CFrame.Position + look)
		RunService.RenderStepped:Wait()
	end
end

local function hold(character: Model)
	local my = (tokens[character] or 0) + 1
	tokens[character] = my
	local found = character:WaitForChild("HumanoidRootPart", 20)
	if not (found and found:IsA("BasePart")) or tokens[character] ~= my then
		return
	end
	local root = found :: BasePart
	local spot = spotOf(character)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { character }
	local function floor(): boolean
		return workspace:Raycast(root.Position, Vector3.new(0, -HOLD.probe, 0), params) ~= nil
	end
	local started = os.clock()
	local limit = if spot then HOLD.matchMax else HOLD.max
	local askAt = 0
	local offSince: number? = nil
	local held, moved = false, false
	while tokens[character] == my and character.Parent and root.Parent do
		local now = os.clock()
		-- On its spot: a server move can reach this screen late, or be lost to the physics this client owns.
		local off = spot ~= nil and (root.Position - spot.Position).Magnitude > HOLD.drift
		if off and spot then
			local since = offSince or now
			offSince = since
			if now - since >= HOLD.driftFor then
				character:PivotTo(spot)
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				offSince = nil
				moved = true
				off = false
			end
		else
			offSince = nil
		end
		if not off and floor() then
			release(root)
			if held or moved then
				HealthLog.stage(
					"floor hold",
					player,
					string.format(
						"%.1fs%s",
						now - started,
						if moved then ", moved itself to its spawn" else ""
					)
				)
			end
			if spot then
				task.spawn(face, character, spot)
			end
			report(character, spot, my)
			return
		end
		if now - started >= limit then
			break
		end
		-- Marked on the root, not remembered in this call: a hold left by a destroyed runner (lobby → match) or by
		-- an older hold this one replaced is still ours to let go of (code audit 2026-11-27).
		if not root.Anchored or root:GetAttribute(HELD) == true then
			held = true
			root.Anchored = true
			root:SetAttribute(HELD, true)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		if now >= askAt then
			askAt = now + HOLD.ask
			local at = if spot then spot.Position else root.Position
			task.spawn(function()
				pcall(player.RequestStreamAroundAsync, player, at, HOLD.ask)
			end)
		end
		task.wait(HOLD.check)
	end
	if tokens[character] == my and root.Parent and character.Parent then
		release(root)
		warn(string.format("[Health] C floor hold: no floor after %ds, let go", limit))
		report(character, spot, my)
	end
end

local function watchCharacter(character: Model)
	local function again()
		task.spawn(hold, character)
	end
	character:GetAttributeChangedSignal("ArenaSpawn"):Connect(again)
	character:GetAttributeChangedSignal("ArenaTry"):Connect(function()
		-- the server's own second try: it hasn't heard this screen, or moved the body again
		if spotOf(character) then
			again()
		end
	end)
	again()
end

function FloorHoldController.start()
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
end

return FloorHoldController
