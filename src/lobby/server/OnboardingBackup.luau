--!strict
-- The admin panel's START FULL ONBOARDING plays the first session on a real save: this keeps what it resets until
-- RESTORE SAVE puts it back (Services/AdminService). Its own DataStore, so it survives the teleports of a whole first
-- session, and player saves hold nothing about it. One copy per player: a second run never replaces the first copy.

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local OnboardingBackup = {}

-- PlayerData fields START FULL ONBOARDING resets.
OnboardingBackup.FIELDS = table.freeze({
	"prog",
	"onb",
	"guns",
	"gunxp",
	"mods",
	"coins",
	"tasks",
	"earn",
	"items",
	"tickets",
	"daily",
	"login",
})

local STORE = if RunService:IsStudio() then "AdminOnboardingV1_Studio" else "AdminOnboardingV1"
local studioCopies: { [number]: { [string]: any } } = {}

local function ephemeral(): boolean
	return RunService:IsStudio() and workspace:GetAttribute("FreshOnboarding") == true
end

local function key(userId: number): string
	return tostring(userId)
end

-- Keeps `data`'s fields if nothing is kept yet. False: not kept (don't reset anything).
function OnboardingBackup.keep(userId: number, data: { [string]: any }): boolean
	local copy: { [string]: any } = { v = data.v, tickets = data.tickets }
	for _, field in OnboardingBackup.FIELDS do
		copy[field] = data[field]
	end
	if ephemeral() then
		studioCopies[userId] = studioCopies[userId] or copy
		return true
	end
	local ok, err = pcall(function()
		DataStoreService:GetDataStore(STORE):UpdateAsync(key(userId), function(old)
			return if old == nil then copy else nil
		end)
	end)
	if not ok then
		warn(`[Admin] onboarding copy of {userId} not kept: {err}`)
	end
	return ok
end

function OnboardingBackup.read(userId: number): { [string]: any }?
	if ephemeral() then
		return studioCopies[userId]
	end
	local ok, got = pcall(function()
		return DataStoreService:GetDataStore(STORE):GetAsync(key(userId))
	end)
	return if ok and typeof(got) == "table" then got :: any else nil
end

function OnboardingBackup.clear(userId: number)
	if ephemeral() then
		studioCopies[userId] = nil
		return
	end
	pcall(function()
		DataStoreService:GetDataStore(STORE):RemoveAsync(key(userId))
	end)
end

return OnboardingBackup
