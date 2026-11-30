--!strict
-- Watches replicated PlayerData rewards (coins, tickets, items/cases/packs, guns, powers,
-- skins, charms, titles) and puts a row in the notification tray (Shared/RewardToast) for each gain, with where it
-- came from (RewardEvent, Config/RewardSources). Skips the join load, case/pack openings, and every source whose own
-- screen already shows the gain (`silent`), so nothing is said twice.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local CharmsConfig = require(ReplicatedStorage.Shared.Config.Charms)
local Inventory = require(ReplicatedStorage.Shared.Config.Inventory)
local LobbyCatalog = require(ReplicatedStorage.Lobby.ShopCatalog)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Mods = require(ReplicatedStorage.Shared.Mods)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local RewardSources = require(ReplicatedStorage.Shared.Config.RewardSources)
local RewardToast = require(ReplicatedStorage.Shared.RewardToast)
local SkinArt = require(ReplicatedStorage.Shared.SkinArt)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UiStyle = require(ReplicatedStorage.Shared.Config.UiStyle)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

local RewardToastController = {}

local player = Players.LocalPlayer

type Snapshot = {
	coins: number,
	tickets: number,
	items: { [string]: number },
	guns: { [string]: boolean },
	mods: { [string]: boolean },
	skins: { [string]: boolean },
	charms: { [string]: number },
	titles: { [string]: boolean },
}

local baseline: Snapshot? = nil
local diffThread: thread? = nil
-- Gains the server has named since the last look (RewardEvent), and how long one waits for its data to show up.
type Named = { from: string, coins: number, tickets: number, at: number }
local named: { Named } = {}
local NAMED_LIFE = 3

local function skinKey(gunId: string, line: string): string
	return gunId .. "\0" .. line
end

local function capture(): Snapshot
	local guns: { [string]: boolean } = {}
	for id, own in PlayerData.guns(player).owned do
		if own then
			guns[id] = true
		end
	end
	local mods: { [string]: boolean } = {}
	for id, own in PlayerData.mods(player).owned do
		if own then
			mods[id] = true
		end
	end
	local skins: { [string]: boolean } = {}
	for gunId, lines in PlayerData.skins(player) do
		for _, line in lines do
			skins[skinKey(gunId, line)] = true
		end
	end
	local charms = table.clone(PlayerData.charms(player).owned)
	local titles: { [string]: boolean } = {}
	for _, titleName in PlayerData.titles(player).owned do
		titles[titleName] = true
	end
	local items = table.clone(PlayerData.items(player))
	return {
		coins = PlayerData.coins(player),
		tickets = PlayerData.tickets(player),
		items = items,
		guns = guns,
		mods = mods,
		skins = skins,
		charms = charms,
		titles = titles,
	}
end

local function isOpeningCase(): boolean
	return player:GetAttribute("CaseOpeningActive") == true
		or player:GetAttribute("CaseRevealOpen") == true
end

local function syncPause()
	local inMatch = PlayZone.get(player) == "Match"
	local paused = inMatch and MatchState.phase(player) ~= "MatchEnd"
	RewardToast.setPaused(paused)
end

local function processDiff()
	diffThread = nil
	if not PlayerData.ready(player) then
		return
	end
	local prev = baseline
	local now = capture()
	baseline = now
	if not prev or isOpeningCase() then
		table.clear(named)
		return
	end

	-- What the server said about these gains.
	local told = named
	named = {}
	local loud: string? = nil -- the source of the things that aren't coins or Tickets
	local silent = false
	for i = #told, 1, -1 do
		if os.clock() - told[i].at > NAMED_LIFE then
			table.remove(told, i)
		end
	end
	for _, t in told do
		local source = RewardSources[t.from]
		if source and source.silent then
			silent = true
		elseif source then
			loud = source.label
		end
	end

	local function pay(delta: number, field: string, row: (amount: number, from: string?) -> ())
		for _, t in told do
			local part = math.min((t :: any)[field], delta)
			local source = RewardSources[t.from]
			if part > 0 then
				delta -= part
				if source and not source.silent then
					row(part, source.label)
				end
			end
		end
		if delta > 0 and not silent then
			row(delta, loud)
		end
	end
	pay(now.coins - prev.coins, "coins", function(amount, from)
		RewardToast.push({
			text = "Coins",
			amount = amount,
			from = from,
			key = "coins\0" .. (from or ""),
			icon = LobbyCatalog.ART.coin,
			accent = UiStyle.COLOR.primary,
			sound = "RewardCoinTick",
		})
	end)
	pay(now.tickets - prev.tickets, "tickets", function(amount, from)
		RewardToast.push({
			text = if amount == 1 then "Ticket" else "Tickets",
			amount = amount,
			from = from,
			key = "tickets\0" .. (from or ""),
			icon = LobbyCatalog.ART.ticket,
			accent = UiStyle.COLOR.primary,
			sound = "RewardCollect",
		})
	end)
	if silent and not loud then
		return -- its own screen shows what came
	end

	for id, count in now.items do
		local delta = count - (prev.items[id] or 0)
		if delta > 0 then
			local def = Inventory.ITEMS[id]
			RewardToast.push({
				text = if def then def.name else id,
				amount = delta,
				from = loud,
				key = `item\0{id}\0{loud or ""}`,
				icon = if def then def.icon else nil,
				accent = UiStyle.COLOR.primary,
				sound = "RewardCollect",
			})
		end
	end

	local function unlocked(
		one: string?,
		many: string,
		count: number,
		icon: string?,
		accent: Color3?
	)
		RewardToast.push({
			text = one or `{count} {many}`,
			from = loud,
			icon = icon,
			accent = accent or UiStyle.COLOR.info,
			sound = "RewardRare",
		})
	end

	local newGuns: { string } = {}
	for id in now.guns do
		if not prev.guns[id] then
			table.insert(newGuns, id)
		end
	end
	if #newGuns > 0 then
		local w = Weapons.get(newGuns[1])
		unlocked(
			if #newGuns == 1 then `{if w then w.displayName else newGuns[1]} unlocked` else nil,
			"guns unlocked",
			#newGuns,
			Theme.GUN[newGuns[1]]
		)
	end

	local newMods: { string } = {}
	for id in now.mods do
		if not prev.mods[id] then
			table.insert(newMods, id)
		end
	end
	if #newMods > 0 then
		local def = Mods.def(newMods[1])
		unlocked(
			if #newMods == 1 then `{if def then def.name else newMods[1]} unlocked` else nil,
			"powers unlocked",
			#newMods,
			if def then def.icon else nil,
			if def and #newMods == 1 then Theme.ROLE[def.role] else nil
		)
	end

	local newSkins: { { gun: string, line: string } } = {}
	for k in now.skins do
		if not prev.skins[k] then
			local gunId, line = string.match(k, "^([^\0]+)%z(.+)$")
			if gunId and line then
				table.insert(newSkins, { gun = gunId, line = line })
			end
		end
	end
	if #newSkins > 0 then
		local skin = newSkins[1]
		local w = Weapons.get(skin.gun)
		unlocked(
			if #newSkins == 1 then `{skin.line} {if w then w.displayName else skin.gun}` else nil,
			"new skins",
			#newSkins,
			SkinArt.portrait(skin.gun, skin.line) or Theme.GUN[skin.gun]
		)
	end

	local charmCount = 0
	local singleCharmId: string? = nil
	for cid, count in now.charms do
		local delta = count - (prev.charms[cid] or 0)
		if delta > 0 then
			charmCount += delta
			singleCharmId = if singleCharmId == nil then cid else ""
		end
	end
	if charmCount > 0 then
		local id = singleCharmId
		local cdef = if id and id ~= "" then CharmsConfig.DEFS[id] else nil
		unlocked(
			if id and id ~= "" then `{if cdef then cdef.name else id} charm` else nil,
			"charms",
			charmCount,
			nil,
			if cdef then cdef.accent else UiStyle.COLOR.success
		)
	end

	local newTitles: { string } = {}
	for name in now.titles do
		if not prev.titles[name] then
			table.insert(newTitles, name)
		end
	end
	if #newTitles > 0 then
		unlocked(
			if #newTitles == 1 then `{newTitles[1]} title` else nil,
			"titles unlocked",
			#newTitles,
			nil,
			UiStyle.COLOR.primary
		)
	end
end

local function scheduleDiff()
	if not baseline then
		return
	end
	if diffThread then
		pcall(task.cancel, diffThread)
	end
	diffThread = task.delay(0.25, processDiff)
end

local function resetBaseline()
	if diffThread then
		pcall(task.cancel, diffThread)
		diffThread = nil
	end
	table.clear(named)
	if PlayerData.ready(player) then
		baseline = capture()
	else
		baseline = nil
	end
end

local function watchStringValue(name: string)
	task.spawn(function()
		local value = player:WaitForChild(name, 30)
		if value and value:IsA("StringValue") then
			value.Changed:Connect(scheduleDiff)
		end
	end)
end

function RewardToastController.init() end

function RewardToastController.start()
	LobbyNet.event("RewardEvent").OnClientEvent:Connect(function(p: LobbyNet.RewardEventPayload)
		if typeof(p) ~= "table" or typeof(p.from) ~= "string" then
			return
		end
		table.insert(named, {
			from = p.from,
			coins = if typeof(p.coins) == "number" then p.coins else 0,
			tickets = if typeof(p.tickets) == "number" then p.tickets else 0,
			at = os.clock(),
		})
		scheduleDiff()
	end)
	StateValues.changed(player, "Coins"):Connect(scheduleDiff)
	StateValues.changed(player, "Tickets"):Connect(scheduleDiff)
	for _, valueName in
		{
			PlayerData.REPLICA,
			PlayerData.GUNS,
			PlayerData.MODS,
			PlayerData.SKINS,
			PlayerData.CHARMS,
			PlayerData.TITLES,
		}
	do
		watchStringValue(valueName)
	end

	StateValues.changed(player, "DataReady"):Connect(function()
		if PlayerData.ready(player) then
			task.delay(0.25, resetBaseline)
		else
			resetBaseline()
		end
	end)
	StateValues.changed(player, "OnbResetSeq"):Connect(function()
		task.delay(0.25, resetBaseline)
	end)
	if PlayerData.ready(player) then
		task.delay(0.25, resetBaseline)
	end

	PlayZone.onLocalChanged(syncPause)
	task.spawn(function()
		local phaseSignal = MatchState.changed("Phase")
		phaseSignal:Connect(syncPause)
	end)
	syncPause()
end

return RewardToastController
