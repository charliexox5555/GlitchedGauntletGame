--!strict
-- Daily login board and claim controls mounted inside Shop's DAILY tab.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Inventory = require(ReplicatedStorage.Shared.Config.Inventory)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local LoginRewards = require(ReplicatedStorage.Shared.LoginRewards)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local ShopCatalog = require(ReplicatedStorage.Lobby.ShopCatalog)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local UiSfx = require(ReplicatedStorage.Shared.UiSfx)

local ShopLogin = {}
local player = Players.LocalPlayer
local WHITE = Color3.new(1, 1, 1)
local coinText: ((number) -> string)? = nil

-- Login rewards board (DAILY tab; Services/LoginRewardService decides, this only draws).
-- Studio holds the look: Day1 is drawn claimed, Day4 today and Day5 still to come, so
-- their colours are read once as the three styles. Each cell has a clear "Hit" button.
type CellLook = { bg: Color3, bgT: number, day: Color3, text: Color3 }
local loginCells: { [number]: Frame } = {}
local loginLooks: { claimed: CellLook, today: CellLook, future: CellLook, grand: CellLook }? = nil
local loginNote: TextLabel? = nil
local loginBoard: GuiObject? = nil
local loginHead: GuiObject? = nil

local function lookOf(cell: Frame, textName: string): CellLook
	local day = cell:FindFirstChild("Day")
	local text = cell:FindFirstChild(textName)
	return {
		bg = cell.BackgroundColor3,
		bgT = cell.BackgroundTransparency,
		day = if day and day:IsA("TextLabel") then day.TextColor3 else WHITE,
		text = if text and text:IsA("TextLabel") then text.TextColor3 else WHITE,
	}
end

function ShopLogin.words(r: Economy.Reward, formatCoins: (number) -> string): string
	local parts: { string } = {}
	local item = if r.item then Inventory.ITEMS[r.item] else nil
	if item then
		table.insert(parts, item.name)
	end
	if r.coins then
		table.insert(parts, formatCoins(r.coins) .. " COINS")
	end
	if r.tickets then
		table.insert(parts, `{r.tickets} TICKET{if r.tickets == 1 then "" else "S"}`)
	end
	return table.concat(parts, " + ")
end

function ShopLogin.art(r: Economy.Reward): string?
	local item = if r.item then Inventory.ITEMS[r.item] else nil
	if item and item.icon then
		return item.icon
	end
	if r.coins then
		return if r.coins >= 1000 then ShopCatalog.ART.coinStack else ShopCatalog.ART.coin
	end
	if r.tickets then
		return ShopCatalog.ART.ticket
	end
	return nil
end

local function loginState(): (LoginRewards.Login, number)
	local last = StateValues.get(player, "LoginLast")
	local step = StateValues.get(player, "LoginStep")
	local login = LoginRewards.clean({ last = last, step = step })
	return login, Economy.day(math.floor(workspace:GetServerTimeNow()))
end

function ShopLogin.draw()
	local looks, formatCoins = loginLooks, coinText
	if not looks or not formatCoins then
		return
	end
	local login, today = loginState()
	local current, waiting = LoginRewards.board(login, today)
	for step, cell in loginCells do
		local reward = Economy.LOGIN[step]
		local grand = step == LoginRewards.STEPS
		local state = if step < current or (step == current and not waiting)
			then "claimed"
			elseif step == current then "today"
			else "future"
		local look = if state == "claimed"
			then looks.claimed
			elseif state == "today" then looks.today
			elseif grand then looks.grand
			else looks.future
		cell.BackgroundColor3 = look.bg
		cell.BackgroundTransparency = look.bgT
		local day = cell:FindFirstChild("Day")
		if day and day:IsA("TextLabel") then
			day.TextColor3 = look.day
		end
		local words = cell:FindFirstChild(if grand then "Prize" else "Amount")
		if words and words:IsA("TextLabel") then
			words.Text = if state == "claimed"
				then "CLAIMED"
				elseif state == "today" then "CLAIM"
				else ShopLogin.words(reward, formatCoins)
			words.TextColor3 = if grand and state == "future" then words.TextColor3 else look.text
		end
		local icon = cell:FindFirstChild("Coin")
		local art = icon and icon:FindFirstChild("Art")
		local id = ShopLogin.art(reward)
		if icon and icon:IsA("GuiObject") then
			icon.Visible = id ~= nil
		end
		if art and art:IsA("ImageLabel") and id then
			art.Image = id
		end
	end
	local note = loginNote
	if note then
		if waiting then
			note.Text = `DAY {current} OF {LoginRewards.STEPS}`
		else
			local left = Economy.DAY_SECONDS
				- (math.floor(workspace:GetServerTimeNow()) % Economy.DAY_SECONDS)
			note.Text = string.format("NEXT REWARD IN %dH %02dM", left // 3600, (left % 3600) // 60)
		end
	end
end

local function claimLogin(
	step: number,
	formatCoins: (number) -> string,
	toast: (string, string) -> ()
)
	if not PlayerData.ready(player) then
		toast("Still loading your data, try again", "info")
		return
	end
	local login, today = loginState()
	local current, waiting = LoginRewards.board(login, today)
	if step == current and waiting then
		UiSfx.cue("Click")
		LobbyNet.event("LoginClaim"):FireServer()
	elseif step > current then
		toast(
			`Day {step}: {ShopLogin.words(Economy.LOGIN[step], formatCoins)}. Log in each day to reach it`,
			"info"
		)
	elseif step == current then
		toast("Already claimed today. Come back tomorrow!", "info")
	end
end

function ShopLogin.bind(
	scroll: ScrollingFrame,
	formatCoins: (number) -> string,
	toast: (string, string) -> ()
)
	local login = scroll:FindFirstChild("Login", true)
	if not (login and login:IsA("GuiObject")) then
		return
	end
	loginBoard = login
	coinText = formatCoins
	for step = 1, LoginRewards.STEPS do
		local cell = login:FindFirstChild("Day" .. step, true)
		if cell and cell:IsA("Frame") then
			loginCells[step] = cell
			local hit = cell:FindFirstChild("Hit")
			if hit and hit:IsA("GuiButton") then
				hit.Activated:Connect(function()
					claimLogin(step, formatCoins, toast)
				end)
			end
		end
	end
	local c1, c4, c5, c7 =
		loginCells[1], loginCells[4], loginCells[5], loginCells[LoginRewards.STEPS]
	if c1 and c4 and c5 and c7 then
		loginLooks = {
			claimed = lookOf(c1, "Amount"),
			today = lookOf(c4, "Amount"),
			future = lookOf(c5, "Amount"),
			grand = lookOf(c7, "Prize"),
		}
	end
	local head = login.Parent and login.Parent:FindFirstChild("Head_LOGIN REWARDS")
	loginHead = if head and head:IsA("GuiObject") then head else nil
	local note = head and head:FindFirstChild("Note")
	loginNote = if note and note:IsA("TextLabel") then note else nil
	ShopLogin.draw()
end

function ShopLogin.hasReward(): boolean
	if not PlayerData.ready(player) then
		return false
	end
	local login, today = loginState()
	return LoginRewards.nextStep(login, today) ~= nil
end

function ShopLogin.scrollTarget(): (GuiObject?, GuiObject?)
	return loginBoard, loginHead
end

return ShopLogin
