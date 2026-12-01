--!strict
-- Whose effect is being drawn (ModFxController sets `current` while it handles one ModFx event, so what that event
-- draws knows its owner). An owner is the server's key for a caster ("p<UserId>" or a bot's id): when somebody leaves a
-- match that goes on, the server sends ModFx "OwnerClear" with it and their lasting effects go from every screen.

local FxOwner = {}

FxOwner.current = nil :: string?

-- Whether something drawn for `owner` goes with `who` (nil: everything goes).
function FxOwner.goes(owner: string?, who: string?): boolean
	return who == nil or owner == who
end

return FxOwner
