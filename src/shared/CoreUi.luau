--!strict
-- Roblox's own UI around our full-screen screens, Lobby menus and the match's
-- draft (vault/01 Design/Lobby UI and Queue.md section 8, vault/01 Design/Match
-- HUD.md; LihFolk: Safe Areas and Insets, ScreenGui Fundamentals). Client only.
-- * `menuMode(on)`: while a full-screen menu is open, hide the chat window,
--   the chat bar, the player list and Roblox's touch controls so nothing in the menu sits under them;
--   on close, restore exactly what was showing before (Style.FLAGS switch).
-- * The HUD itself never needs this: its top row sits in Roblox's top-bar
--   strip and everything else is on the bottom dock, clear of both.

local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Style = require(script.Parent.Config.UiStyle)

local CoreUi = {}

type Saved = { playerList: boolean?, chatWindow: boolean?, chatBar: boolean?, touch: boolean? }
local saved: Saved? = nil
local keepMenuTouch = false
local lobbyTouchRestore: boolean? = nil

local function nativeTouch(): boolean?
	local ok, enabled = pcall(function()
		return GuiService.TouchControlsEnabled
	end)
	return if ok then enabled else nil
end

local function applyTouch(enabled: boolean?)
	if enabled ~= nil then
		pcall(function()
			GuiService.TouchControlsEnabled = lobbyTouchRestore == nil
				and (saved == nil or keepMenuTouch)
				and enabled
		end)
	end
end

-- The lobby's custom movement HUD replaces the native buttons across menus and loading covers.
function CoreUi.setLobbyTouch(on: boolean)
	if on == (lobbyTouchRestore ~= nil) then
		return
	end
	if on then
		lobbyTouchRestore = if saved then saved.touch else nativeTouch()
		applyTouch(lobbyTouchRestore)
	else
		local restore = lobbyTouchRestore
		lobbyTouchRestore = nil
		applyTouch(restore)
	end
end

local function config(className: string): Instance?
	return TextChatService:FindFirstChildOfClass(className)
end

local function getEnabled(inst: Instance?): boolean?
	if not inst then
		return nil
	end
	local ok, v = pcall(function()
		return (inst :: any).Enabled
	end)
	return if ok and typeof(v) == "boolean" then v else nil
end

local function setEnabled(inst: Instance?, on: boolean?)
	if inst and on ~= nil then
		pcall(function()
			(inst :: any).Enabled = on
		end)
	end
end

function CoreUi.menuMode(on: boolean, keepTouch: boolean?)
	if not Style.FLAGS.hideCoreUiInMenus then
		return
	end
	local window = config("ChatWindowConfiguration")
	local bar = config("ChatInputBarConfiguration")
	if on then
		keepMenuTouch = keepTouch == true
		if saved then
			applyTouch(saved.touch)
			return
		end
		local okList, list =
			pcall(StarterGui.GetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList)
		saved = {
			playerList = if okList then list else nil,
			chatWindow = getEnabled(window),
			chatBar = getEnabled(bar),
			touch = if lobbyTouchRestore ~= nil then lobbyTouchRestore else nativeTouch(),
		}
		-- Roblox's thumbstick and jump button take touches in their zones first
		-- (LihFolk: Debugging UI Layout and Input); a full-screen screen doesn't
		-- need them.
		applyTouch(saved.touch)
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
		setEnabled(window, false)
		setEnabled(bar, false)
	else
		local s = saved
		if not s then
			return
		end
		saved = nil
		if s.playerList ~= nil then
			pcall(
				StarterGui.SetCoreGuiEnabled,
				StarterGui,
				Enum.CoreGuiType.PlayerList,
				s.playerList
			)
		end
		setEnabled(window, s.chatWindow)
		setEnabled(bar, s.chatBar)
		applyTouch(s.touch)
	end
end

return CoreUi
