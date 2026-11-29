--!strict
-- Watches replicated PlayerData rewards (coins, tickets, items/cases/packs, guns, powers,
-- skins, charms, titles) and fires top-center RewardToast banners with SFX whenever the player
-- earns or unlocks something, while skipping initial join load and 3D case/pack openings.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharmsConfig = require(ReplicatedStorage.Shared.Config.Charms)
local Inventory = require(ReplicatedStorage.Shared.Config.Inventory)
local LobbyCatalog = require(ReplicatedStorage.Lobby.ShopCatalog)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Mods = require(ReplicatedStorage.Shared.Mods)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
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
local suppressedCoins = 0
local suppressedTickets = 0
local suppressedTitles: { [string]: number } = {}

function RewardToastController.suppress(coins: number?, tickets: number?, title: string?)
	if coins and coins > 0 then
		suppressedCoins += coins
		task.delay(3, function()
			suppressedCoins = math.max(0, suppressedCoins - coins)
		end)
	end
	if tickets and tickets > 0 then
		suppressedTickets += tickets
		task.delay(3, function()
			suppressedTickets = math.max(0, suppressedTickets - tickets)
		end)
	end
	if title and title ~= "" then
		suppressedTitles[title] = (suppressedTitles[title] or 0) + 1
		task.delay(3, function()
			local left = (suppressedTitles[title] or 0) - 1
			suppressedTitles[title] = if left > 0 then left else nil
		end)
	end
end

local function commas(n: number): string
	local s = tostring(math.max(0, math.floor(n)))
	while true do
		local nextStr, k = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
		s = nextStr
		if k == 0 then
			break
		end
	end
	return s
end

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
		return
	end

	local coinDelta = now.coins - prev.coins
	if coinDelta > 0 and suppressedCoins > 0 then
		local take = math.min(coinDelta, suppressedCoins)
		coinDelta -= take
		suppressedCoins -= take
	end
	if coinDelta > 0 then
		local amt = commas(coinDelta)
		RewardToast.push({
			title = "Coins Earned",
			subtitle = `You've earned +{amt} Coins!`,
			leftIcon = LobbyCatalog.ART.coinStack,
			icon = LobbyCatalog.ART.coin,
			badge = "+" .. amt,
			accent = UiStyle.COLOR.primary,
			sound = "RewardCoinTick",
		})
	end

	local ticketDelta = now.tickets - prev.tickets
	if ticketDelta > 0 and suppressedTickets > 0 then
		local take = math.min(ticketDelta, suppressedTickets)
		ticketDelta -= take
		suppressedTickets -= take
	end
	if ticketDelta > 0 then
		local word = if ticketDelta == 1 then "Ticket" else "Tickets"
		RewardToast.push({
			title = word .. " Earned",
			subtitle = `You've earned ×{ticketDelta} {word}!`,
			icon = LobbyCatalog.ART.ticket,
			badge = `×{ticketDelta}`,
			accent = UiStyle.COLOR.primary,
			sound = "RewardCollect",
		})
	end

	for id, count in now.items do
		local delta = count - (prev.items[id] or 0)
		if delta > 0 then
			local def = Inventory.ITEMS[id]
			local name = if def then def.name else id
			RewardToast.push({
				title = name,
				subtitle = `You've received ×{delta} {name}!`,
				icon = if def then def.icon else nil,
				badge = `×{delta}`,
				accent = UiStyle.COLOR.primary,
				sound = "RewardCollect",
			})
		end
	end

	local newGuns: { string } = {}
	for id in now.guns do
		if not prev.guns[id] then
			table.insert(newGuns, id)
		end
	end
	if #newGuns == 1 then
		local id = newGuns[1]
		local w = Weapons.get(id)
		local name = if w then w.displayName else id
		RewardToast.push({
			title = "Gun Unlocked",
			subtitle = `You've unlocked {name}!`,
			icon = Theme.GUN[id],
			badge = "NEW",
			accent = UiStyle.COLOR.info,
			sound = "RewardRare",
		})
	elseif #newGuns > 1 then
		RewardToast.push({
			title = "Guns Unlocked",
			subtitle = `You've unlocked ×{#newGuns} Guns!`,
			icon = Theme.GUN[newGuns[1]],
			badge = `×{#newGuns}`,
			accent = UiStyle.COLOR.info,
			sound = "RewardRare",
		})
	end

	local newMods: { string } = {}
	for id in now.mods do
		if not prev.mods[id] then
			table.insert(newMods, id)
		end
	end
	if #newMods == 1 then
		local id = newMods[1]
		local def = Mods.def(id)
		local name = if def then def.name else id
		local accent = if def
			then Theme.ROLE[def.role] or UiStyle.COLOR.info
			else UiStyle.COLOR.info
		RewardToast.push({
			title = "Power Unlocked",
			subtitle = `You've unlocked {name}!`,
			icon = if def then def.icon else nil,
			badge = "NEW",
			accent = accent,
			sound = "RewardRare",
		})
	elseif #newMods > 1 then
		local first = Mods.def(newMods[1])
		RewardToast.push({
			title = "Powers Unlocked",
			subtitle = `You've unlocked ×{#newMods} Powers!`,
			icon = if first then first.icon else nil,
			badge = `×{#newMods}`,
			accent = UiStyle.COLOR.info,
			sound = "RewardRare",
		})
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
	if #newSkins == 1 then
		local s = newSkins[1]
		local w = Weapons.get(s.gun)
		local gunName = if w then w.displayName else s.gun
		RewardToast.push({
			title = "New Skin",
			subtitle = `You've received {s.line} {gunName}!`,
			icon = SkinArt.portrait(s.gun, s.line) or Theme.GUN[s.gun],
			badge = "NEW",
			accent = UiStyle.COLOR.info,
			sound = "RewardRare",
		})
	elseif #newSkins > 1 then
		local s = newSkins[1]
		RewardToast.push({
			title = "New Skins",
			subtitle = `You've received ×{#newSkins} new Skins!`,
			icon = SkinArt.portrait(s.gun, s.line) or Theme.GUN[s.gun],
			badge = `×{#newSkins}`,
			accent = UiStyle.COLOR.info,
			sound = "RewardRare",
		})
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
		if singleCharmId and singleCharmId ~= "" then
			local cdef = CharmsConfig.DEFS[singleCharmId]
			local name = if cdef then cdef.name else singleCharmId
			RewardToast.push({
				title = "New Charm",
				subtitle = `You've received {name}!`,
				badge = `×{charmCount}`,
				accent = if cdef then cdef.accent else UiStyle.COLOR.success,
				sound = "RewardRare",
			})
		else
			RewardToast.push({
				title = "New Charms",
				subtitle = `You've received ×{charmCount} Charms!`,
				badge = `×{charmCount}`,
				accent = UiStyle.COLOR.success,
				sound = "RewardRare",
			})
		end
	end

	local newTitles: { string } = {}
	for name in now.titles do
		if not prev.titles[name] then
			local count = suppressedTitles[name] or 0
			if count > 0 then
				suppressedTitles[name] = if count > 1 then count - 1 else nil
			else
				table.insert(newTitles, name)
			end
		end
	end
	if #newTitles == 1 then
		RewardToast.push({
			title = "Title Unlocked",
			subtitle = `You've unlocked the {newTitles[1]} title!`,
			badge = "NEW",
			accent = UiStyle.COLOR.primary,
			sound = "RewardRare",
		})
	elseif #newTitles > 1 then
		RewardToast.push({
			title = "Titles Unlocked",
			subtitle = `You've unlocked ×{#newTitles} Titles!`,
			badge = `×{#newTitles}`,
			accent = UiStyle.COLOR.primary,
			sound = "RewardRare",
		})
	end
end

local function scheduleDiff()
	if not baseline then
		return
	end
	if diffThread then
		pcall(task.cancel, diffThread)
	end
	diffThread = task.delay(0.2, processDiff)
end

local function resetBaseline()
	if diffThread then
		pcall(task.cancel, diffThread)
		diffThread = nil
	end
	suppressedCoins = 0
	suppressedTickets = 0
	table.clear(suppressedTitles)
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
