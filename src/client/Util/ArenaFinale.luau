--!strict
-- The end of an arena match: the same winners' cutscene a duel ends on (Util/WinCutscene, vault/02 Art/Win
-- Cutscene.md), with the table's top three, best in front. `play` calls `onScreen` once, when the results belong over
-- its last pose (or at once when there is nobody to show); `stop` gives the screen back.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config.Arena)
local Fighters = require(ReplicatedStorage.Shared.Util.Fighters)

local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local DeathFxController = require(script.Parent.Parent.Controllers.DeathFxController)
local SpectateController = require(script.Parent.Parent.Controllers.SpectateController)
local ViewmodelController = require(script.Parent.Parent.Controllers.ViewmodelController)
local WeaponController = require(script.Parent.Parent.Controllers.WeaponController)
local ArenaState = require(script.Parent.ArenaState)
local UiSound = require(script.Parent.UiSound)
local WinCutscene = require(script.Parent.WinCutscene)

local ArenaFinale = {}

local player = Players.LocalPlayer
local KEEP: { [string]: boolean } = { ArenaResults = true, WinCutscene = true }
local BODIES_WAIT = 2 -- seconds a streamed-out winner may take to arrive

local active = false
local token = 0
local hiddenParts: { Instance } = {}
local hiddenGuis: { ScreenGui } = {}

local function bodyOf(row: ArenaState.Row): Model?
	if row.userId then
		local p = Players:GetPlayerByUserId(row.userId)
		return p and p.Character
	end
	return Fighters.botBody(row.id)
end

local function hideLive()
	for _, body in Fighters.bodies() do
		for _, d in body:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = 1
				table.insert(hiddenParts, d)
			end
		end
	end
	for _, copy in CollectionService:GetTagged(DeathFxController.COPY_TAG) do
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = 1
			end
		end
	end
end

local function hideScreens()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	for _, g in playerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and not KEEP[g.Name] then
			g.Enabled = false
			table.insert(hiddenGuis, g)
		end
	end
end

function ArenaFinale.active(): boolean
	return active
end

-- `all`: the table; `side`: the winning side of a team match (its best three stand there), nil in a free-for-all.
function ArenaFinale.play(all: { ArenaState.Row }, side: number?, onScreen: () -> ())
	if active then
		return
	end
	local rows: { ArenaState.Row } = {}
	for _, row in all do
		if not side or row.side == side then
			table.insert(rows, row)
		end
	end
	active = true
	token += 1
	local my = token
	task.spawn(function()
		local winners: { Model } = {}
		local guns: { [number]: string } = {}
		local function collect()
			table.clear(winners)
			table.clear(guns)
			for place = 1, math.min(Config.TOP_FACES, #rows) do
				local body = bodyOf(rows[place])
				if body and body:FindFirstChild("HumanoidRootPart") then
					table.insert(winners, body)
					if rows[place].weapon then
						guns[#winners] = rows[place].weapon :: string
					end
				end
			end
		end
		collect()
		local by = os.clock() + BODIES_WAIT
		while
			(#winners < math.min(Config.TOP_FACES, #rows) or not WinCutscene.isPreloaded())
			and os.clock() < by
			and token == my
		do
			task.wait(0.1)
			collect()
		end
		if token ~= my then
			return
		end
		SpectateController.stop()
		DeathFxController.clearGrade()
		WeaponController.setSpectating(true)
		ViewmodelController.unequip()
		CameraController.setZoom(nil, 0)
		hideLive()
		hideScreens()
		local shown = false
		local function screen()
			if not shown and token == my then
				shown = true
				CameraController.setCursorVisible(true)
				onScreen()
			end
		end
		local played = WinCutscene.play(winners, {
			guns = guns,
			onScreen = screen,
			onFrame = function()
				for _, d in hiddenParts do
					(d :: any).LocalTransparencyModifier = 1
				end
			end,
		})
		if not played then
			UiSound.play("MatchEnd")
			screen()
		end
	end)
end

function ArenaFinale.stop()
	if not active then
		return
	end
	active = false
	token += 1
	WinCutscene.stop()
	CameraController.setOverride(nil)
	for _, d in hiddenParts do
		if d.Parent then
			(d :: any).LocalTransparencyModifier = 0
		end
	end
	table.clear(hiddenParts)
	for _, g in hiddenGuis do
		if g.Parent then
			g.Enabled = true
		end
	end
	table.clear(hiddenGuis)
	CameraController.setCursorVisible(false)
	WeaponController.setSpectating(false)
end

return ArenaFinale
