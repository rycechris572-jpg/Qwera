-- Owera: Auto Block, built from two sources. The markers the game puts into a fighter's character while it acts (the
-- KittyWare hub), and the animation lists (Auto Tech). Each can be switched on or off on its own.

-- Check for table that is shared between executions.
if not shared then
	return warn("No shared, no script.")
end

-- Module table.
local Owera = {}

-- Run one subsystem on its own, so its error cannot skip the others. Errors are reported with a traceback,
-- at most once every five seconds per name.
Owera.errorAt = {}
function Owera.guard(name, callback, ...)
	local ok, message = xpcall(callback, debug.traceback, ...)
	if not ok then
		local now = os.clock()
		if not Owera.errorAt[name] or now - Owera.errorAt[name] >= 5 then
			Owera.errorAt[name] = now
			warn("[owera] " .. name .. ": " .. tostring(message))
		end
	end

	return ok
end

-- A second execution replaces the first instead of running beside it.
if shared.Owera then
	Owera.guard("previous detach", shared.Owera.detach)
end

-- Constants.
local VERSION = "0.4.0"
local CONFIG_FOLDER = "owera"
local CONFIG_FILE = CONFIG_FOLDER .. "/config.json"
local BLOCK_KEY = Enum.KeyCode.F

-- The gap between two M1s, how long a click is held, and how long block waits to come back after an M1.
local M1_GAP = 0.12
local M1_HOLD = 0.06
local M1_RESUME = 0.26

-- Markers: how far a barrage reaches, how far past that it lasts, when its slow has to show, the longest it is held,
-- how far a dash is predicted and how long a predicted dash is blocked.
local BARRAGE_RANGE = 18
local BARRAGE_LEAVE = 5
local BARRAGE_GRACE = 0.1
local BARRAGE_CAP = 4
local FAR_DASH_RANGE = 28
local DASH_HOLD = 0.35
local RENEW = 0.2

-- An M1 after a block is tried this long, and an enemy is faced this long for it.
local AFTER_WINDOW = 0.45
local FACE_FOR = 0.15

-- Shove M1 looks at enemies inside this tested range. Consecutive Block has its own Fixed range setting.
local MOVE_RANGE = 10

-- The animation of a shove, and of a set of consecutive punches.
local SHOVE_IDS = { [10471336737] = true }
local CONSEC_IDS = { [10466974800] = true }

-- The same enemy is answered once per shove, and a shove M1 that a click just turned down is retried this long.
local SHOVE_COOLDOWN = 0.6
local SHOVE_RETRY = 0.25

-- A consecutive block is renewed every frame with this deadline, so it ends the frame the punches do. An enemy
-- this far past the range has left.
local CONSEC_RENEW = 0.2
local CONSEC_LEAVE = 6

-- Who counts as aiming at us: the angle between the way an enemy faces and the way to us, widened by how big our
-- body looks from where they stand, and never wider than AIM_MAX. Inside CLOSE_ANY any facing counts.
local AIM_ANGLE = math.rad(70)
local AIM_MAX = math.rad(115)
local HITBOX_HALF = 2.5
local CLOSE_ANY = 5

-- Animation ids of plain swings, short moves and heavier moves.
local SWING_IDS = {
	[10469493270] = true,
	[10469630950] = true,
	[10469639222] = true,
	[10469643643] = true,
	[13532562418] = true,
	[13532600125] = true,
	[13532604085] = true,
	[13294471966] = true,
	[13491635433] = true,
	[13296577783] = true,
	[13295919399] = true,
	[13295936866] = true,
	[13370310513] = true,
	[13390230973] = true,
	[13378751717] = true,
	[13378708199] = true,
	[14004222985] = true,
	[13997092940] = true,
	[14001963401] = true,
	[14136436157] = true,
	[15259161390] = true,
	[15240216931] = true,
	[15240176873] = true,
	[15162694192] = true,
	[16515503507] = true,
	[16515520431] = true,
	[16515448089] = true,
	[16552234590] = true,
	[17889458563] = true,
	[17889461810] = true,
	[17889471098] = true,
	[17889290569] = true,
	[123005629431309] = true,
	[100059874351664] = true,
	[104895379416342] = true,
}
local SHORT_IDS = {
	[13380255751] = true,
	[134775406437626] = true,
}
local LONG_IDS = {
	[10468665991] = true,
	[10466974800] = true,
	[10471336737] = true,
	[12510170988] = true,
	[12272894215] = true,
	[12296882427] = true,
	[12307656616] = true,
	[101588604872680] = true,
	[105442749844047] = true,
	[109617620932970] = true,
	[131820095363270] = true,
	[135289891173395] = true,
	[125955606488863] = true,
	[12534735382] = true,
	[12502664044] = true,
	[12509505723] = true,
	[12618271998] = true,
	[12684390285] = true,
	[13376869471] = true,
	[13294790250] = true,
	[13376962659] = true,
	[13501296372] = true,
	[13556985475] = true,
	[145162735010] = true,
	[14046756619] = true,
	[14299135500] = true,
	[14351441234] = true,
	[15290930205] = true,
	[15145462680] = true,
	[15295895753] = true,
	[15295336270] = true,
	[16139108718] = true,
	[16515850153] = true,
	[16431491215] = true,
	[16597322398] = true,
	[16597912086] = true,
	[17799224866] = true,
	[17838006839] = true,
	[17857788598] = true,
	[18179181663] = true,
	[113166426814229] = true,
	[116753755471636] = true,
	[116153572280464] = true,
	[114095570398448] = true,
	[77509627104305] = true,
}

-- The two animations of a side dash, for Dash predict and Side Dash M1. Only these start an M1 by animation: running,
-- strafing and walking up never do.
local SIDE_IDS = {
	[10480793962] = true,
	[10480796021] = true,
}

-- What the game puts into a fighter's character, by name, while the fighter does something.
local function setOf(names)
	local set = {}
	for _, name in ipairs(names) do
		set[name] = true
	end

	return set
end

-- Moves an M1 interrupts.
local INTERRUPT_MOVES = setOf({
	"Shove", "Normal Punch", "Uppercut", "Flowing Water", "Lethal Whirlwind Stream", "Hunter's Grasp", "Doom Dive",
	"Crowd Buster", "Hammer Heel", "Binding Cloth", "Jet Dive", "Blitz Shot", "Ignition Burst", "Flash Strike",
	"Scatter", "Explosive Shuriken", "Homerun", "Beatdown", "Four Ball", "Quick Slice", "Atmos Cleave", "Pinpoint Cut",
	"Crushing Pull", "Windstorm Fury", "Stone Coffin", "Expulsive Push", "GoPush", "Vanishing Kick", "Whirlwind Drop",
	"Head First", "Weboom", "Plasma Cannon", "Trinity Tear", "Twin Burst", "TornadoBind",
})
local BARRAGE_MOVES = setOf({ "Consecutive Punches", "Machine Gun Blows", "Bullet Barrage" })
local DASH_FLAGS = setOf({ "dodgevelocity", "InDash", "SideDash" })

-- Nothing is answered while we are in one of these states, while the enemy is in one of those, and no M1 goes out
-- at an enemy in one of the last.
local IGNORE_LOCAL = setOf({ "Counter", "HunterCounter", "DoingEmote", "CancelEmote", "CancelEmote2", "BeingLaunched", "Ragdoll", "Freeze", "BarrageBind" })
local IGNORE_ENEMY = setOf({ "DoingEmote", "CancelEmote", "CancelEmote2", "BeingLaunched", "Freeze" })
local IGNORE_M1 = setOf({ "Counter", "AbsoluteImmortal", "AtomicCounter", "HunterCounter", "UpFrames", "Ragdoll", "ForceField", "CanBringUp" })

-- The kind of marker a name is.
local STATUS_KIND = { M1ing = "M1", NoBlock = "NOBLOCK" }
for name in pairs(INTERRUPT_MOVES) do
	STATUS_KIND[name] = "INTERRUPT"
end

for name in pairs(BARRAGE_MOVES) do
	STATUS_KIND[name] = "BARRAGE"
end

for name in pairs(DASH_FLAGS) do
	STATUS_KIND[name] = "DASH"
end


-- The same enemy is not answered with an M1 twice inside this time, whichever feature sent the first.
local ANSWER_COOLDOWN = 0.3

-- Side dash M1. A dash is answered while its animation is this young (wider close up: a close dash is never
-- "missed"), the same enemy is answered once per dash, and a far dash only counts when the enemy faces toward us.
local SIDE_START_WINDOW = 0.2
local SIDE_CLOSE_WINDOW = 0.4
local SIDE_COOLDOWN = 0.3
local SIDE_AIM_DOT = 0.2

-- A dash also shows in how the enemy moves: the speed across the ground leaps within a frame or two, sideways against
-- the way the enemy faces. Close up the bar is lower, and for a moment after a dash marker it is lower still.
local FLAT = Vector3.new(1, 0, 1)
local SIDE_BURST_SPEED = 34
local SIDE_BURST_JUMP = 22
local SIDE_CLOSE_SPEED = 30
local SIDE_CLOSE_JUMP = 18
local SIDE_KEEN_SPEED = 22
local SIDE_KEEN_JUMP = 12
local SIDE_MARK_KEEN = 0.2
local SIDE_SIDEWAYS = 0.7

-- A hit's knockback is speed too: nothing is read as a dash this long after the enemy lost health. A dash already
-- carrying the enemy away from us faster than SIDE_AWAY_SPEED is not coming at us.
local SIDE_HURT_QUIET = 0.6
local SIDE_AWAY_SPEED = 8

-- A dash is judged where it will be this far ahead, with this much slack around a range, and the enemies this far
-- past the ranges are still watched.
local SIDE_LOOKAHEAD = 0.1
local SIDE_CLOSE_SLACK = 4
local SIDE_REACH_SLACK = 10

-- An M1 the gap turned down is retried this long (longer close up), a click is held this long, and we turn this many
-- seconds ahead of a dasher, never further than SIDE_LEAD_CAP studs.
local SIDE_RETRY = 0.25
local SIDE_CLOSE_RETRY = 0.4
local SIDE_HOLD = 0.04
local SIDE_LEAD = 0.1
local SIDE_LEAD_CAP = 3

-- Close enemies have their animations listed this often, and a dash not yet answerable is kept in sight this long.
local SIDE_SCAN = 0.05
local SIDE_TRACK_LIFE = 0.5

-- An enemy holding one of these is not M1'd by a side dash answer.
local SIDE_NO_M1 = setOf({ "Counter", "AtomicCounter", "HunterCounter" })


-- Services.
local playersService = game:GetService("Players")
local runService = game:GetService("RunService")
local userInputService = game:GetService("UserInputService")
local httpService = game:GetService("HttpService")
local tweenService = game:GetService("TweenService")
local statsService = game:GetService("Stats")
local coreGui = game:GetService("CoreGui")

-- State.
local localPlayer = playersService.LocalPlayer
local connections = {}
local M1 = { nextAt = 0 }

local Settings = {
	autoBlock = false,
	markers = true,
	blockRange = 9,
	chaseRange = 15,
	blockHold = 250,
	barrageBlock = true,
	dashPredict = false,
	autoM1 = false,
	faceAttacker = true,
	lagComp = true,
	lagMax = 120,
	bgDim = 35,
	panelAlpha = 30,
	timingLog = false,
	shoveM1 = false,
	shoveDelay = 100,
	consecBlock = false,
	consecChance = 100,
	consecRange = 8,
	sideM1 = false,
	bdcM1 = false,
	bdcReach = 12,
	loopV2 = false,
	loopV2Jump = true,
	loopV2JumpHeight = 52,
	loopV2Delay = 3,
	loopV2Flick = 1,
	loopV2Smooth = 600,
	closeMode = true,
	closeRange = 15,
	closeDelay = 0,
	farMode = false,
	farRange = 40,
	farDelay = 0,
	whitelistFriends = false,
	whitelist = "",
	keyMenu = "RightShift",
	keyAutoBlock = "None",
	keySideM1 = "None",
	keyBdcM1 = "None",
}

-- What a reset goes back to, and the range of every number.
local DEFAULTS = {}
for key, value in pairs(Settings) do
	DEFAULTS[key] = value
end

local RANGES = {
	blockRange = { 5, 20 },
	chaseRange = { 9, 30 },
	blockHold = { 100, 500 },
	shoveDelay = { 50, 400 },
	lagMax = { 0, 200 },
	bgDim = { 0, 100 },
	panelAlpha = { 0, 100 },
	consecChance = { 0, 100 },
	consecRange = { 4, 20 },
	bdcReach = { 4, 30 },
	loopV2JumpHeight = { 10, 100 },
	loopV2Delay = { 0, 10 },
	loopV2Flick = { 0, 10 },
	loopV2Smooth = { 1, 1000 },
	closeRange = { 3, 40 },
	closeDelay = { 0, 300 },
	farRange = { 10, 60 },
	farDelay = { 0, 300 },
}


---Keep a connection so detach can let go of it.
---@param signal RBXScriptSignal
---@param callback function
---@return RBXScriptConnection
local function connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(connections, connection)
	return connection
end

-- Config.

local Config = { lastText = nil, queued = false, loaded = false, closed = false, keys = {} }

-- Only real enum items. Indexing Enum.KeyCode also succeeds for methods such as GetEnumItems.
for _, item in ipairs(Enum.KeyCode:GetEnumItems()) do
	Config.keys[item.Name] = item
end

---Read one config file. data is nil unless the text is JSON holding at least one known setting.
---@param path string
---@return table? data, string? text, boolean exists
function Config.read(path)
	if not isfile(path) then
		return nil, nil, false
	end

	local readOk, text = pcall(readfile, path)
	if not readOk or type(text) ~= "string" then
		return nil, nil, true
	end

	local ok, data = pcall(httpService.JSONDecode, httpService, text)
	if ok and type(data) == "table" then
		for key in pairs(DEFAULTS) do
			if data[key] ~= nil then
				return data, text, true
			end
		end
	end

	return nil, text, true
end

---Write and read back, raising when the two differ.
---@param path string
---@param text string
function Config.put(path, text)
	writefile(path, text)
	if readfile(path) ~= text then
		error(path .. " did not read back")
	end
end

---Replace a config while a verified good copy stays on disk at every step.
---@param path string
---@param text string
---@return boolean ok, string? message
local function writeSafe(path, text)
	return pcall(function()
		local temp = path .. ".tmp"

		-- The last good copy goes to .bak before the temp file, which may be that copy, is overwritten.
		local data, good = Config.read(path)
		if not data then
			data, good = Config.read(temp)
		end

		if data then
			Config.put(path .. ".bak", good)
		end

		Config.put(temp, text)

		local ok, message = pcall(Config.put, path, text)
		if not ok then
			if data then
				pcall(Config.put, path, good)
			end

			error(message, 0)
		end

		if delfile and isfile(temp) then
			pcall(delfile, temp)
		end
	end)
end

---Whether a key setting names a real key, or None.
---@param name any
---@return boolean
local function validKey(name)
	return name == "None" or (type(name) == "string" and Config.keys[name] ~= nil)
end

---Load the saved settings over the defaults: the file, else the temp copy, else the backup. A value of the wrong
---type, outside its range or not a valid option keeps its default and is reported.
function Config.load()
	if not (isfile and readfile) then
		return
	end

	local data
	local damaged = {}
	for _, suffix in ipairs({ "", ".tmp", ".bak" }) do
		local path = CONFIG_FILE .. suffix
		local decoded, text, exists = Config.read(path)
		if decoded then
			data = decoded
			if suffix ~= "" then
				warn("[owera] config recovered from " .. path)
			end

			break
		elseif exists then
			table.insert(damaged, { path = path, text = text })
		end
	end

	if not data then
		-- Nothing usable. Saving stays off unless every damaged file could be set aside first.
		local preserved = true
		for _, file in ipairs(damaged) do
			local ok = file.text ~= nil and writefile ~= nil and pcall(Config.put, file.path .. ".corrupt", file.text)
			preserved = preserved and ok
		end

		Config.loaded = preserved
		if #damaged > 0 then
			warn("[owera] config unreadable, using defaults. " .. (preserved and "Originals kept as .corrupt" or "Saving is off for this session"))
		end

		return
	end

	for key, default in pairs(DEFAULTS) do
		local value = data[key]
		local range = RANGES[key]
		local valid = type(value) == type(default)
		if valid and type(value) == "number" then
			-- value == value rejects NaN; the range rejects infinities.
			valid = value == value and (not range or (value >= range[1] and value <= range[2]))
		elseif valid and string.sub(key, 1, 3) == "key" then
			valid = validKey(value)
		end

		if valid then
			Settings[key] = value
		elseif value ~= nil then
			warn("[owera] config: invalid " .. key .. ", using the default")
		end
	end

	Settings.whitelist = (string.gsub(Settings.whitelist, "[^%d,]", ""))

	-- One key does one thing, the same rule the keybind buttons enforce.
	local used = {}
	for _, key in ipairs({ "keyMenu", "keyAutoBlock", "keySideM1", "keyBdcM1" }) do
		local name = Settings[key]
		if name ~= "None" then
			if used[name] then
				Settings[key] = DEFAULTS[key]
				warn("[owera] config: " .. key .. " repeats another key, using the default")
			else
				used[name] = true
			end
		end
	end

	Config.loaded = true
end

---Write the settings, only when they changed. Nothing is written before a load or after detach.
function Config.save()
	if not (writefile and readfile and isfile) or not Config.loaded or Config.closed then
		return
	end

	local ok, message = pcall(function()
		if isfolder and makefolder and not isfolder(CONFIG_FOLDER) then
			makefolder(CONFIG_FOLDER)
		end

		local text = httpService:JSONEncode(Settings)
		if text ~= Config.lastText then
			local written, reason = writeSafe(CONFIG_FILE, text)
			if not written then
				error(reason, 0)
			end

			Config.lastText = text
		end
	end)

	if not ok then
		warn("[owera] config not saved: " .. tostring(message))
	end
end

---Save a moment from now, so a dragged slider writes once.
function Config.queueSave()
	if Config.queued then
		return
	end

	Config.queued = true
	task.delay(1, function()
		Config.queued = false
		Config.save()
	end)
end

-- Input.

local PRESS = { Goal = "KeyPress", Key = BLOCK_KEY }
local RELEASE = { Goal = "KeyRelease", Key = BLOCK_KEY }

---The remote the game listens to, on our own character.
---@return RemoteEvent?
local function getCommunicate()
	local character = localPlayer.Character
	return character and character:FindFirstChild("Communicate")
end

---Fire the remote.
---@param payload table
---@return boolean
local function send(payload)
	local communicate = getCommunicate()
	if not communicate then
		return false
	end

	communicate:FireServer(payload)
	return true
end

---Where we stand, or nil while there is no character.
---@return Vector3?
local function getSelf()
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root.Position
end

local DOWN_STATES = {
	[Enum.HumanoidStateType.Ragdoll] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.Physics] = true,
	[Enum.HumanoidStateType.Dead] = true,
}

---Whether we are knocked down or dead, and so cannot act.
---@return boolean
local function selfDown()
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end

	local ok, state = pcall(humanoid.GetState, humanoid)
	return ok and DOWN_STATES[state] == true
end

-- Block: every owner holds on its own, and the key stays down until the last owner is done.
local Block = { holding = false, holds = {}, floors = {}, pausedUntil = 0 }

---Press or let go of block to match the holds.
---@param now number
function Block.update(now)
	local latest = 0
	for owner, deadline in pairs(Block.holds) do
		if deadline <= now then
			Block.holds[owner] = nil
			Block.floors[owner] = nil
		elseif deadline > latest then
			latest = deadline
		end
	end

	if latest > 0 then
		if not Block.holding and now >= Block.pausedUntil and send(PRESS) then
			Block.holding = true
		end

		return
	end

	if Block.holding then
		Block.holding = false
		send(RELEASE)
	end
end

---Hold block for this owner from now. The floor is the least time it stays up.
---@param owner table
---@param seconds number
---@param now number
---@param floor number?
function Block.hold(owner, seconds, now, floor)
	Block.holds[owner] = now + seconds
	Block.floors[owner] = floor and now + floor or nil
	Block.pausedUntil = 0
	Block.update(now)
end

---Renew a hold that is renewed every frame.
---@param owner table
---@param seconds number
---@param now number
function Block.keep(owner, seconds, now)
	Block.holds[owner] = now + seconds
	Block.update(now)
end

---Drop one owner's hold. Inside its floor it is only shortened to it; force ends it on the spot.
---@param owner table
---@param now number
---@param force boolean?
function Block.cut(owner, now, force)
	if Block.holds[owner] == nil then
		return
	end

	local floor = Block.floors[owner]
	if not force and floor and now < floor then
		Block.holds[owner] = floor
	else
		Block.holds[owner] = nil
		Block.floors[owner] = nil
	end

	Block.update(now)
end

---Let go of everything.
function Block.reset()
	table.clear(Block.holds)
	table.clear(Block.floors)
	Block.pausedUntil = 0
	if Block.holding then
		Block.holding = false
		send(RELEASE)
	end
end

---Click. Block, if down, is let go of in the same call and comes back after M1_RESUME when it is still wanted.
---@param hold number
---@return boolean
local function sendM1(hold)
	local now = os.clock()
	if now < M1.nextAt or not getCommunicate() or selfDown() then
		return false
	end

	M1.nextAt = now + math.max(M1_GAP, hold + 0.02)
	M1.sentAt = now
	if Block.holding then
		Block.holding = false
		Block.pausedUntil = now + M1_RESUME
		send(RELEASE)
	end

	send({ Goal = "LeftClick", Mobile = true })
	task.delay(hold, function()
		send({ Goal = "LeftClickRelease", Mobile = true })
	end)

	return true
end

-- Auto Block.

local AutoBlock = { barrages = {}, afters = {} }
local Enemies = { byModel = {} }

---Whether a model has a child whose name is in the set.
---@param model Instance
---@param set table
---@return boolean
local function hasChild(model, set)
	for _, child in ipairs(model:GetChildren()) do
		if set[child.Name] then
			return true
		end
	end

	return false
end

---Whether an enemy is coming at us: moving toward us, or looking our way.
---@param root BasePart
---@param myPos Vector3
---@return boolean
local function movingToward(root, myPos)
	local toMe = myPos - root.Position
	if toMe.Magnitude < 0.01 then
		return true
	end

	local direction = toMe.Unit
	local velocity = root.AssemblyLinearVelocity
	if velocity.Magnitude >= 0.5 and velocity.Unit:Dot(direction) > 0.1 then
		return true
	end

	return root.CFrame.LookVector:Dot(direction) > 0.15
end

---Whether we can answer this enemy at all right now: neither of us is in a state that makes it pointless.
---@param record table
---@return boolean
local function answerable(record)
	local character = localPlayer.Character
	if not character or selfDown() or hasChild(character, IGNORE_LOCAL) then
		return false
	end

	return record.root.Parent ~= nil and record.humanoid.Health > 0 and not hasChild(record.model, IGNORE_ENEMY)
end

---Whether an M1 can land on this enemy.
---@param record table
---@return boolean
local function canM1(record)
	local character = localPlayer.Character
	if character and character:FindFirstChild("CanBringUp") then
		return false
	end

	return not hasChild(record.model, IGNORE_M1)
end

-- Ping compensation: an enemy's swing lands about half a round trip after we see it, so ranges are judged where the
-- enemy will be then, and block is held that much longer.
local Lag = { at = -1, value = 0, ping = 0 }

---Half the round trip in seconds, read again every half second.
---@param now number
---@return number
function Lag.read(now)
	if now - Lag.at >= 0.5 then
		Lag.at = now
		local ok, value = pcall(function()
			return statsService.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		Lag.ping = ok and type(value) == "number" and value or 0
		Lag.value = ok and type(value) == "number" and math.clamp(value / 2000, 0, Settings.lagMax / 1000) or 0
	end

	return Lag.value
end

---The same, or nothing while ping compensation is off.
---@param now number
---@return number
function Lag.lead(now)
	return Settings.lagComp and Lag.read(now) or 0
end

---How far an enemy is from us by the time its hit lands: the distance now, less what it closes while the hit travels.
---@param root BasePart
---@param myPos Vector3
---@param now number
---@return number
function Lag.reach(root, myPos, now)
	local offset = myPos - root.Position
	local distance = offset.Magnitude
	local lead = Lag.lead(now)
	if lead <= 0 or distance < 0.01 then
		return distance
	end

	local closing = math.clamp(root.AssemblyLinearVelocity:Dot(offset.Unit), 0, 40)
	return math.max(distance - closing * lead, 0)
end

-- Turning to face the enemy while block is up, since block only covers the front.
local Face = { target = nil, untilAt = 0, restore = false, lead = 0, was = true }

---@return Humanoid?
local function selfHumanoid()
	local character = localPlayer.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

---Face an enemy for this long. The character stops turning by itself meanwhile. With a lead we face where a moving
---enemy will be that many seconds from now.
---@param root BasePart?
---@param seconds number
---@param now number
---@param lead number?
function Face.start(root, seconds, now, lead)
	if not Settings.faceAttacker or not root then
		return
	end

	Face.target = root
	Face.lead = lead or 0
	Face.untilAt = math.max(Face.untilAt, now + seconds)
	if not Face.restore then
		local humanoid = selfHumanoid()
		if humanoid then
			Face.restore = true
			Face.was = humanoid.AutoRotate
			humanoid.AutoRotate = false
		end
	end
end

---Stop facing and let the character turn by itself again.
function Face.stop()
	Face.target = nil
	Face.lead = 0
	Face.untilAt = 0
	if Face.restore then
		Face.restore = false
		local humanoid = selfHumanoid()
		if humanoid and humanoid.Health > 0 then
			humanoid.AutoRotate = Face.was
		end
	end
end

---Turn toward the enemy this frame.
---@param now number
function Face.step(now)
	local target = Face.target
	if not target then
		return
	end

	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if now >= Face.untilAt or not root or not target.Parent then
		Face.stop()
		return
	end

	local position = target.Position
	if Face.lead > 0 then
		local ahead = target.AssemblyLinearVelocity * FLAT * Face.lead
		if ahead.Magnitude > SIDE_LEAD_CAP then
			ahead = ahead.Unit * SIDE_LEAD_CAP
		end

		position += ahead
	end

	local aim = Vector3.new(position.X, root.Position.Y, position.Z)
	if (aim - root.Position).Magnitude > 0.1 then
		root.CFrame = CFrame.new(root.Position, aim)
	end
end

-- One way an M1 goes out at an enemy. Interrupt M1, the M1 after a block, a shove, a side dash and a backdash cancel all
-- come through here, so none of them can answer the same enemy twice, and each is turned down the same way.
local Answer = {}

---Send an M1 at an enemy, turning toward it first. Returns whether it went out, and whether it is worth trying again
---on the next frame: only the gap after an earlier M1 is.
---@param record table
---@param hold number
---@param lead number? Seconds to turn ahead of a moving enemy.
---@param gate function? What decides whether an M1 may land on it; canM1 by default.
---@return boolean sent, boolean retry
function Answer.m1(record, hold, lead, gate)
	if isrbxactive and not isrbxactive() then
		return false, false
	end

	local now = os.clock()
	if record.answeredAt and now - record.answeredAt < ANSWER_COOLDOWN then
		return false, false
	end

	if not record.alive or not (gate or canM1)(record) then
		return false, false
	end

	Face.start(record.root, FACE_FOR, now, lead)
	if lead then
		Face.step(now)
	end

	if not sendM1(hold) then
		return false, M1.nextAt > now
	end

	record.answeredAt = now
	AutoBlock.afters[record] = nil
	return true, false
end

---Block for a set time, facing the enemy.
---@param record table
---@param seconds number
---@param now number
local function pulse(record, seconds, now)
	record.pulseOwner = record.pulseOwner or {}
	Block.hold(record.pulseOwner, seconds, now, seconds)
	Face.start(record.root, seconds, now)
end

---Plan an M1 for after a block. It is only ever planned, and only ever sent, while M1 after block is on.
---@param record table
---@param at number
local function queueAfter(record, at)
	if Settings.autoM1 and not AutoBlock.afters[record] then
		AutoBlock.afters[record] = { at = at, expiresAt = at + AFTER_WINDOW }
	end
end

---Send the M1s that follow a block.
---@param now number
local function stepAfters(now)
	for record, item in pairs(AutoBlock.afters) do
		if not record.alive or now >= item.expiresAt or not Settings.autoBlock or not Settings.autoM1 then
			AutoBlock.afters[record] = nil
		elseif now >= item.at then
			local sent, retry = Answer.m1(record, M1_HOLD)
			if sent or not retry then
				AutoBlock.afters[record] = nil
			end
		end
	end
end

-- Shove M1 and Consecutive Block.

---Cosine of the angle between the way an enemy faces and the way to us, flat on the ground.
---@param enemyRoot BasePart
---@param myPos Vector3
---@return number
local function aimDot(enemyRoot, myPos)
	local toMe = myPos - enemyRoot.Position
	local flat = Vector3.new(toMe.X, 0, toMe.Z)
	local look = enemyRoot.CFrame.LookVector
	local lookFlat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 or lookFlat.Magnitude < 0.01 then
		return 1
	end

	return math.clamp(lookFlat.Unit:Dot(flat.Unit), -1, 1)
end

---Whether an enemy at this distance is aimed at us: the cone widens with how much of the view our body fills.
---@param enemyRoot BasePart
---@param myPos Vector3
---@param distance number
---@return boolean
local function isAimedAt(enemyRoot, myPos, distance)
	if distance <= CLOSE_ANY then
		return true
	end

	local limit = math.min(AIM_ANGLE + math.atan(HITBOX_HALF / distance), AIM_MAX)
	return math.acos(aimDot(enemyRoot, myPos)) <= limit
end

local Moves = {}
local Shove = { list = {} }
local Consec = { list = {} }

---Send the M1 for a shove. sendM1 lets go of block in the same call, so the click goes out even while we are blocking.
---@param record table
---@return boolean done False when only the M1 gap turned it down, so it is worth another try.
local function answerShove(record)
	local sent, retry = Answer.m1(record, M1_HOLD)
	return sent or not retry
end

---A shove has just begun inside the range and aimed at us: M1 when the delay is up.
---@param record table
---@param track AnimationTrack
---@param myPos Vector3
---@param now number
local function startShove(record, track, myPos, now)
	if record.shoveAt and now - record.shoveAt < SHOVE_COOLDOWN then
		return
	end

	local distance = (record.root.Position - myPos).Magnitude
	if distance > MOVE_RANGE or not isAimedAt(record.root, myPos, distance) then
		return
	end

	record.shoveAt = now
	local delay = math.clamp(Settings.shoveDelay, 50, 400)
	local dueAt = now + delay / 1000
	table.insert(Shove.list, { record = record, track = track, dueAt = dueAt, expiresAt = dueAt + SHOVE_RETRY })
end

---Send the shove answers whose delay is up. One that a click just turned down tries again for a moment; one
---whose shove stopped playing, or whose enemy left, is dropped.
---@param now number
local function processShove(now)
	for index = #Shove.list, 1, -1 do
		local item = Shove.list[index]
		local record = item.record
		local gone = now > item.expiresAt or not record.alive or not answerable(record) or not item.track.IsPlaying
		if gone or not Settings.shoveM1 then
			table.remove(Shove.list, index)
		elseif now >= item.dueAt and answerShove(record) then
			table.remove(Shove.list, index)
		end
	end
end

---One set of consecutive punches: block goes up the frame the set is inside the range and aimed at us, stays up
---while the punches last and lets go the moment the animation stops, so the next M1 is free at once.
---@param entry table
---@param now number
---@param myPos Vector3
---@return boolean done
local function stepConsec(entry, now, myPos)
	local record, track = entry.record, entry.track
	if entry.over or not record.alive or not Settings.consecBlock or not answerable(record) then
		return true
	end

	-- The animation stopped or began again: the punches are over.
	local position = track.TimePosition
	if not track.IsPlaying or position + 0.03 < entry.lastPos then
		return true
	end

	entry.lastPos = position

	local distance = (record.root.Position - myPos).Magnitude
	if entry.holding then
		if distance > Settings.consecRange + CONSEC_LEAVE then
			return true
		end

		Block.keep(entry, CONSEC_RENEW, now)
		Face.start(record.root, CONSEC_RENEW, now)
		return false
	end

	if distance > Settings.consecRange or not isAimedAt(record.root, myPos, distance) then
		return false
	end

	entry.holding = true
	Block.hold(entry, CONSEC_RENEW, now)
	Face.start(record.root, CONSEC_RENEW, now)
	return false
end

---A set of consecutive punches has begun: roll the block chance once for the whole set, and judge it on the spot
---so block is up on the frame it is seen. The end of the set is listened for, so block goes down on the very event
---that ends it and not on the next frame.
---@param record table
---@param track AnimationTrack
---@param myPos Vector3
---@param now number
local function startConsec(record, track, myPos, now)
	if math.random(100) > math.clamp(Settings.consecChance, 0, 100) then
		return
	end

	local entry = { record = record, track = track, lastPos = track.TimePosition, holding = false, over = false }
	if stepConsec(entry, now, myPos) then
		Block.cut(entry, now, true)
		return
	end

	table.insert(Consec.list, entry)
	pcall(function()
		track.Stopped:Once(function()
			entry.over = true
			Block.cut(entry, os.clock(), true)
		end)
	end)
end

---One frame of both moves.
---@param now number
---@param myPos Vector3?
function Moves.step(now, myPos)
	local punches = Consec.list
	for index = #punches, 1, -1 do
		local entry = punches[index]
		if not myPos or stepConsec(entry, now, myPos) then
			table.remove(punches, index)
			Block.cut(entry, now, true)
		end
	end

	if Settings.shoveM1 and myPos then
		processShove(now)
	elseif #Shove.list > 0 then
		table.clear(Shove.list)
	end
end

---An animation of an enemy has started: begin the move it is, when that move is switched on.
---@param record table
---@param track AnimationTrack
---@param id number
---@return boolean ownsIt True when Consecutive Block took the move, so no timed hold may follow.
function Moves.onTrack(record, track, id)
	local isShove = Settings.shoveM1 and SHOVE_IDS[id] == true
	local isConsec = Settings.consecBlock and CONSEC_IDS[id] == true
	if not isShove and not isConsec then
		return false
	end

	local myPos = getSelf()
	if myPos and answerable(record) then
		local now = os.clock()
		if isShove then
			startShove(record, track, myPos, now)
		end

		if isConsec then
			startConsec(record, track, myPos, now)
		end
	end

	return isConsec
end

---Let go of everything these moves hold, and forget what they were about to do.
function Moves.reset()
	local now = os.clock()
	for _, entry in ipairs(Consec.list) do
		entry.over = true
		Block.cut(entry, now, true)
	end

	table.clear(Consec.list)
	table.clear(Shove.list)
end

---A barrage: block is held through it.
---@param record table
---@param now number
local function startBarrage(record, now)
	if AutoBlock.barrages[record] then
		return
	end

	local entry = { startedAt = now, owner = {} }
	AutoBlock.barrages[record] = entry
	Block.hold(entry.owner, RENEW, now)
	Face.start(record.root, RENEW, now)
end

---Let go of a barrage, and answer it with an M1 when asked.
---@param record table
---@param entry table
---@param now number
---@param answer boolean
local function endBarrage(record, entry, now, answer)
	Block.cut(entry.owner, now, true)
	AutoBlock.barrages[record] = nil

	if answer and record.alive then
		Answer.m1(record, M1_HOLD)
	end
end

---Keep block up through each barrage. It ends when the enemy's move cannot be blocked, when they are far, or once
---their slow is gone.
---@param now number
---@param myPos Vector3?
local function stepBarrages(now, myPos)
	for record, entry in pairs(AutoBlock.barrages) do
		local distance = myPos and record.alive and (record.root.Position - myPos).Magnitude or math.huge
		local over = not Settings.autoBlock
			or not Settings.barrageBlock
			or not record.alive
			or record.model:FindFirstChild("NoBlock") ~= nil
			or distance >= BARRAGE_RANGE + BARRAGE_LEAVE
			or now - entry.startedAt > BARRAGE_CAP

		if over then
			endBarrage(record, entry, now, Settings.autoBlock and Settings.autoM1 and distance <= Settings.blockRange)
		elseif now - entry.startedAt >= BARRAGE_GRACE and not record.model:FindFirstChild("Slowed") then
			endBarrage(record, entry, now, false)
		else
			Block.keep(entry.owner, RENEW, now)
			Face.start(record.root, RENEW, now)
		end
	end
end

---Whether an enemy is playing one of the two side dash animations.
---@param record table
---@return boolean
local function playingSideDash(record)
	for _, track in ipairs(record.humanoid:GetPlayingAnimationTracks()) do
		local id = tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
		if id and SIDE_IDS[id] then
			return true
		end
	end

	return false
end

-- Side dash M1.

-- Timing log: for each side dash answered, when it was seen, how old it was, when the M1 went out and when it landed.
local Timing = { active = {}, lines = {} }

---Start a trace for a side dash that is about to be answered.
---@param record table
---@param now number
---@param age number?
---@param track AnimationTrack?
---@param zone string
---@param distance number
function Timing.begin(record, now, age, track, zone, distance)
	if not Settings.timingLog then
		return
	end

	local via = track and "animation" or (age == 0 and "marker" or "movement")
	record.trace = {
		seenAt = (track and record.sideTracks[track]) or now,
		startAt = now,
		via = via,
		age = age,
		zone = zone,
		distance = distance,
	}
end

---The M1 for a traced dash has gone out.
---@param record table
---@param now number
function Timing.sent(record, now)
	local trace = record.trace
	if not trace or trace.sentAt then
		return
	end

	trace.sentAt = now
	trace.health = record.humanoid.Health
	table.insert(Timing.active, record)
end

---Print a finished trace.
---@param record table
---@param landed number? Seconds from the send to the hit, nil when it never showed.
local function printTrace(record, landed)
	local trace = record.trace
	record.trace = nil
	Lag.read(os.clock())
	local ping = Lag.ping
	local line = string.format(
		"%s  %s/%s  d%.1f  age %s | decide %.0fms | send %.0fms | hit %s | ping %.0fms",
		os.date("%H:%M:%S"),
		trace.zone,
		trace.via,
		trace.distance,
		trace.age and string.format("%.0fms", trace.age * 1000) or "n/a",
		(trace.startAt - trace.seenAt) * 1000,
		(trace.sentAt - trace.startAt) * 1000,
		landed and string.format("%.0fms", landed * 1000) or "none",
		ping
	)
	table.insert(Timing.lines, line)
	if #Timing.lines > 300 then
		table.remove(Timing.lines, 1)
	end

	print("[Owera timing] " .. line)
	if Timing.onChange then
		Timing.onChange()
	end
end

---Watch the traced enemies for the hit: their health dropping or a ragdoll showing.
---@param now number
function Timing.step(now)
	for index = #Timing.active, 1, -1 do
		local record = Timing.active[index]
		local trace = record.trace
		if not trace then
			table.remove(Timing.active, index)
		elseif not record.alive or record.humanoid.Health < trace.health or record.model:FindFirstChild("Ragdoll") then
			table.remove(Timing.active, index)
			printTrace(record, now - trace.sentAt)
		elseif now - trace.sentAt > 1 then
			table.remove(Timing.active, index)
			printTrace(record, nil)
		end
	end
end

local SideDash = { pending = {} }

---The id of an animation track, or nil.
---@param track AnimationTrack
---@return number?
local function animationId(track)
	return tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
end

---The delay and zone a distance falls in: close mode wins where both reach.
---@param distance number
---@return number?, string?
local function pickZone(distance)
	if Settings.closeMode and distance <= Settings.closeRange then
		return Settings.closeDelay / 1000, "close"
	end

	if Settings.farMode and distance <= Settings.farRange then
		return Settings.farDelay / 1000, "far"
	end

	return nil, nil
end

---How far an enemy is from us, or a moment into its dash: the nearer of the two, so a dash that starts just outside
---a range and ends inside it is still answered.
---@param root BasePart
---@param myPos Vector3
---@return number
local function dashDistance(root, myPos)
	local distance = (root.Position - myPos).Magnitude
	local velocity = root.AssemblyLinearVelocity
	if not velocity then
		return distance
	end

	return math.min(distance, (root.Position + velocity * FLAT * (SIDE_LOOKAHEAD + Lag.lead(os.clock())) - myPos).Magnitude)
end

---Whether an M1 may go out at this enemy: only a counter is worth sparing, a dash has no other reason to be left alone.
---@param record table
---@return boolean
local function canSideM1(record)
	local character = localPlayer.Character
	if character and character:FindFirstChild("CanBringUp") then
		return false
	end

	return not hasChild(record.model, SIDE_NO_M1)
end

---Whether a dash is already carrying the enemy away from us, so it is not coming at us.
---@param record table
---@param myPos Vector3
---@return boolean
local function movingAway(record, myPos)
	local velocity = record.root.AssemblyLinearVelocity
	if not velocity then
		return false
	end

	local flat = velocity * FLAT
	if flat.Magnitude < SIDE_BURST_SPEED - 4 then
		return false
	end

	local offset = (myPos - record.root.Position) * FLAT
	if offset.Magnitude < 0.1 then
		return false
	end

	return flat:Dot(offset.Unit) < -SIDE_AWAY_SPEED
end

---Turn to the dasher, ahead of where it is going, and click on the same frame. sendM1 lets go of block in the same
---call, so the click goes out through a block.
---@param record table
---@return boolean done False when only the M1 gap turned it down, so it is worth another try.
local function answerSide(record)
	if not Settings.sideM1 or not record.alive or not answerable(record) then
		return true
	end

	local sent, retry = Answer.m1(record, SIDE_HOLD, SIDE_LEAD, canSideM1)
	if sent then
		Timing.sent(record, os.clock())
	end

	return sent or not retry
end

---A side dash has just begun. Answered on this very frame, or when its delay is up. Returns whether the dash is
---dealt with: answered, queued, already answered by another source, or too old to be answered.
---@param record table
---@param myPos Vector3
---@param now number
---@param age number? How far into its animation the dash was when seen.
---@param track AnimationTrack? The animation it was seen by: the answer is dropped once it stops.
---@return boolean
local function startSide(record, myPos, now, age, track)
	if record.sideAt and now - record.sideAt < SIDE_COOLDOWN then
		return true
	end

	if isrbxactive and not isrbxactive() then
		return false
	end

	local delay, zone = pickZone(dashDistance(record.root, myPos))
	if not zone then
		return false
	end

	-- Close up the window is wider, and the dash is taken from any side, aimed or not.
	if age and age > (zone == "close" and SIDE_CLOSE_WINDOW or SIDE_START_WINDOW) then
		return true
	end

	if zone == "far" and (aimDot(record.root, myPos) < SIDE_AIM_DOT or movingAway(record, myPos)) then
		return false
	end

	if not answerable(record) then
		return false
	end

	record.sideAt = now
	Timing.begin(record, now, age, track, zone, (record.root.Position - myPos).Magnitude)
	if delay <= 0 then
		if not answerSide(record) then
			-- The gap after an earlier M1 turned it down: try again every frame while the dash is young.
			table.insert(SideDash.pending, { record = record, track = track, dueAt = now, expiresAt = now + (zone == "close" and SIDE_CLOSE_RETRY or SIDE_RETRY) })
		end

		return true
	end

	table.insert(SideDash.pending, { record = record, track = track, dueAt = now + delay, expiresAt = now + delay + SIDE_RETRY })
	return true
end

---Send the answers whose delay is up, and drop the ones that took too long, whose dash is over, or that no longer
---make sense. An answer the M1 gap turned down stays until its window ends and goes out the frame the gap clears.
---@param now number
local function stepPending(now)
	local pending = SideDash.pending
	for index = #pending, 1, -1 do
		local item = pending[index]
		if now > item.expiresAt or not item.record.alive or not Settings.sideM1 or (item.track and not item.track.IsPlaying) then
			table.remove(pending, index)
		elseif now >= item.dueAt and answerSide(item.record) then
			table.remove(pending, index)
		end
	end
end

---An enemy played an animation: a side dash is answered the moment it is seen, and kept in sight until it is.
---@param record table
---@param track AnimationTrack
---@param id number
function SideDash.onTrack(record, track, id)
	if not Settings.sideM1 or not SIDE_IDS[id] or record.sideDone[track] then
		return
	end

	local myPos = getSelf()
	if not myPos then
		return
	end

	-- Not in range yet or not answerable yet: step looks again every frame while the dash is young.
	if startSide(record, myPos, os.clock(), track.TimePosition, track) then
		record.sideDone[track] = true
	else
		record.sideTracks[track] = os.clock()
	end
end

---A marker appeared in an enemy's character. SideDash is a side dash by name; the other dash markers are one when
---a side dash animation is playing, and otherwise make the movement check keener for a moment.
---@param record table
---@param instance Instance
function SideDash.onMarker(record, instance)
	if not Settings.sideM1 or not record.ready or not record.alive then
		return
	end

	local name = instance.Name
	if not DASH_FLAGS[name] then
		return
	end

	local myPos = getSelf()
	if not myPos then
		return
	end

	local now = os.clock()
	if name == "SideDash" or playingSideDash(record) then
		startSide(record, myPos, now, 0)
	else
		record.dashMarkAt = now
	end
end

---Whether the enemy's speed across the ground has just leapt sideways: a side dash, whatever its animation.
---@param record table
---@param myPos Vector3
---@param now number
---@return boolean
local function burstSideways(record, myPos, now)
	local root, humanoid = record.root, record.humanoid

	-- Samples closer together than this (very high frame rates) would blur the history.
	if record.motionFrame and now - record.motionFrame < 0.004 then
		return false
	end

	record.motionFrame = now

	-- A hit's knockback is speed too; it is not a dash.
	if record.lastHealth and humanoid.Health < record.lastHealth then
		record.hurtAt = now
	end

	record.lastHealth = humanoid.Health

	-- The velocity the physics reports, or the one measured between frames when it reports none.
	local velocity = root.AssemblyLinearVelocity * FLAT
	if velocity.Magnitude < 1 and record.motionPos and now > record.motionAt then
		velocity = (root.Position - record.motionPos) * FLAT / (now - record.motionAt)
	end

	record.motionPos, record.motionAt = root.Position, now

	local previous = record.planar or velocity
	local older = record.planarOlder or previous
	record.planarOlder, record.planar = previous, velocity

	local close = (root.Position - myPos).Magnitude <= (Settings.closeMode and Settings.closeRange or 0) + SIDE_CLOSE_SLACK
	local keen = record.dashMarkAt and now - record.dashMarkAt < SIDE_MARK_KEEN
	local speed = keen and SIDE_KEEN_SPEED or (close and SIDE_CLOSE_SPEED or SIDE_BURST_SPEED)
	local leap = keen and SIDE_KEEN_JUMP or (close and SIDE_CLOSE_JUMP or SIDE_BURST_JUMP)
	if velocity.Magnitude < speed or now - (record.hurtAt or 0) <= SIDE_HURT_QUIET then
		return false
	end

	if math.max((velocity - previous).Magnitude, (velocity - older).Magnitude) < leap then
		return false
	end

	local state = humanoid:GetState()
	if state == Enum.HumanoidStateType.Ragdoll or state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.PlatformStanding then
		return false
	end

	-- Being launched, frozen or ragdolled is speed, not a dash.
	if root.Parent and (record.model:FindFirstChild("Ragdoll") or hasChild(record.model, IGNORE_ENEMY)) then
		return false
	end

	local look = root.CFrame.LookVector * FLAT
	local along = look.Magnitude >= 0.1 and look.Unit:Dot(velocity.Unit) or 0
	return math.abs(along) < SIDE_SIDEWAYS
end

---One enemy's share of a side dash frame, apart so that a bad record cannot stop the others.
---@param record table
---@param now number
---@param myPos Vector3
---@param closeRange number
---@param reach number
function SideDash.stepRecord(record, now, myPos, closeRange, reach)
	local distance = (record.root.Position - myPos).Magnitude
	if distance > reach then
		record.planar, record.planarOlder, record.motionPos = nil, nil, nil
		return
	end

	-- A dash seen by its animation but not yet answerable is tried again on every frame.
	for track, seenAt in pairs(record.sideTracks) do
		if not track.IsPlaying or now - seenAt > SIDE_TRACK_LIFE or record.sideDone[track] then
			record.sideTracks[track] = nil
		elseif startSide(record, myPos, now, track.TimePosition, track) then
			record.sideDone[track] = true
			record.sideTracks[track] = nil
		end
	end

	-- Close in, the animations are listed as well, so a dash whose event was missed still counts.
	if distance <= closeRange + SIDE_REACH_SLACK and now - (record.scanAt or 0) >= SIDE_SCAN then
		record.scanAt = now
		for _, track in ipairs(record.humanoid:GetPlayingAnimationTracks()) do
			local id = animationId(track)
			if id and SIDE_IDS[id] and not record.sideDone[track] and not record.sideTracks[track] then
				SideDash.onTrack(record, track, id)
			end
		end
	end

	if burstSideways(record, myPos, now) then
		startSide(record, myPos, now, nil)
	end
end

---One frame of side dash M1: every enemy in reach is watched for the movement of a dash, the side dash tracks seen
---so far are kept in sight until they are answered, and close enemies are checked for a track the event missed.
---@param now number
---@param myPos Vector3?
function SideDash.step(now, myPos)
	if not Settings.sideM1 then
		if #SideDash.pending > 0 then
			table.clear(SideDash.pending)
		end

		return
	end

	if not myPos then
		return
	end

	stepPending(now)

	local closeRange = Settings.closeMode and Settings.closeRange or 0
	local reach = SIDE_REACH_SLACK + math.max(closeRange, Settings.farMode and Settings.farRange or 0)
	for model, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and model ~= localPlayer.Character and record.root.Parent and record.humanoid.Health > 0 then
			Owera.guard("side dash enemy", SideDash.stepRecord, record, now, myPos, closeRange, reach)
		end
	end
end

---Forget everything a side dash was about to do.
function SideDash.reset()
	table.clear(SideDash.pending)
	for _, record in pairs(Enemies.byModel) do
		table.clear(record.sideTracks)
		record.sideAt = nil
	end
end

-- Backdash Cancel M1.

-- A backdash cancel is a move, then a back dash so quick that the other side never sees its animation, the move showing
-- late. What was seen (animations) and what must have happened (a burst of speed backward) are kept apart, and a cancel
-- is only called when the two agree, in either order:
--   * the move was seen, and a back dash followed inside WINDOW of its start while it still played (or had just been cut);
--   * a back dash happened with no back dash animation to be seen, and a move showed up inside LATE of it.
-- A move with no back dash, and a back dash seen on its own, are never cancels: a back dash whose animation is seen
-- before a move is an ordinary back dash and the move after it is just a move.
-- The M1 then goes out when the enemy will be inside Reach where our M1 lands, not where it is now.
local BACK_IDS = { [10491993682] = true }
local Bdc = {
	active = {},
	memory = shared.OweraBdc or {},
	ownHurtAt = 0,
	ownHealth = nil,
	speed = 60,
	WINDOW = 0.4, -- how long after a move began a back dash is still its cancel
	LATE = 0.35, -- how long after a hidden back dash a move is still the one it cancelled
	SLACK = 0.12, -- how close a seen back dash animation has to start to a burst to be that burst's dash
	CUT = 0.15, -- how long after a move was cut short a back dash still cancels it
	TRACK = 25, -- how far off a cancel is looked for
	LENGTH = 0.45, -- a back dash's length, when it is seen by its movement
	STARTUP = 0.05, -- the M1's own startup
	LEAD_CAP = 0.4, -- the most the prediction looks ahead
	RETRY = 0.1, -- how long past the dash an M1 the gap turned down is still tried
	COOLDOWN = 0.5, -- the same enemy is answered once per cancel
	REACTION = 0.3, -- an animation this soon after our own M1 or the enemy's hurt is a reaction, not a move
	MIN_SPEED = 33, -- the speed across the ground a back dash starts with
	MIN_JUMP = 18, -- and how far that speed has to have leapt within a frame or two
	BACKWARD = -0.6, -- along the enemy's facing: a back dash goes against it
	HURT_QUIET = 0.5, -- knockback is speed too: nothing is a dash this soon after a hit
	SETTLE = 0.55, -- how long after the M1 it is judged a hit or a whiff
}
shared.OweraBdc = Bdc.memory

---Half the round trip in seconds, read again every half second.
---@param now number
---@return number
function Bdc.lead(now)
	return Lag.read(now)
end

---The extra look-ahead this player's cancels have taught us, zero until they have been seen.
---@param model Instance
---@return number
function Bdc.bonus(model)
	local memory = Bdc.memory[model.Name]
	return memory and memory.bonus or 0
end

---Whether the enemy is blocking, by marker or by a block animation that is showing.
---@param model Model
---@return boolean
function Bdc.blocking(model)
	if model:GetAttribute("Blocking") or model:FindFirstChild("Blocking") then
		return true
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return false
	end

	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		if string.find(string.lower(track.Name), "block", 1, true) and track.WeightCurrent > 0.1 then
			return true
		end
	end

	return false
end

---Learn from a cancel M1: a whiff leads this player further next time, hits relax it. A miss into a block or counter,
---or one while we were hit ourselves, says nothing about the lead.
---@param record table
---@param firedAt number
function Bdc.learn(record, firedAt)
	if not record.model.Parent or Bdc.blocking(record.model) or hasChild(record.model, SIDE_NO_M1) or Bdc.ownHurtAt >= firedAt then
		return
	end

	local memory = Bdc.memory[record.model.Name]
	if not memory then
		memory = { bonus = 0, hits = 0, whiffs = 0, clean = 0 }
		Bdc.memory[record.model.Name] = memory
	end

	if (record.hurtAt or 0) >= firedAt then
		memory.hits += 1
		memory.clean += 1
		if memory.clean >= 4 then
			memory.clean = 0
			memory.bonus = math.max(memory.bonus - 0.004, 0)
		end
	else
		memory.whiffs += 1
		memory.clean = 0
		memory.bonus = math.min(memory.bonus + 0.015, 0.12)
	end
end

---Whether an animation is a move of the enemy's: an action, or one of the listed moves, that is not a dash and is
---not a reaction to a hit (the enemy hurt, or our own M1 just sent).
---@param record table
---@param track AnimationTrack
---@param id number
---@param now number
---@return boolean
function Bdc.isMove(record, track, id, now)
	if BACK_IDS[id] or SIDE_IDS[id] then
		return false
	end

	local listed = SWING_IDS[id] or SHORT_IDS[id] or LONG_IDS[id]
	local action = track.Priority == Enum.AnimationPriority.Action or track.Priority == Enum.AnimationPriority.Action2
		or track.Priority == Enum.AnimationPriority.Action3 or track.Priority == Enum.AnimationPriority.Action4
	if not listed and not action then
		return false
	end

	if record.model:FindFirstChild("Ragdoll") or hasChild(record.model, IGNORE_ENEMY) then
		return false
	end

	if now - (record.hurtAt or 0) < Bdc.REACTION then
		return false
	end

	-- What the enemy does right after our own M1 lands is a reaction, unless it is a move we know.
	return listed or now - (M1.sentAt or 0) >= Bdc.REACTION
end

---A cancel is certain: look for the moment the M1 lands inside Reach, starting this frame.
---@param record table
---@param how string
---@param now number
---@param speed number? How fast the back dash was seen to go.
function Bdc.confirm(record, how, now, speed)
	if record.bdcAt and now - record.bdcAt < Bdc.COOLDOWN then
		return
	end

	record.bdcAt = now
	record.bdcDash = nil

	local myPos = getSelf()
	if not myPos or ((record.root.Position - myPos) * FLAT).Magnitude > Bdc.TRACK then
		return
	end

	local entry = { record = record, how = how, startedAt = now, speed = math.clamp(speed or Bdc.speed, 35, 90) }
	Bdc.active[record] = entry
	Bdc.advance(entry, now, myPos)
end

---One frame of a cancel in progress: the M1 goes out the first frame the enemy will be inside Reach when it lands.
---The cancel ends when the dash does, when the enemy is hurt or can no longer be answered, or once the M1 is sent.
---@param entry table
---@param now number
---@param myPos Vector3
function Bdc.advance(entry, now, myPos)
	local record = entry.record
	local humanoid, root = record.humanoid, record.root
	local elapsed = now - entry.startedAt

	local interrupted = (record.hurtAt or 0) > entry.startedAt or record.model:FindFirstChild("Ragdoll")
	if not Settings.bdcM1 or not record.alive or not root.Parent or humanoid.Health <= 0 or interrupted or elapsed > Bdc.LENGTH + Bdc.RETRY then
		Bdc.active[record] = nil
		return
	end

	if not answerable(record) or not canM1(record) or not canSideM1(record) then
		return
	end

	local character = localPlayer.Character
	local myRoot = character and character:FindFirstChild("HumanoidRootPart")
	if not myRoot then
		return
	end

	-- The way and the speed the enemy is going: measured when the physics reports a real dash, otherwise the look of it.
	local look = root.CFrame.LookVector * FLAT
	local measured = root.AssemblyLinearVelocity * FLAT
	local direction = look.Magnitude > 0.1 and -look.Unit or Vector3.zero
	local speed = entry.speed
	if measured.Magnitude >= 20 then
		direction = measured.Unit
		speed = measured.Magnitude * 0.35 + entry.speed * 0.65
	end

	local flatOffset = (root.Position - myPos) * FLAT
	local lookahead = math.clamp(Bdc.lead(now) + Bdc.STARTUP + Bdc.bonus(record.model), 0, Bdc.LEAD_CAP)
	local travel = math.min(lookahead, math.max(Bdc.LENGTH - elapsed, 0))
	local mine = myRoot.AssemblyLinearVelocity * FLAT
	local landing = (flatOffset + direction * speed * travel - mine * Bdc.STARTUP).Magnitude
	if landing > Settings.bdcReach then
		return
	end

	local sent, retry = Answer.m1(record, SIDE_HOLD, SIDE_LEAD)
	if not sent then
		-- Only the gap after an earlier M1 is worth another try on the next frame.
		if not retry then
			Bdc.active[record] = nil
		end

		return
	end

	Bdc.active[record] = nil
	task.delay(Bdc.SETTLE, Bdc.learn, record, now)
end

---A move of the enemy's was seen. A move right after a back dash nobody saw is the move that dash cancelled.
---@param record table
---@param track AnimationTrack
---@param id number
---@param now number
function Bdc.onMove(record, track, id, now)
	local began = now - track.TimePosition / (track.Speed > 0 and track.Speed or 1)
	local move = { at = began, track = track, id = id, length = track.Length }
	record.bdcMove = move

	track.Stopped:Once(function()
		local stopped = os.clock()
		local planned = move.length / (track.Speed > 0 and track.Speed or 1)
		move.stoppedAt = stopped
		move.cut = stopped - move.at < planned - 0.06
	end)

	local dash = record.bdcDash
	if dash and not dash.visible and now - dash.at <= Bdc.LATE and now >= dash.at - 0.02 then
		Bdc.confirm(record, "hidden dash, late move", now, dash.speed)
	end
end

---A back dash animation was seen. After a move it is the cancel, and a back dash seen with nothing before it is an
---ordinary one: neither it nor a burst that was this dash is a cancel for a move that comes after.
---@param record table
---@param track AnimationTrack
---@param now number
function Bdc.onBack(record, track, now)
	local began = now - track.TimePosition / (track.Speed > 0 and track.Speed or 1)
	local dash = record.bdcDash
	if dash and math.abs(began - dash.at) <= Bdc.SLACK then
		dash.visible = true
	end

	if Bdc.cancelOf(record, began) then
		Bdc.confirm(record, "move, then back dash", now, dash and dash.speed)
	elseif not dash or math.abs(began - dash.at) > Bdc.SLACK then
		record.bdcDash = { at = began, visible = true }
	end
end

---Whether a back dash that started at this time cuts a move: the move began just before and was still playing or had
---just been cut short by it.
---@param record table
---@param at number
---@return boolean
function Bdc.cancelOf(record, at)
	local move = record.bdcMove
	if not move or at < move.at - 0.05 or at - move.at > Bdc.WINDOW then
		return false
	end

	if move.track.IsPlaying then
		return true
	end

	return move.cut == true and move.stoppedAt ~= nil and at - move.stoppedAt <= Bdc.CUT
end

---An enemy played an animation.
---@param record table
---@param track AnimationTrack
---@param id number
function Bdc.onTrack(record, track, id)
	if not Settings.bdcM1 then
		return
	end

	local now = os.clock()
	if BACK_IDS[id] then
		Bdc.onBack(record, track, now)
	elseif Bdc.isMove(record, track, id, now) then
		Bdc.onMove(record, track, id, now)
	end
end

---A back dash felt in the enemy's speed. With a move just before it, it is the cancel at once; with none it waits for
---a move to show, unless its animation is seen first.
---@param record table
---@param velocity Vector3
---@param now number
function Bdc.onBurst(record, velocity, now)
	if record.bdcBurstAt and now - record.bdcBurstAt < 0.3 then
		return
	end

	record.bdcBurstAt = now
	Bdc.speed = Bdc.speed * 0.8 + math.clamp(velocity.Magnitude, 35, 90) * 0.2

	-- Its animation was seen a moment ago: an ordinary back dash, and this burst is that dash.
	local seen = record.bdcDash
	if seen and seen.visible and math.abs(seen.at - now) <= Bdc.SLACK then
		return
	end

	if Bdc.cancelOf(record, now) then
		Bdc.confirm(record, "move, then back dash", now, velocity.Magnitude)
	else
		record.bdcDash = { at = now, visible = false, speed = velocity.Magnitude }
	end
end

---Watch one enemy: its health, and its speed for the leap of a back dash.
---@param record table
---@param now number
function Bdc.sample(record, now)
	local root, humanoid = record.root, record.humanoid
	if record.bdcHealth and humanoid.Health < record.bdcHealth then
		record.hurtAt = now
	end

	record.bdcHealth = humanoid.Health

	-- Samples closer together than this (very high frame rates) would blur the history.
	if record.bdcAtFrame and now - record.bdcAtFrame < 0.004 then
		return
	end

	-- The velocity the physics reports, or the one measured between frames when it reports none.
	local velocity = root.AssemblyLinearVelocity * FLAT
	if velocity.Magnitude < 1 and record.bdcPos and record.bdcAtFrame then
		velocity = (root.Position - record.bdcPos) * FLAT / (now - record.bdcAtFrame)
	end

	record.bdcPos, record.bdcAtFrame = root.Position, now

	local previous = record.bdcPrev or velocity
	local older = record.bdcOlder or previous
	record.bdcOlder, record.bdcPrev = previous, velocity

	if velocity.Magnitude < Bdc.MIN_SPEED or now - (record.hurtAt or 0) <= Bdc.HURT_QUIET then
		return
	end

	if math.max((velocity - previous).Magnitude, (velocity - older).Magnitude) < Bdc.MIN_JUMP then
		return
	end

	local state = humanoid:GetState()
	if state == Enum.HumanoidStateType.Ragdoll or state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.PlatformStanding
		or record.model:FindFirstChild("Ragdoll") or hasChild(record.model, IGNORE_ENEMY) then
		return
	end

	-- A back dash goes against the way the enemy faces; knockback and forward dashes do not.
	local look = root.CFrame.LookVector * FLAT
	if look.Magnitude < 0.1 or look.Unit:Dot(velocity.Unit) > Bdc.BACKWARD then
		return
	end

	Bdc.onBurst(record, velocity, now)
end

---One frame of BDC M1.
---@param now number
---@param myPos Vector3?
function Bdc.step(now, myPos)
	if not Settings.bdcM1 then
		if next(Bdc.active) ~= nil then
			Bdc.reset()
		end

		return
	end

	local humanoid = selfHumanoid()
	if humanoid then
		if Bdc.ownHealth and humanoid.Health < Bdc.ownHealth then
			Bdc.ownHurtAt = now
		end

		Bdc.ownHealth = humanoid.Health
	end

	if not myPos then
		return
	end

	for model, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and model ~= localPlayer.Character and record.root.Parent and record.humanoid.Health > 0 then
			if (record.root.Position - myPos).Magnitude <= Bdc.TRACK + 10 then
				Owera.guard("bdc sample", Bdc.sample, record, now)
			else
				record.bdcPrev, record.bdcOlder, record.bdcPos, record.bdcAtFrame = nil, nil, nil, nil
			end
		end
	end

	for record, entry in pairs(Bdc.active) do
		if not Owera.guard("bdc advance", Bdc.advance, entry, now, myPos) then
			Bdc.active[record] = nil
		end
	end
end

---Forget every cancel in progress.
function Bdc.reset()
	table.clear(Bdc.active)
	-- A health reading from before a respawn or a pause would read as a hit.
	Bdc.ownHealth = nil
	for _, record in pairs(Enemies.byModel) do
		record.bdcMove, record.bdcDash, record.bdcAt = nil, nil, nil
	end
end

---A marker appeared in an enemy's character: answer it.
---@param record table
---@param instance Instance
local function onMarker(record, instance)
	Owera.guard("side dash marker", SideDash.onMarker, record, instance)
	if not Settings.autoBlock or not Settings.markers or not record.ready or not record.alive then
		return
	end

	-- Nothing is answered while Roblox is not the window in front.
	if isrbxactive and not isrbxactive() then
		return
	end

	local myPos = getSelf()
	if not myPos or not answerable(record) then
		return
	end

	local now = os.clock()
	local root = record.root
	local distance = (root.Position - myPos).Magnitude
	local reach = Lag.reach(root, myPos, now)
	local kind = STATUS_KIND[instance.Name]
	local dashRange = Settings.dashPredict and distance <= FAR_DASH_RANGE

	if kind ~= "M1" and kind ~= "INTERRUPT" and kind ~= "BARRAGE" and not dashRange then
		return
	end

	local near = reach <= Settings.blockRange
	local moving = reach <= Settings.chaseRange and movingToward(root, myPos)
	local dash = dashRange and (kind == "DASH" or playingSideDash(record))

	if kind == "M1" then
		if near or moving or dash then
			local hold = Settings.blockHold / 1000 + Lag.lead(now)
			pulse(record, hold, now)
			if near or moving then
				queueAfter(record, now + hold)
			end
		end
	elseif kind == "INTERRUPT" then
		-- Interrupt M1 is part of Auto Block: an interruptible move is answered with an M1.
		if reach <= Settings.chaseRange then
			Answer.m1(record, M1_HOLD)
		end
	elseif kind == "BARRAGE" then
		if Settings.barrageBlock and distance <= BARRAGE_RANGE then
			startBarrage(record, now)
		end
	elseif dash then
		pulse(record, DASH_HOLD, now)
	end
end

---An enemy played an animation: the dashes and Shove / Consecutive moves are picked up here; plain swings are left to markers.
---@param record table
---@param track AnimationTrack
local function onTrack(record, track)
	if not record.ready or not record.alive then
		return
	end

	local id = tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
	if not id then
		return
	end

	Owera.guard("side dash track", SideDash.onTrack, record, track, id)
	Owera.guard("bdc track", Bdc.onTrack, record, track, id)

	-- Consecutive Block owns its move: a timed hold for it would keep block up past the last punch.
	Owera.guard("moves track", Moves.onTrack, record, track, id)
end

---Everything Auto Block does in one frame.
---@param now number
---@param myPos Vector3?
function AutoBlock.step(now, myPos)
	-- Side Dash M1 and BDC M1 are not stepped here: onPreSimulation is their only owner.
	if #Timing.active > 0 then
		Owera.guard("timing", Timing.step, now)
	end

	if next(AutoBlock.afters) ~= nil then
		Owera.guard("m1 after block", stepAfters, now)
	end

	if next(AutoBlock.barrages) ~= nil then
		Owera.guard("barrage", stepBarrages, now, myPos)
	end

	Owera.guard("moves", Moves.step, now, myPos)
	Owera.guard("face", Face.step, now)
	Owera.guard("block", Block.update, now)
end

---Let go of everything Auto Block holds.
function AutoBlock.reset()
	local now = os.clock()
	for _, entry in pairs(AutoBlock.barrages) do
		Block.cut(entry.owner, now, true)
	end

	for _, record in pairs(Enemies.byModel) do
		if record.pulseOwner then
			Block.cut(record.pulseOwner, now, true)
		end
	end

	table.clear(AutoBlock.barrages)
	table.clear(AutoBlock.afters)
	Moves.reset()
	SideDash.reset()
	Bdc.reset()
	Face.stop()
	Block.reset()
end

---Let go of what is held for one enemy, which has gone.
---@param record table
---@param now number
function AutoBlock.release(record, now)
	if record.pulseOwner then
		Block.cut(record.pulseOwner, now, true)
	end

	AutoBlock.afters[record] = nil
	Bdc.active[record] = nil
	local entry = AutoBlock.barrages[record]
	if entry then
		Block.cut(entry.owner, now, true)
		AutoBlock.barrages[record] = nil
	end
end

-- Whitelist.

-- Players the features ignore. The manual choices are kept in the settings as a list of user ids; friends are ignored
-- on top of that while the friend check is on. An ignored player is simply not listened to, so no feature reacts to
-- them, and listening starts again the moment they are taken off.
local Whitelist = { friends = {}, asked = {}, redraw = nil }

---The player behind a fighter model, when there is one.
---@param model Instance
---@return Player?
function Whitelist.playerOf(model)
	local player = playersService:GetPlayerFromCharacter(model)
	if player then
		return player
	end

	local named = playersService:FindFirstChild(model.Name)
	return named and named:IsA("Player") and named or nil
end

---Whether this player is on the manual list.
---@param player Player
---@return boolean
function Whitelist.manual(player)
	return string.find("," .. Settings.whitelist .. ",", "," .. player.UserId .. ",", 1, true) ~= nil
end

---Whether the features ignore this player.
---@param player Player
---@return boolean
function Whitelist.has(player)
	return Whitelist.manual(player) or (Settings.whitelistFriends and Whitelist.friends[player.UserId] == true)
end

---Whether the features ignore the player behind this model.
---@param model Instance
---@return boolean
function Whitelist.hasModel(model)
	local player = Whitelist.playerOf(model)
	return player ~= nil and player ~= localPlayer and Whitelist.has(player)
end

---The manual list with a player put on or taken off, as the text the setting keeps.
---@param player Player
---@param on boolean
---@return string
function Whitelist.listFor(player, on)
	local ids = {}
	for id in string.gmatch(Settings.whitelist, "%d+") do
		ids[tonumber(id)] = true
	end

	ids[player.UserId] = on or nil

	local list = {}
	for id in pairs(ids) do
		table.insert(list, string.format("%d", id))
	end

	table.sort(list)
	return table.concat(list, ",")
end

---Listen to the fighters who are not ignored and stop listening to the ones who are, then redraw the list.
function Whitelist.apply()
	-- A friend check can answer after detach.
	if Owera.detached then
		return
	end

	local live = Enemies.live
	if live then
		for _, child in ipairs(live:GetChildren()) do
			if child:IsA("Model") then
				if Whitelist.hasModel(child) then
					Enemies.remove(child)
				else
					Enemies.add(child)
				end
			end
		end
	end

	if Whitelist.redraw then
		Whitelist.redraw()
	end
end

---Ask once whether a player is a friend, without holding anything up. The answer is applied when it is in.
---@param player Player
function Whitelist.checkFriend(player)
	local id = player.UserId
	if player == localPlayer or Whitelist.asked[id] then
		return
	end

	Whitelist.asked[id] = true
	task.spawn(function()
		local ok, friend = pcall(function()
			return localPlayer:IsFriendsWith(id)
		end)

		if not ok then
			Whitelist.asked[id] = nil
		elseif friend then
			Whitelist.friends[id] = true
			Whitelist.apply()
		end
	end)
end

---Start following who is in the server.
function Whitelist.start()
	for _, player in ipairs(playersService:GetPlayers()) do
		Whitelist.checkFriend(player)
	end

	connect(playersService.PlayerAdded, function(player)
		Whitelist.checkFriend(player)
		if Whitelist.redraw then
			Whitelist.redraw()
		end
	end)

	-- The player is still counted while this fires, so the list is drawn a moment later.
	connect(playersService.PlayerRemoving, function()
		task.defer(function()
			if Whitelist.redraw then
				Whitelist.redraw()
			end
		end)
	end)
end

-- Enemies.

---Connect one fighter's listeners. Yields while its parts arrive.
---@param model Instance
---@param record table
function Enemies.setup(model, record)
	local humanoid = model:WaitForChild("Humanoid", 5)
	local root = model:WaitForChild("HumanoidRootPart", 5)

	-- Removed, or removed and added again, while waiting: this record no longer owns the model.
	if Enemies.byModel[model] ~= record then
		return
	end

	if not humanoid or not root or model == localPlayer.Character then
		Enemies.remove(model)
		return
	end

	record.humanoid = humanoid
	record.root = root

	local function listen(source)
		local connection = source.AnimationPlayed:Connect(function(track)
			Owera.guard("animation", onTrack, record, track)
		end)
		table.insert(record.connections, connection)
		return connection
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")
	local first = listen(animator or humanoid)
	if not animator then
		table.insert(record.connections, humanoid.ChildAdded:Connect(function(child)
			if child:IsA("Animator") and first then
				-- The animator carries the humanoid's animation events too: one listener only, or every track is answered twice.
				first:Disconnect()
				first = nil
				listen(child)
			end
		end))
	end

	table.insert(record.connections, model.DescendantAdded:Connect(function(instance)
		Owera.guard("marker", onMarker, record, instance)
	end))

	-- A dead fighter keeps its record, so it is not added again, but nothing stays connected.
	local function died()
		record.alive = false
		Enemies.disconnect(record)
		AutoBlock.release(record, os.clock())
	end
	table.insert(record.connections, humanoid.Died:Connect(died))

	-- A replaced humanoid or root would leave the record pointing at the old one.
	table.insert(record.connections, model.ChildRemoved:Connect(function(child)
		if child ~= humanoid and child ~= root then
			return
		end

		task.defer(function()
			if Enemies.byModel[model] == record then
				Enemies.remove(model)
				if Enemies.live and model.Parent == Enemies.live then
					Enemies.add(model)
				end
			end
		end)
	end))

	record.ready = true

	-- Died does not fire again for a fighter that was already dead.
	if humanoid.Health <= 0 then
		died()
	end
end

---Start listening to a fighter.
---@param model Instance
function Enemies.add(model)
	if Owera.detached or Enemies.byModel[model] or not model:IsA("Model") or model == localPlayer.Character
		or playersService:GetPlayerFromCharacter(model) == localPlayer or Whitelist.hasModel(model) then
		return
	end

	local record = { model = model, alive = true, ready = false, connections = {}, sideTracks = {}, sideDone = setmetatable({}, { __mode = "k" }) }
	Enemies.byModel[model] = record

	task.spawn(function()
		if not Owera.guard("enemy setup", Enemies.setup, model, record) and Enemies.byModel[model] == record then
			Enemies.remove(model)
		end
	end)
end

---@param record table
function Enemies.disconnect(record)
	for _, connection in ipairs(record.connections) do
		connection:Disconnect()
	end

	table.clear(record.connections)
end

---Stop listening to a fighter.
---@param model Instance
function Enemies.remove(model)
	local record = Enemies.byModel[model]
	if not record then
		return
	end

	record.alive = false
	Enemies.byModel[model] = nil
	Enemies.disconnect(record)
	AutoBlock.release(record, os.clock())
end

---Watch the folder the fighters stand in.
function Enemies.start()
	task.spawn(function()
		local live = workspace:WaitForChild("Live", 15)
		-- Detach can happen during the wait.
		if not live or Owera.detached then
			return
		end

		Enemies.live = live
		for _, model in ipairs(live:GetChildren()) do
			Enemies.add(model)
		end

		connect(live.ChildAdded, Enemies.add)
		connect(live.ChildRemoved, Enemies.remove)
	end)
end

-- GUI.

local COLORS = {
	bg = Color3.fromRGB(14, 14, 16),
	panel = Color3.fromRGB(19, 19, 22),
	head = Color3.fromRGB(22, 30, 48),
	field = Color3.fromRGB(26, 26, 30),
	line = Color3.fromRGB(36, 36, 42),
	ink = Color3.fromRGB(240, 242, 248),
	accent = Color3.fromRGB(150, 112, 240),
	text = Color3.fromRGB(214, 216, 224),
	dim = Color3.fromRGB(120, 122, 134),
	off = Color3.fromRGB(38, 38, 44),
	over = Color3.fromRGB(34, 34, 40),
	row = Color3.fromRGB(23, 23, 27),
}

local Gui = { tabs = {}, refreshers = {}, orders = setmetatable({}, { __mode = "k" }), stats = {} }

---Make an instance with properties and a parent.
---@param class string
---@param props table
---@param parent Instance?
---@return Instance
local function create(class, props, parent)
	local instance = Instance.new(class)
	for key, value in pairs(props) do
		instance[key] = value
	end

	instance.Parent = parent
	return instance
end

---@param instance Instance
---@param radius number
local function corner(instance, radius)
	create("UICorner", { CornerRadius = UDim.new(0, radius) }, instance)
end

---@param instance Instance
---@param color Color3
---@param thickness number
---@return UIStroke
local function outline(instance, color, thickness)
	return create("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, instance)
end

---A transparent text label.
---@param parent Instance
---@param props table
---@return TextLabel
local function label(parent, props)
	local base = {
		BackgroundTransparency = 1,
		TextColor3 = COLORS.text,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}
	for key, value in pairs(props) do
		base[key] = value
	end

	return create("TextLabel", base, parent)
end

---Whether an input is a mouse button or a touch.
---@param input InputObject
---@return boolean
local function isPointer(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

---Ease a property of an instance to a value.
---@param instance Instance
---@param props table
---@param seconds number?
local function ease(instance, props, seconds)
	tweenService:Create(instance, TweenInfo.new(seconds or 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

---Ease the colour of a surface to one colour while the pointer is over it, and back.
---@param hit GuiObject What the pointer is over.
---@param surface GuiObject What changes colour.
---@param rest Color3
---@param over Color3
---@param property string? BackgroundColor3 unless named.
local function hover(hit, surface, rest, over, property)
	property = property or "BackgroundColor3"
	connect(hit.MouseEnter, function()
		ease(surface, { [property] = over })
	end)
	connect(hit.MouseLeave, function()
		ease(surface, { [property] = rest })
	end)
end

---The next layout order inside a parent.
---@param parent Instance
---@return number
function Gui.nextOrder(parent)
	Gui.orders[parent] = (Gui.orders[parent] or 0) + 1
	return Gui.orders[parent]
end

---Change a setting, redraw what shows it and save.
---@param key string
---@param value any
function Gui.set(key, value)
	if Settings[key] == value then
		return
	end

	Settings[key] = value
	for _, refresh in ipairs(Gui.refreshers[key] or {}) do
		refresh()
	end

	if key == "autoBlock" and not value then
		AutoBlock.reset()
	end

	-- Switching a move off lets go of what it holds at once.
	if (key == "consecBlock" or key == "shoveM1") and not value then
		Moves.reset()
	end

	if key == "sideM1" and not value then
		SideDash.reset()
	end

	if key == "bdcM1" and not value then
		Bdc.reset()
	end

	-- Who is ignored changed: listen to the right fighters.
	if key == "whitelist" or key == "whitelistFriends" then
		Whitelist.apply()
	end

	Config.queueSave()
end

---Redraw a control whenever its setting changes.
---@param key string
---@param refresh function
function Gui.bindRefresh(key, refresh)
	Gui.refreshers[key] = Gui.refreshers[key] or {}
	table.insert(Gui.refreshers[key], refresh)
end

---A short message at the top of the window area.
---@param text string
function Gui.notify(text)
	if not Gui.gui then
		return
	end

	if Gui.toast then
		Gui.toast:Destroy()
	end

	local toast = create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 14),
		Size = UDim2.fromOffset(220, 30),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		Text = text,
		TextColor3 = COLORS.text,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
	}, Gui.gui)
	corner(toast, 9)
	local edge = create("Frame", { Size = UDim2.new(0, 3, 1, -12), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = COLORS.accent, BorderSizePixel = 0 }, toast)
	corner(edge, 2)
	toast.Position = UDim2.new(0.5, 0, 0, 2)
	toast.TextTransparency = 1
	ease(toast, { Position = UDim2.new(0.5, 0, 0, 14), TextTransparency = 0 }, 0.16)
	Gui.toast = toast
	task.delay(1.8, function()
		if Gui.toast == toast then
			toast:Destroy()
			Gui.toast = nil
		end
	end)
end

---Follow a pointer until it lets go.
---@param input InputObject
---@param callback function Called with the pointer position.
function Gui.beginDrag(input, callback)
	Gui.dragging = callback
	callback(input.Position)
end

-- A card of rows, in one of the two columns of a page.

---@param page table
---@param title string
---@param column number
---@return Frame
function Gui.panel(page, title, column)
	local parent = page.columns[page.wide and 1 or column]
	local body = create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = Settings.panelAlpha / 100,
		BorderSizePixel = 0,
		LayoutOrder = Gui.nextOrder(parent),
	}, parent)
	corner(body, 8)
	Gui.cards = Gui.cards or {}
	table.insert(Gui.cards, body)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, body)
	create("UIPadding", { PaddingBottom = UDim.new(0, 6) }, body)

	local header = create("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	local mark = create("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(3, 12), BackgroundColor3 = COLORS.accent, BorderSizePixel = 0 }, header)
	corner(mark, 2)
	label(header, {
		Position = UDim2.fromOffset(24, 0),
		Size = UDim2.new(1, -36, 1, 0),
		Text = title,
		TextColor3 = COLORS.ink,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	return body
end

---A heading above the panels of one feature, in one column of a page.
---@param page table
---@param text string
---@param column number
---@return Frame
function Gui.heading(page, text, column)
	local parent = page.columns[page.wide and 1 or column]
	local row = create("Frame", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(parent) }, parent)
	label(row, {
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.new(1, -8, 1, 0),
		Text = string.upper(text),
		TextColor3 = COLORS.dim,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
	})

	return row
end

---A row of buttons of which one is picked at a time. `onPick` runs with the index of the one pressed; the
---returned function picks one from code.
---@param body Frame
---@param names string[]
---@param onPick function
---@return function pick
function Gui.segment(body, names, onPick)
	local row = create("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, row)
	create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, row)

	local buttons = {}
	local function pick(index)
		for position, button in ipairs(buttons) do
			local on = position == index
			ease(button, { BackgroundColor3 = on and COLORS.accent or COLORS.field, TextColor3 = on and COLORS.ink or COLORS.text })
		end

		onPick(index)
	end

	for index, name in ipairs(names) do
		local button = create("TextButton", {
			Size = UDim2.new(1 / #names, -6 * (#names - 1) / #names, 1, 0),
			BackgroundColor3 = COLORS.field,
			BorderSizePixel = 0,
			Text = name,
			TextColor3 = COLORS.text,
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			AutoButtonColor = false,
			LayoutOrder = index,
		}, row)
		corner(button, 6)
		connect(button.MouseButton1Click, function()
			pick(index)
		end)
		buttons[index] = button
	end

	return pick
end

---A row with a title and a small line under it. `left` is the space before the text and `right` the space kept for
---the control on the right.
---@param body Frame
---@param title string
---@param subtitle string?
---@param left number?
---@param right number?
---@return Frame
function Gui.row(body, title, subtitle, left, right)
	left = left or 12
	right = right or 12
	local row = create("Frame", {
		Size = UDim2.new(1, 0, 0, subtitle and 40 or 30),
		BackgroundTransparency = 1,
		LayoutOrder = Gui.nextOrder(body),
	}, body)

	label(row, {
		Position = UDim2.fromOffset(left, subtitle and 4 or 0),
		Size = UDim2.new(1, -(left + right), 0, subtitle and 18 or 30),
		Text = title,
		TextSize = 12,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	if subtitle then
		label(row, {
			Position = UDim2.fromOffset(left, 21),
			Size = UDim2.new(1, -(left + right), 0, 14),
			Text = subtitle,
			TextColor3 = COLORS.dim,
			Font = Enum.Font.Gotham,
			TextSize = 10,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end

	return row
end

---A checkbox row. The whole row can be pressed; `read` says whether it is ticked and `write` runs on a press.
---@param body Frame
---@param title string
---@param subtitle string?
---@param read function
---@param write function
---@return function refresh Redraws the tick from `read`.
function Gui.check(body, title, subtitle, read, write)
	local row = Gui.row(body, title, subtitle, 38, 12)
	local box = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = COLORS.field,
		BorderSizePixel = 0,
	}, row)
	corner(box, 4)
	local edge = outline(box, COLORS.field, 1)

	-- The tick is two short bars: a small one and a long one.
	local tick = {}
	for index, spec in ipairs({
		{ Vector2.new(5, 9.5), Vector2.new(2, 5), -45 },
		{ Vector2.new(9, 8), Vector2.new(2, 9), 45 },
	}) do
		tick[index] = create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(spec[1].X, spec[1].Y),
			Size = UDim2.fromOffset(spec[2].X, spec[2].Y),
			Rotation = spec[3],
			BackgroundColor3 = COLORS.ink,
			BorderSizePixel = 0,
			Visible = false,
		}, box)
	end

	local hit = create("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.row, BackgroundTransparency = 1, BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 0 }, row)
	connect(hit.MouseEnter, function()
		ease(hit, { BackgroundTransparency = 0 })
	end)
	connect(hit.MouseLeave, function()
		ease(hit, { BackgroundTransparency = 1 })
	end)

	local function refresh()
		local on = read() == true
		ease(box, { BackgroundColor3 = on and COLORS.accent or COLORS.field })
		ease(edge, { Color = on and COLORS.accent or COLORS.field })
		for _, bar in ipairs(tick) do
			bar.Visible = on
		end
	end

	refresh()
	connect(hit.MouseButton1Click, write)
	return refresh
end

---A checkbox bound to a setting. The whole row can be pressed.
---@param body Frame
---@param title string
---@param subtitle string?
---@param key string
function Gui.toggle(body, title, subtitle, key)
	local refresh = Gui.check(body, title, subtitle, function()
		return Settings[key]
	end, function()
		Gui.set(key, not Settings[key])
	end)

	Gui.bindRefresh(key, refresh)
end

---A key bound to a setting: press, then press the new key. Backspace clears it, Escape cancels.
---@param body Frame
---@param title string
---@param subtitle string?
---@param key string
function Gui.keybind(body, title, subtitle, key)
	local row = Gui.row(body, title, subtitle, 12, 92)
	local button = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(70, 22),
		BackgroundColor3 = COLORS.field,
		Text = "",
		TextColor3 = COLORS.text,
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		AutoButtonColor = false,
	}, row)
	corner(button, 5)
	hover(button, button, COLORS.field, COLORS.over)

	local function refresh()
		local value = tostring(Settings[key])
		button.Text = value
		button.TextColor3 = value == "None" and COLORS.dim or COLORS.text
	end

	Gui.bindRefresh(key, refresh)
	refresh()
	connect(button.MouseButton1Click, function()
		button.Text = "press a key"
		button.TextColor3 = COLORS.accent
		Gui.capture = function(code)
			Gui.capture = nil
			if code == Enum.KeyCode.Escape then
				refresh()
			elseif code == Enum.KeyCode.Backspace then
				Gui.set(key, "None")
				refresh()
			else
				-- One key does one thing.
				local taken = false
				for _, other in ipairs({ "keyMenu", "keyAutoBlock", "keySideM1", "keyBdcM1" }) do
					if other ~= key and Settings[other] == code.Name then
						taken = true
					end
				end

				if taken then
					Gui.notify(code.Name .. " is already used")
					refresh()
				else
					Gui.set(key, code.Name)
				end
			end
		end
	end)
end

---A slider bound to a number setting; the value beside it follows the drag at once.
---@param body Frame
---@param title string
---@param subtitle string?
---@param key string
---@param minimum number
---@param maximum number
---@param step number
---@param format function
function Gui.slider(body, title, subtitle, key, minimum, maximum, step, format)
	local row = create("Frame", {
		Size = UDim2.new(1, 0, 0, subtitle and 56 or 42),
		BackgroundTransparency = 1,
		LayoutOrder = Gui.nextOrder(body),
	}, body)
	label(row, { Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -90, 0, 16), Text = title, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd })
	local valueLabel = label(row, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 3),
		Size = UDim2.fromOffset(0, 18),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		BackgroundColor3 = COLORS.field,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = COLORS.text,
		TextSize = 11,
	})
	corner(valueLabel, 5)
	create("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, valueLabel)
	local hit = create("TextButton", {
		Position = UDim2.fromOffset(12, 22),
		Size = UDim2.new(1, -24, 0, 16),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, row)
	local track = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = COLORS.off,
		BorderSizePixel = 0,
	}, hit)
	corner(track, 2)
	local fill = create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.accent, BorderSizePixel = 0 }, track)
	corner(fill, 2)
	local knob = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = COLORS.ink,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, track)
	corner(knob, 6)
	local knobEdge = outline(knob, COLORS.accent, 0)
	local function grow(size, edge)
		ease(knob, { Size = UDim2.fromOffset(size, size) })
		ease(knobEdge, { Thickness = edge })
	end
	connect(hit.MouseEnter, function()
		grow(13, 2)
	end)
	connect(hit.MouseLeave, function()
		if Gui.dragging == nil then
			grow(10, 0)
		end
	end)
	if subtitle then
		label(row, { Position = UDim2.fromOffset(12, 40), Size = UDim2.new(1, -24, 0, 12), Text = subtitle, TextColor3 = COLORS.dim, Font = Enum.Font.Gotham, TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd })
	end

	local function refresh()
		local alpha = math.clamp((Settings[key] - minimum) / (maximum - minimum), 0, 1)
		fill.Size = UDim2.fromScale(alpha, 1)
		knob.Position = UDim2.fromScale(alpha, 0.5)
		valueLabel.Text = format(Settings[key])
	end

	local function setFromPosition(position)
		local alpha = math.clamp((position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		local value = minimum + math.floor((maximum - minimum) * alpha / step + 0.5) * step
		Gui.set(key, math.clamp(math.floor(value * 1000 + 0.5) / 1000, minimum, maximum))
	end

	Gui.bindRefresh(key, refresh)
	refresh()
	connect(hit.InputBegan, function(input)
		if isPointer(input) then
			grow(13, 2)
			Gui.beginDrag(input, setFromPosition)
		end
	end)
	connect(userInputService.InputEnded, function(input)
		if isPointer(input) then
			grow(10, 0)
		end
	end)
end

---A live value on a row; `read` returns the text.
---@param body Frame
---@param title string
---@param read function
function Gui.stat(body, title, read)
	local row = Gui.row(body, title, nil, 12, 150)
	local value = label(row, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(130, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = COLORS.dim,
		TextSize = 11,
	})
	table.insert(Gui.stats, { label = value, read = read })
end

---A row of buttons side by side, each { text, callback }. The callback gets the button.
---@param body Frame
---@param specs table
---@return table buttons
function Gui.buttons(body, specs)
	local row = create("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, row)
	create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, row)

	local buttons = {}
	for index, spec in ipairs(specs) do
		local button = create("TextButton", {
			Size = UDim2.new(1 / #specs, -8 * (#specs - 1) / #specs, 1, 0),
			BackgroundColor3 = COLORS.field,
			BorderSizePixel = 0,
			Text = spec[1],
			TextColor3 = COLORS.text,
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			AutoButtonColor = false,
			LayoutOrder = index,
		}, row)
		corner(button, 6)
		hover(button, button, COLORS.field, COLORS.over)
		connect(button.MouseButton1Click, function()
			spec[2](button)
		end)
		buttons[index] = button
	end

	return buttons
end

---A full width button.
---@param body Frame
---@param text string
---@param callback function
---@return TextButton
function Gui.button(body, text, callback)
	return Gui.buttons(body, { { text, callback } })[1]
end

---Add a tab to the header with one page of two columns; a `wide` page has one column across the whole width.
---@param name string
---@param wide boolean?
---@return table page
function Gui.addTab(name, wide)
	local button = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundColor3 = COLORS.accent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = name,
		TextColor3 = COLORS.dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		AutoButtonColor = false,
		LayoutOrder = #Gui.tabs + 1,
	}, Gui.tabBar)
	corner(button, 7)
	create("UIPadding", { PaddingLeft = UDim.new(0, 16) }, button)
	local bar = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -16, 0.5, 0),
		Size = UDim2.fromOffset(3, 16),
		BackgroundColor3 = COLORS.accent,
		BorderSizePixel = 0,
		Visible = false,
	}, button)
	corner(bar, 2)
	connect(button.MouseEnter, function()
		if button.BackgroundTransparency > 0.9 then
			ease(button, { BackgroundTransparency = 0.92 })
		end
	end)
	connect(button.MouseLeave, function()
		if button.BackgroundTransparency > 0.85 then
			ease(button, { BackgroundTransparency = 1 })
		end
	end)

	local scroller = create("ScrollingFrame", {
		Position = UDim2.fromOffset(Gui.sideWidth + 12, 48),
		Size = UDim2.new(1, -(Gui.sideWidth + 24), 1, -80),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = COLORS.line,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, Gui.window)

	local columns = {}
	for index = 1, wide and 1 or 2 do
		local column = create("Frame", {
			Position = wide and UDim2.new() or UDim2.new((index - 1) * 0.5, index == 2 and 4 or 0, 0, 0),
			Size = wide and UDim2.new(1, -4, 0, 0) or UDim2.new(0.5, -4, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, scroller)
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, column)
		columns[index] = column
	end

	local page = { name = name, wide = wide, scroller = scroller, columns = columns }
	table.insert(Gui.tabs, { name = name, button = button, bar = bar, page = page })
	connect(button.MouseButton1Click, function()
		Gui.select(name)
	end)

	return page
end

---Show one tab.
---@param name string
function Gui.select(name)
	for _, tab in ipairs(Gui.tabs) do
		local selected = tab.name == name
		ease(tab.button, { BackgroundTransparency = selected and 0.82 or 1, TextColor3 = selected and COLORS.ink or COLORS.dim })
		tab.bar.Visible = selected
		tab.page.scroller.Visible = selected
		if selected then
			Gui.footer.Text = tab.name
		end
	end
end

---Show or hide the window.
---@param open boolean
function Gui.setOpen(open)
	if open and not Gui.window.Visible then
		Gui.scale.Scale = 0.96
		Gui.window.Visible = true
		tweenService:Create(Gui.scale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		return
	end

	Gui.window.Visible = open
end

-- The picture behind the window: a still, kept in the script as text and written to the owera folder once. A
-- background.png or background.jpg of your own in that folder is used instead.
Gui.BACKGROUND = "/9j//gAQTGF2YzYwLjMxLjEwMgD/2wBDAAgQEBMQExYWFhYWFhoYGhsbGxoaGhobGxsdHR0iIiIdHR0bGx0dICAiIiUmJSMjIiMmJigoKDAwLi44ODpFRVP/xACQAAABBQEBAQAAAAAAAAAAAAABAAUDBAIGBwgBAQEBAQEBAAAAAAAAAAAAAAABAgMEBRAAAgIBAgMFBgMIAQQDAQEAAAECAxEhBDESQVEFYRNxgVKRQjIiktGhwTMGFCNyYrHw4YIVQ8LxU6IkEQEBAQEAAgICAwADAQAAAAAAARECEiEDMUFRYRQTgXEE0f/AABEIAYoCMAMBIgACEQADEQD/2gAMAwEAAhEDEQA/APKxGgHVwAARYKAIJppriQYC4tY8RD9bV/8A54S7P2gMBlslJaq/Mly+DArARI1jQtU7d3Rnj6kwKhPCvzMrrjKInFweHxRb20sXQ8dCCntoZtUXodfuaPMr+3iuHQbt1T5VsLlwyuZftOqjqvUy28pbknxfxZ6Jt3zVwfgcxvtv5c+ZcJHQbF5oj4aEDtwCQXJuqWHrjT1KG13KujiWk1xQU6nP7tzplG2OWuEkPVtiqjzPhnBHbBXVNdGtAIoSW5rfLplHBW89cmnKWU+1lii6W2s8M6oct7GNsVdDrxAZ6t1ZU8pt+DbOjr38LVyz+zPXJxQgOy863aPV+ZW+EuqHbmq3UNJcfHU4KF04LD1j1TMOXK8wbj+wBw3Fdm3eOaWOmrG3zJ+9L4sc47yUo8lq5129UNc1FP7XlADzJ+/L8T/MkjdOPzS/E/zKwAHaN0n80viyz51v/wCln45fmMBaVnaVk6+db/8ApZ+OX5kMrLnwss/HL8yNNM2VlRdlmdZzf/c/zNq6xfNL8T/MncUyo4BVtXSfzS/EzXNN/PL8T/MaTabQFvmnF8X8WSK6T+aX4n+ZCp54kmEwq/DdWR0554/ul+Y7RvlPhZP8cvzOV5WgJ+w9Ms/Uadfzz9+z8cvzI3OXv2fjl+Yywva46jnGUZcGeiTm/iKk5n79n45fmV25dLLPxy/Ms6ETia8Z+oKjc/8A9LPxy/Mry53/AOyx+DlL8y7hmOUz4T9Bu5Ze9L4sjcZ+9L4scuUPKYvH/AZm7F1l8WGNso9ZfFjvylaVSZnxsBjZzL6n8WJyfvS+LKLrceBIpZ4mgnKXvS+LMc8vel8X+ZK1kgwc7KF5kvel+J/mZ8yXvS/E/wAzLMnKjfmT96X4n+YvMn78/wAT/MhAYVP5k/fn+J/mLnn70vxP8yARBLzy96XxYOeXvS+LIwE3+Rtyl2y+LIxCCkEAiB8I5M2yq3lm44p0OflYo531Y31w8yUY9rOu3UeWjC6YA5aMeZxXax+3tXKoSXTQbdpFyuj4anX7iHmVSXXiQcClzNLt0O+8peXyf44OKpi3ZD+7B6CB5rJOLafRljby5boPxHTfV8s+bpID2zdtbjosJ+1BE29o/wDZH2mO7uNnsOp5VJYYybep0XWR6NJpkab3e28yLkvqivic1ycqrtWmq5vBnoJDOqEoOOFh8QMuMZx5XqmjFMJQhyy6cPQmjDlil2E5lo33RjbF1vi+HaNGwTjGcXxjIh7yzCVdkcprqXtnuIX56T6+IFedr2+5xL6Jpew5i/NFzcX1ymdN3lXmCn2M4aUm+JR39V8d5U4vGcar9pz1O6nt58ksuK09BkrslVJSj0L+4lG3+otM8V4hlNvYLmU48J6jfXa68x4xfFGfNfJyPVdPAqEaFgAEKRkmWqIQEawYNZARksrDMuAEAggKjSbRbjZ2lEJUO3EI3RnylxTTNMo5QzwKTWB1I8KRA3Gk8Erg8m/Jn2ZGNErCb7ZFPlkujM6oKtuOAJuL7CNTa4k3MpGpcF2O4xx1HKNkZdTn3EweifIOpM4OYU5Lg2WluJLxO07lU9uJjkKa3K6osLcVs6bEb5SFlhWQfUy8BVIryimXmiLDMChwEyy4lZpowIDDJ2mRM42CEySGDgAIIDIAgiIoANYFgDIjWBYAdGRDtRV5k0inbDlm16lc4eNhXmTn2cB83f7mRHsoctSfvaljdJyqkkGjb3fDScvYdOMew/de0fSI5/bVpWXRa4SWDoDPKst9oJSUItvoGVLdVeZVJLillEm3lz1wfgWObMcrsyUdrZGyGmmryuwB0EZeiK9N0bY5XwKpr3k5UyrmuGcMdoTVkVKOqY27+PNQ/DU5bZ7p0z5ZfS/0Irpdvd986p/VGTx4ofDhd9mFsbIPiuI4/wA65UqceMGuddqIp031fPTL/HU85jOVclKL1R6hXbC+GU000ebbmt12yj4gdfG+O8olHhLGq8TgpLBuuyVclJCtnzybXUKhAIQRkQgAE2iM0VW+BJJZRjoaiwIAEslgjIEWITxxKwAHPljIrSg0QJtFtWdpRUEOHLGfDQqODQEQhBKJ1Y0WFJS8BuDkrByb7SSMpR+nh2FBWdpZTT4G5Q8wsUyzyp9Dni/Xe46PVdp65eaq06K5fL8CnLar5XgdlJM2dLxFc26LF4kf3L6os6gzhHK/HPwrldGDl8TpXXB9EVXt4dMo5/51THyk3K/cz6Muy276PPqQ+XZEmWIwvLXGLRZUKnwbfxMc9i6C81rjA9ERbUFHgabwQRt5ujRps2rDmVXI0yqzFGnIhbERs4UIAAHAaAIRAg5MBMqOQ5MiIrWQZMgA9I2leI8z4sY9xD+s12s7VLA1WV5vgyuJxhHljFdiRPgBojTmLc7aFf8Af+h1EXzJNdTme8voh6jTRvpVqMXwTw/QDvypcs1TX+LKv8yvMUPeWUy9LWMvRhDNsLvMr5Hxjp7DnK7ntb5e7nUr03Pb256Zw0HeY81tcJahXosZKccrqecyslt7m4vhJ6Dr3fucf05P+1jVvY8t8vHUDsYWx3dEu1p5R5zLR4HDabjyLP8AGWjItyuWyXY9V7QJFbz0uEvl1i/2FOFjg32PiiuANLVd0qp80XjwHncyjuYK1cVpJHNksZuGcdVgCNmAmSAkkeJGICRojLaXMio9AEIQgJEwGTZRaX3IpPQ3F4ZbcU/aEUDBO1gjCkIdKFRP7LFJSf0yTWM+I8X9y72mPP5fPHtg86BXKp4Las7Ss4uLw1h9hgiHDljLgVpVtEKbRaVvaVFXBkcftmQOprgVFUQWsACrCn2ljjwG40ngqnOM3Ed67VPTgznlZ2kqx0Z6ue/2jqTAzQvlHSWo6qSlqj1yyqkMhI2VQI2xMgbM0byRZIWyLJhEmSNyIskeSDTeSJgyZOVoGTIBHEAATJgaAIBAggERRAAJFIIggevBwUbJ8jj4supkcmLHywk/Ag28+auL6kO7ly0y8Rs2FuVKHZqBjvJ/R7Ti2dd3k9YejOQYVZ82X266x4M9H29yvqUvYzy06Pu6/knyN6S/2GjTesWS8JMjnPnjHPFaF/exxdP1GYDUZOLyug5bi7zuWfXGGNQiKRI5uSWdcEQAjQDJoKQhCARk0ZAIgBAni8MmnHOqK8dS3B9AiiZLVkcFUoJpAABJJE0JdGQp9DPAIv8Al8zwVZwcHqWIvI7rltXLI057jmT03ujvyVGKdw818Iy9318DirdpbXHn5XKHvLgvUaTNblfT1/d+y30VKVcXn5o6P4o8+3X8LNZe3tz/AIz/ADOa7r76t2LUJ/fU/jH0Pfab69xBTrkpJ9UYafLm62V+znyWw5X06p+jGo93/iF7e2mP9SHmQeiTy8ew8OkiiEmU2iIRplezGRG6+xlQkUmjQw00ZLanniawugVTNJ4HBRrlx+1kz2ueDNeNVRjPoywpNfSwS201w1KnLOPRnT3yHuG46T0HHRnKqXaXIza4M9HPf7D0VpIEbU+OhuWp2VReCNslkiqznUBkQSI42hCMBOehAAI5hCAIgIBCICIQiKARCCkIQCDvd6/p9pY2dvOmn0G3fPVIqbOfLb66ByPm/f8ATXqc5tbPLtXjoPHeD0gcjzakV0neXGHozlDod5Z5kKn4HPFWMhTaeUAyGjxuLVdyz64w/VDSLIAAIyIg0AQAEEAgNCEIBAJcaEYAAaABuOhYf24ZVLsfujgIn+pFBxwTQeG0WsJvHaVk3tERa5XCWGQyWGGmCTiRmk8AbWYjhGXBkKw0R55WVzr1zuOyNvPVPEoyWcMYe+e6q9pLzKZR5W9Yc2q9EclVPlnF80oxyubleHj1Pftr3dtIJTjBTbSfNN8z19SVY+bO0u0biyhtRnNRfGMZNZPZu8+4YX/1NvFQn1j8svTsZ4vbTOiXJZFwkujMtPc+613duKf6UIuTWJqes8+rPHe8ds9puZ19M5j6DdTbZRNWVScZJ/8AMj5v9/8Az8ISshy2x0bXBrtA5EAWFY6lVgJcVSmvtefDqQShKPFM0iEngsvjggEVTo6rF0ygRlOL+ZeDMVXyho9UP0ZRsWVqevn3+RBG7tLOc+JBKtMpNTh9L9h3F2UIy6IqumHTQXmNcVgPPkx4xVZ1SXXIE5x6FzmBzFkFfnzxMMkkkyJgQsgZMyJnGiIQBHAZEIRgAJk0ZACARQRGQkGgCEFIAQgdPvJZmvQaYzcGmuKLe4mpSyNeQyfd1YrYwfgc8ydy0S7CBgidzzBLsZVEAKAAgIoiAIABMhA0AQgAAIgCIBN0A1AUotEQ46SRWDcLBJODgxLXQKiJYPDIxATyTzksJ5XiBPmRFwZWTw4q6vxQzYxoy9BvOjwmXJ7dNZTefHqVx3KYGsGS1hp4ZmUOwjsgi9R6rcZrll8RiLUH0KzVqUJVPtj2npvcvevl4oul9vyPs8Dh4WKa5ZDbOHI/tef2CzWJX1Wmhh7x2m13Vf8AX5Y44WN4aPHtt31u6YeVzRxwU5LLj+Z6PtdlRuUrrrnu3x+5/ZH0hwOWY668Y3G1dcpeU3bWn+8jF8o0+p9NW7vZbaPLOyqK9zTh2YR4b3jLYXW821Ulnj0j7C6rkZRaIC23KOj/AFM8vNwRpVdNx1Q+VXqekxjawBHWXB0ktvCXDQbpbaS4agr3EoaPVD/Gakso9Pjz0rkHFx4rBLCyUHodVKEZcUNk9qvleDPhefcE1dysXY+wlaGB1zrecP1HGF/NpLidp1onaKjHBlOSNYImyPImQHLRPzEbkV2wZOd6RK2RZAAxqgAIDiAAQSAACAgQhCCkEQACEyEAiEIgmYDIigsyIyQEQAgAAgAIARAIQgAEJgIGhAEAjaMGgCTwZiOpngysU7KPmrHVDRwZfjJ8UyxOjMeZas057htks6orllPGhI4ZWUR0QwlhjjGKkmuo1YwOaljDXQMVEsrQfapqa8UULYcy54lWufJJG3GnW2nnWVoxlT5XhnROyCXEbbIO3VRwUlN84JrmRSLi+16mJuLeiwYd2ozyOkJ1RXD8xiJ0y6zmrMnHOVlLxQ6babzyu2cIv3XhEtDjNdM+Jcns+fWP2s83XT088M7nbVqvmite16v9Tj3odNO+Srddq5ZLh4jPyxnw0Lz7a6mM12J6T1RadGPurfsGhpot1WuD8D2cuS1zJ6Wxw+0zPbJ6xY6fbYu0g5HB6N47D0eA56UJR4o1XZKDydLpLiihPbJ6x0OfjefpVuu6M12Mt5OVcJ1scq786M7TrQ7FCdMXqtGWcmMm7FN6lKGkuBZ0aE9VqQ45eHAjKNopMvMqs50VmYJDJ56MiEAwAEAjIyIIDIQgiIAIRoqgAIgEEBoACCADQBCIAIQgEABrAGRGsCAyIIAAI0AACAEAiAIAhRJFZJIYUtQiAclFWR04lWcOVktE+WRWLUC0Y+0T+V+wivpyuaJQhLHsNuV9rt9WPuXtKkWP0H5kf9jHbDypeBXOVHZBfUuDIoPp2lyOqx0ZTnHkfaZdjnCbh9qWSrZXKLy8LPQ0m3HKeH2nSQ2cZwTy5N9ZEtwnO0wVTS0UOaTLNnNFZsfL/iv2kNtb28/tlqGmmV7zJ6E8l8MU1CVr+1CVfJJKeUjuqqksRgtWd7V3FVfW1uOq0xxRHV5rDut7iKdcJevaclKqcNWmllrPTK8T2ep7juCfJdm7aSf22LjX4SOMr3UY7h0yjC2my/mT7FIxrTjq7HB5R323tjdDK49UPW9/htSzPayx15Hw9jPP6pX92XqVlbWHiUZLRnKzXfm47y7uud9fM4dNO08vdM45azlPgfTO03NW7qjZW000s+B5T3vt/I3TwsRn9y/adPj+8Z6efRxZ9suKKtlDjw1HqdSlqtH2mISf0z4/7PqeLkZ6rXAflJSRUnSpariUU5VPD4CbEPIDCkpLKEzuhPUbbKl00LbZGc7JRSjOUHh8BwzkheH0IkuXgZip8kbZgzk1qCyuzbZEc6IyNmzBwGTJsycwBAEQAQQGQjRkJAQgEVSEIQCCAICCAQCEIRABCEBksVvEiAIFiceVlcd+Xza0+qGgrEpACAjbcVkDWBJ4HKdfNFSXtDOmgRpoAaAIggTQeGizZDDz0ZRH2C82rHVGnLr0OPNr8UM+OV4HKmXJLDIrlFvKKxDtTPmjhjXdGKlmOvaQ166cexHTV7KySxOSiuyP5i3FnNc9CzHVr0HCFUrViFbf+UtBbnZyo+6L5o9fAedjepLkb1Od79Os42uYsrnS+Weg+1VV30tRS5kPm526ui+1cGclTY9vbr24Zx8tjvecUUnBuL06HVbOzjB9OHoR72hTj5sFr19Bjqs5JJ9hbdjM9Oj3OzjNOUc8xzlVk9vLD4M9Mo5G4c2sZdS9ve5/Mg5QXN1Xac51jp1z9OY296TjZHXDTPcqLY31xnHqj5121dUJSqunPbXZ0b1rl6rodltbt5sHnkW4qfWmSl//ADxO265eOPZJRjYnGSUk+KeqZ8/997KGx3SdUeWMlzJLtzrg9dp742Vq/ecj6xmnFr4nOd9y225prkrIScZdGuDObTrdnb51FU/egizdt6tzFwthGafajku5NxXLbxhzrMG4pZ1Z3Rzrbzj/AMRuO77Hb3fP7X9VFj+1+jHbebWXeO2UnDy7odH29VldDswiXKPmtpwbjJYa4laUVI9b727rdv8AWpS5vmXb4nlHB4PufH3O45VSTa+2XsZuUVLiSyjkB2YNbg6nlaxLSkpLKJ2UHHleY/AzmCRkDZrJXZAsgciIjbOeol5jGSIyZ1UmQZMAOdoOQGQHLRoywgIMBAIyCA0AoATISDQgCCiIAQEEAQEIISjIhCMBAAIoQQGgHGixR0ZDbHXKWhVXE6eKjOC9DbhfTlhFm2twkViOsTKPMtOg5bea1ixvreJa8CxNeVJNcCOfTd9PLquA1nYxasgc/dVyPwOmM838G0RsRzegi5RNxeEUyzTLksi/EiWauW1WR+9prxOl2+1qnWpPLyPkoxshjCw0MW0bqslTL1Rxveus4wxbih7efg9UztdvZ5lcX4A3FKug116DDspOucqpceJzt2OsmV1jSksPgcXfRLbTVkM8vh09TtkCUVJYfBnKXHWxWotV0FJe0ad7t+Zc8VquPiio4y2NvN/658fA6qLUkmtUzX0n257ZXc8fLlxX+hn3dPk2afTLgON9X8tYrYfT1H6da3VaS4yWnqa1zw9dzxhvNrKmb+6D+3tSO22bsql5NvFfTL3keMbG2zu3epTTWvLJeDPob6kn7UZqmXfd20b6DUopT+WeNU/E5TZ93bW1yqsrlVfX9Tg3FSXvLHaelob9xtldiSfJZH6Zr/T7UTRXq7v29aw4eZ42fd/sklsNq1+4p/Ai5TKco/1FiS0fY/FFway4SXd9nOnXVRXhp80Vh6Hbrx4kgCBCCAoRw3efdMdwnZSuWzqlwl/1O5EdeerzUfNU4Srk4yTTXFMrs9833d1W9jquWfSS/aePbrYX7NvnjmPvR1X/AEPq8fLOvv7crHPsgZa4ldnqZVWitIuspyOdRWZCSshPPQjIhHMAAgGQQAEQEJkRAgAEQaEAQCEIQBEZNEUDQDRQAhCAAiEUYCAJgAARFBRtrBGOkI+bX4oqW4bB62s/lfsGdrDNRlytM1GLNjpLq+ePicy01xOthPmimNl9aw2uJ0uOPNy4Yh8i1bXh8RkL+3cVZHm4NnF3s1NTY4fbjPYPP8pdd9clBdgt3t/KxZXwX/Mj/trldBSXFaMxe/TU+P28+tplVJxkVT0vcbeN8Gvm6M87nXKtuL6GZ1rrZiAQhG3N6Ls7PMpj2rRmN3Xjlujxg9fQYu7rMTcH1O2eGsPVM8d9V657iOE1OMZLqhg3lbrlG6OmH9xbpfk2SqfB6w/IeJRU4uL4Mn03Wa5qyMZLqic5zaOVNk6JesfQ6Q510iKcI2RcZLKZz9Tls7PKnrCX0S7PA6UrW1Rui4y/+n2m5WcbnFTi01oy/wByV8t0q7PlWYZ6oa9lCcrFRLj0l2o9We0jGMZQX318H1fg/BkK5zvruxbmvzoL+pDs6ocO593/ADW3Sf11/bL2HVVzVkE+3ijzy6D7q30Lor+he+WWOEZM04PSjRk0ZUhCEEIQhFCAEQAEIRUIxKKmsSSa7GjYiyjgN33DRdmVL8qXZ8rPI7qXRZKEmm4vDwe/73eQ2lUpNrmx9q7WfPtknOUpPi238T6Pw9dX7rnTfJlSRZkVJHurkrMiJGRnmoyZNGTkAIQjIQAmQEIQiABAEKIBBAAjZgBBAEAmgCAIQBKNACaNIgCARxUAgEUEvbefLP1KBtPDNM2ad76l9S+AzHYbOqNkOaWo0bmjknLlWi/Qz5e1ksgbX75cjk0n2HRzohBxjFayeuddDiYy5Wmuh3e2n578zsWF+0x11XTnmfozbvZ+WuePDqjm+B6JYvOsVfRayOd3e0dX3R1j/oxK6WYd9lb51bjLXGj9BthL+Uvcfkkxq21rpsXY9GdIqVuK59vM+VmbMWOlQ0bvbK6OV9S/Ug2lsk/Js+qPDxR0Bw+q9H3Hk8ouLwwNHc73aeauaP1L9TkIxy+V6M9kuvFZiOqfJOMuxnp0Jc6Uu1Hl0o8r1O57vt56sPjH/Rx7jvxfwv7inzYprSUdYsmqnzxT4PqvEslby8T5l14r9p53pVtxF6WR+qGvqhxhJTipLqa4lamDhmPTOgRcNJZAdB3fT5tmXwjqRaeae74upc2k+KkuMWPO3sl+7t0nHr0mu1DokV7albHHBrg+qZtwtTxio5wuJS3W2hu6Z1T4SWj7H0Ziq1qXlWaSXB9JeKHQrJl2MpulQs+ur7JePLwftQ9ESilJyxq+JKEIQhECAEBQhCEEIHATPPt7vJzbgsxQaO+671q275U1JnF7nvWzGefGeiGK7FUXLGWznXlttnfji9/S303bdZdLmm2/UqNm2QM+xzzOY4VBIqSZOyqy2uSEiJWRHnoBk0A5ACEIyMiCIACCIgyIQgpCAEAgAEBBCEoQQiIEaAEoIRGjYrCEA4BBAEoIBCCuy7uacJR65yOkIKU7ovg8fqchs7fLtXjoerVd3WWLzYSjiUeHU83X29UmvLdztXS3j6WS7G/yp8r4SO8tozmE14Hnm420qJeHRmt1izHX0NSnbLxwXLknXJPsOa2NyTcZfN1OqayvA4/TtPcee3UTh92Pt7TpNhYpQceqH1wUocrWhxUoy2tvMuCfxR03Y55ldVfT5qTjpOOsWXKpSlBcyw+pHTdG6KlEtnB6JGjnN5tOf74fUv1OjEalxi8689a8+HZKPTtNbKflWpPTm0Y/bravPm1aSWrXaMdkfMSuhxWOaPY0d9lcMsrvDRRos82EZF48teqCaMhI02d/3ZHFOe1nn513dl2G636oJXchMo0beZBZXG1YfsfVEsU0sN58TYggBEIoQhCAQBCCEIQgENd+1rvWqw+1cR0AGnlW/wC6rVXKUWpKOp52z6Ywno+p4Z3rt4bfcSjDg9cdmeh7vg6y4z05JlORbkylI+s4q7KzJ2V2cLWUZGSGGcKMiEIwAIIjKsCNAIgCCIgyI0AoAghAyEIgEaAEBBAaRoI0I0aCJDKJkjUU3CEI8yAIQShCEIqiey9w96R5f5e1pP5G+vgeNBTwcrNblfUe72ivXNH6117Tzm6nOYzj8Rn7u/iC3bYhd/Uh2/Mj1eq3Z95R5ouMn2fMjhmOuvBbav5azVZix7h5ta5oPzYPo+K9D1TcdzVXQlFSazwz0Z5hKi7uu3yrlmEn9s+hftqLtd8LNOEusXxIrqVNcCayiu3itfeXEqfy1nDz549Fn4nN0NG3/oX4zozsSgttWo4eX4viXFokhViQJX51z8vXGScw2Iy27Zqfm18fmj0kh6EUrnqc7exx4Qs1j4PsOhK1sPMi116eDBVLmjrxWjCRaCA0YUTcZOLTWjWqIwhp6jtNwtxBPquKHY8n218tvYpdOq8D1GFkbIqSeUzThYsBAI05CIAigiAIAgCAIQhCARXnZCtZk8EO4vjtq3OXsXVvsR5lZ/M77WU1U39MIrml7eiDTpdz3tGtPkXDg2eRX3zvslOTy2TbnbXbex12zchvwfS+Hj8sVWZTkW2VJH0HFVZAyZkLPPRkjJDJxowEITAwA2AKyI0IDAgiIEAIgAIIAEI0IqAaCEBCCEqkaAbRuDSRZRHEtI6xTCIQjxMEAIChBAEqtACAgJPXbOqSlCTg+1MgETG9elbT+JdxViN0VbHt4SO7/wDId3d7VOmcuVy4KWjT8GfPQTHiuvTOWezs8i7/ALJ9JR6a9o4HC17+bjGFuZxi9G/qXtH176pLTLPPea9E6PpltLV6HKz7wk/pSQzzunZxbZnxq+Udg1bbJW1w+2K1cnjPoOVb5op9py22nW44snZPXSqL0Y/UyxKUeTk6qOSWLKcRACYdBM4XxCEACEINNBMhICdHsN15UuSX0t/A5o0VLHsyeTRzPd+582HJJ/dH9UdKaeawRCEVkRCAUIQhBCEIQHJ3d3y3dvPfOXJH6K4vT1bH2qiuhYhFR/52l4w2kGnm3f1KzVZ25TPNGemd+7iElXVFptavB5pI+x8H05//AFSkUZF+RRkeqsKjIiVmDy1EZkkMnNpgRoRkYEbMEGRGhYCMhNCI0yI0IyYwA2A0yyEISoIQiK0QRG8BQJBJEiR0hjSLiRCkXYo7xXKhAE+e4shEIoQQBKpACIgAhCAITIgrSLSZTLME5cNSGpQmAnacWsauUKTmlFyX9p2K2binZXzuS+bOc+DGvu9c8uVLXGc4PYttVy1fcsOXH9h0vE5jl5XXnlVnOn2rRovEO4qVG7aWilklPld8+NfT+PryhBEA4u4iAEKIQBIEIAiKt02ypmproepU3RugpR6nkZ0Gw3Pkz5X9Mv0ZpzsekiMpmjbzUggEVBAEACEIQFK+6NMMt+h5rdubLW22x336udjcovlX044HNMy7Sa5C181rIjUl98vUyfd+KZzHOqsinIvMpSO1clJmSVmTz1WDLJjDRxbxCI2bwRERGWMETIuMBEbImMAJcGSLjIsGzRFRANgNMWMBEEI0aCEut4BsRIagCRNgMSQ6xrGkXkiukXUjvGccUIQj5rzCAQihCCAqkEAgEIQgEIICIR0HdlsKt1Xz/S3yv0Zz5paFHtO97lhKrmo+qOXj3s64KW17qoor83ePHVRbwl6rtHDunvWN9Xl2P+pBaZ+ZHB94bu3cXS58rDwo9iPTzb9OTsZ99bbb5jt6U/8ALSKf6ZIKu9rt1OWnIljCX/OJ5q2O21ujTzSb9PFnbwjLqu8bXK2LX1LUlptVscrj1XYNlFcrM2WP6uC7EWJbdxfNW8S/Rnyflstez4ZZL/J2AVarefR6SXFFs8b3EEAQoiEIBACINEaAAg9I7v3HnQ5X9UdPYdEeTba90WKXTqu1HqkZKSTXBm3nsSiEI04kAQQAIIgMtJ8RuntaZ8a4jmZI28V712sdtuMxWIzWTlmtD1nv2nmphZjWDw/RnlbPsfD1sxDeypJF9oqSPTWVIxgnwZ6HnrUR4A0T4I2ji756QYNmiQEiEiZbZARLFckRvBIkRmRHgjaLTRCRuxnAcEmA4BiDBjBYwZwGbFc0kbwbRXOQMGjeAldsYwSYNokRqJgJE8VqDBMjtFxIkWY4MJEh6Y5OHaAWIasxJYZ8x40IggIogEIBCAEBCEIBCEwAEIhAbi3F5Tw0WpWubzJ5faUwnXnqxhai+Zpdp1+32UY4lPEn+hw52Gx3Wf6c3r0ZnvvrPTpzzLXVYNmTR8uvoRUsq59VpJcH+fgR12vPJZpL9H6DgRThGxYkskVKEav6lHTzIf8A9L8y7CyNizF5/wBhVkQBAEAhEaEIAgI7Xu3c6eXJ/wBv5HFG03F5WjQZr2RBOK2veXy2+yX5nYRmprKaa8Dbz2JQgCaYIARAIQhANu7q8+iyHbF49UeAv9T6PZ89XrFtn98v9nv+G+1NbKskXmVJH0auKYjTEjjW4JGyfBlnF6VdEqQETIhETRWaLzK7QSoSZIGCdIiRE0V8FxogwFJBwSJGsBUGDDLWCJoJivg0jeDZGMBI1gkSNYNOiLBIkElSNMkkTpAJkd5GUiNYAiU7uThYvDHK2vMeZe0q2V8jwO+3+6GGeSTXic2AvW18kikcbBkQRHMARNFJvXgGcHB4YEAgiAQDQSjIjQiDIhCA0ai2nlaGDaQV3+03KuWG/uX6j2eY4spknwfFM7fa7lXLD+pcUePrl6+etPJojNnF2Ioz28JPmWYS96JfCFNOb6+KVq7VpL4EsdzU+vK+yWg4kcq4z+qKfqFLKfB5NDe9nV8uYf2tox5V0Pptz/es/qih0ENPm3w+qtTXbF/sZtbuv5lKPrEYHM2VI3Vy4Ti/aWTIJcp3FtD+yXs4opACV2tXe3SyHtR0lW6pt+mS9p5OFGtY8XtGQnk1e6uq+mb9uv8Asfq+9ZL6458UXWLy7sAx194UWfNyvx0KW57321C0krJ9Ix/a+hv7c8PG63ENtVKcuzTxZ4LKXNJvtbfxHHdby3eT5pvTpFcENZ9P4uM9iJlZoskUj2VuKLQUjbNxWTlXSCkRtFpIxJGHZUSJcBSJ0iYqs0RMtNEDJYIkiZICRYigK7RFguSRDgYCkAspEeC4qDBnBZwRsmCvg0kawSJEQEjWCZIJrFQYNo2E1IxWiZGSVHeOVEQTEnyrJ0czfdXzrxQ2UPlnhnRJDJfXyPmRzsz28h1VC3U+Thpk5u+iVM3CXFHondNTnXO7x5Rw3mzjuYv31wZ5O7tZeOnQPYTnSrYPmWOHVDVZXKuTjJYaOu7o3GHKqT46o4o4jGB5rcbock5JSXBs6LvHu9puytadUcVH7XlrOOhFRzjytrsID0uGx228pU6/sk+ztOGv286J8s1w69GFNxbqjGT5X1K4QLVtMqnhlM7ehx3VLjPGVp4+pzF23nTLD1XRmdXDcAlZk0yCJXBx/YRIeqcXwdb4r6WGjltXHcQdc9WuDKdu3s20uaOqXUoR5tvZnVNcT0CuUbYZ4pnC+naK223Kvj4riOpzduzcZeZS+V9nRjlt9xG37X9s1xT4nnv8PTDqaMo2tTLYCL8NtdZwgx0j3Zc+LigObAdxDuqPzTb9C0u7KV7zCbHnbWSjLmXFJnqf/jKf8hst7qbX2S9j/MJrzOUK5cYL/noQ+XFfTKyHt/PJ0V+0spy5Rax8DkvLlPVyljsWh255vXpDrCyUfqnn1wWvPr95fEYPIh4v2s2qYL5Uen+v0mnt7mlfOiP+co9/4JjWq4r5V8DfKuxG/wCvV1ae+h8sZy9hC9zdL6YKP9z1+BkODrP/ADT91NQPnmvvk34LRCUIx4ImwLB6ufj55YZNGhHfEVjDLDRloxVUGSRC0TRRzxsUjMkW8EckTG9VUsEyQkibAxtXaKzRfkiBomKrpFgCRYSGIrMhSLrRhImKzgxjUscpkKiwQtFzBE0QVMEqRvBssjA4ESpCwaxrVc0awaSNSOdaSNBAdXOkUL3hJdpfGq180sdhKwdUJxUtDRZjFyaXa0vidK87q+4qX/L3Req59PgODXK2uw6/abeO3qUF6+rG3eU4fOlxPjW+3KvOt/sVuFzx0mv1PNE5U2J6pxZ7icl3hsPOzOtfd1XaGXQU2q+uM1wa/wDs5Hf925zZUvFxIe69x5cnTPTL08Gd+B5Hs91LaWY+Vv7kelW01buvXDTWkuo27zu+G4+6OIz/AEYzbPcT2s/IvzFcIt8Arn9ztJ7Sf3rMPeRVu27ilOL5oNaM9inGFsXGSTTXU4OymXd839rnt58Vx5AOb2kYzujGTlHm0zF4O0n3ZZLRXtrsksnK37fymrqnzQzlNdD1Gifm1Qn2oxjevNdx3fftVzvEo9Wlw8Sjdsrqq424TrlwlHVe09n9UmnxT6lLbbTyZyqjie3u+qp/I31j4GkeGYJYSdck0ejy7rhDc2bOzR2fdRZ/8Tjt5sbtlZyWxa8ej9GGoebKo7utWR+rBX2N3JLy5f8AGU9jKTsjX5ir5no3qsna7j+H97rZCdU2tcRym/2Hn/h2iUoW7aFuv0y6SXEzRK+cX/Qtbi+WXKs4ZO7ox+qM4f3RaOWWPRunvu+qFv2WyxL9Gej1baqr6YL1PJoWxeHGSeOxnqG03Ub4LX7lxMlPKWCQASuACCIoAgiIpn32FtrW8fSeJ40PYO9JS8jy4LmlY1GKPK7NvuoP7ttb7Fn/AEfR+DIaoBwZk3D6q7I+sGRedX7y9uh9bRMLAVOD4ST9psqIwkgiqiwEkERUeDRvAMEVC0ZaLODLRFUsEiQcE6M4opEUkWjDQxrVZImNJEoxdVmiBovtEOCLqBIlSNpEiIIGjCRbZjANRYI8FvBnAxdQYKzQ5YKrRMNVcEqibwTJFRjBHgt4MuJUVTSRvBtI0iJmCZkRpgBgzlt+I8WvEGMjeDz9t8uqwPuw273F8dPtg02+mnQZv/o9n2e2jRTFLsWfXtNd95P+3lOyBZBWRcSUJ8lzeeWRcJNPoQHabnbq1cy4/wCzjmsGmHH7/Zyli6nScNcLrgd9puFuK1L5uEl1TQ7HPW0/y9nn18H+8iuvivEqOgKV+2r3MOWa9vVehci1JJrgzYHNUuzay8u180Pls7PCR0WjXamaaUlhrKEljQBq/k6fuwsKXGPy+uCpsoy27nRLLSfNB/4v8joCNwTkpdUBMSxk4vK4kQQpb5/zVUZ8LqXzwl6cV7UdY6qe8ttHzIqSlFa9U/A5Mn21strlR1i3nHZ6GWnnHeXcl2ybnD+pXx5lxj6nddxd6efBbex/1I8G3xR29e6rtWJe1M4rfdxRsl/MbKaqtX3cvyv8jKuxW0jXuPPr+3n/AHkekvH1HhxjJaxT9Ucn3d3g7v6F8XVuIaOL4S/yizsCKZrO79pb9VMH44wMr7kpjLnostol/jLK+DO0EZsb1x/ld6U/TZRev8k4y+K0F/5DcVfv9nav8q2rF+mp2ITODlYd7bOejs8t9licf9j5C2uxZhOMvRpm501W6TrhL1imMM+59nJ80IOmXbVJw/0MV0Yjk/5He1fud45f42xUl8eJn+a39H73a+avepl/8XqMF+7795t4+7Gc3/pHRHBbfvCme8nKzmpfJGMFauXrlneJ5WVqu1G4E4p8UmVZ7aif1VVy9YouiOmsubn3RsJ8dvX7Fgbn3BsXwjOP9s2jthG/K/tHAS/h+j5bbl7clOX8Pe7uZr1imemANefX7XXk0u4Nyvp3Fb/ugxsn3T3jD/11Wf2yx/s9tEa/16XXgE9vuq/r21vsXN/ooSs5fqjZH+6DR9HEcoRlxSfqjf8Atf0a+dPOrfzol5ovqvie6z2W2s+qip/9qGyfc2wn/wCiC9Mo6T5p+mteNYJUemS/h7Zv6XbD0m/2lGX8PL5NzNeqTOn+vK64UR1ku4d0vpvrf90Wv9DZPunvGHyVWf2yx/s358/tdMxtE0trvIfVtbPVYZQlNw+uuyH90Gbll/K6sMyVlfW/mRYTT4NMrWiSIySoq6DRnBKwoCJojwWnwI0RUeCNoukTQFblJFElSJ0iCtymcF3BG0aRQwZLDRCysoWQkrIyihe9EhnkOFzzIp4PH27R69s+63d91rcV0XVncLaYWllnxHKOCc8XXV6+3hM/kXx+i9/9yTK9m53O31so82PvVPVf9r1OhEc2TDR3ntdw8Rs5Ze7P7ZfqHc7fnXPH9OpFu+769wnLli36HFeTft3/AEdxZX/hL7o/BlZXmsGRonu74P8ArVZ/zr1Xq1xLdW4qu+iafh1+HErK0korC0NCEUEJkAGhGQgEIAgAQRBRLMLpw4SZVEZU8rdRk05wjJrg8ao6CG6rmuOH4nDCIr0lNPg8mzzhTlHhJr2lyO6tj83xI07sJyUd/NcUmXI7+L4xYR0AhqW8qfVr2Ey3NL+dBV8BlST1TybyStKtlNVy5bIRmuySTGSPdqolzbe2dX+GeaHwfD2Fxb/buzy+fEvFYT9GPJFVFZy4VmIt/BlsrW1Rui4yWhySst2kvKcm8arPVFR24Rhr3sZYUlgelJS4NMrKQQAkCEAICEAQCEEQAEIJVYwE0ZKAZaT4pM0EKbZ7PbWfXTXL1ihit7k2NnCvy/7G4nXiNS2fkeZWfw9j9zuZx8JrmX5jPZ3T3hVwVdy/xfLL9T2UR1/06/a6+fbJWUvF1Ntfqm18USQshP6ZJnvTino0n6nN7jujZbjV1KEveh9r/Q7z5f4XXmLMI6K7uLc1pui+M17liw/xHJqUoyddkeWceKymvij0TqV004AwSJaBOrbGCZIOCVIyiLBG0W8ETQDcyqy7JFRmkVmYwSEE3iL9DQYZPLZC3hGxutep8/p13xj65RMQomPE8AiNGSAjZuNurl2SHMBpHndlbg3FjLds6bXnHJL3ofa/0PQd8vtRyRWXOZ3e24r+Yh2rSaX7Rxp3VV/0yxLrGWkl7GOZxve8UowkklLP1Lj8eJUdeIpbVt0xbeX4l0oIgBICIQgCIAgoiAIAgEAitBEIikIQgNZEZCFXqb5VPw7C3ud6ppVwerX3eHgMo1bf67v7gHGUIzWGv+h0fd+5f7ib1j9LfVf9BhKz03G2a98yr1MaN5tvPhlfXDWL/YO4iNPOVLmX+12MmhZOvWMsEdmm4u/uImVHUVb5PSax4j/GSktHk83HXat861YZdsEwjQUQBEQIQhAAIhFCMhEABBARSEIBQRAI5fSyCKy2FK5pyUV4s4m/vtaxog7H7z0icXv5SluWpNtZ4N5AennnW8S3bjdbn95dJL3IfavzK1dUYrRfmy1+bJke6THQEiRI2gnRosEuBImMohwQNF1lVgN80UGOUijI2qo0N24eIDoxm3P0lv0yZW8IaZPLHCzh7BrPndJ3fT//2Q=="

---The picture as an asset, or nil where the executor cannot make one.
---@return string?
function Gui.backgroundAsset()
	if not (getcustomasset and writefile and isfile) then
		return nil
	end

	local ok, asset = pcall(function()
		for _, name in ipairs({ "background.png", "background.jpg" }) do
			local own = CONFIG_FOLDER .. "/" .. name
			if isfile(own) then
				return getcustomasset(own)
			end
		end

		local decode = base64decode or (crypt and crypt.base64decode)
		if not decode then
			return nil
		end

		if isfolder and makefolder and not isfolder(CONFIG_FOLDER) then
			makefolder(CONFIG_FOLDER)
		end

		local path = CONFIG_FOLDER .. "/background_default.jpg"
		if not isfile(path) then
			writefile(path, decode(Gui.BACKGROUND))
		end

		return getcustomasset(path)
	end)

	return ok and asset or nil
end

---Apply Background dim and Panel transparency.
function Gui.applyLook()
	if Gui.dimmer then
		Gui.dimmer.BackgroundTransparency = 1 - Settings.bgDim / 100
	end

	for _, card in ipairs(Gui.cards or {}) do
		card.BackgroundTransparency = Settings.panelAlpha / 100
	end
end

---Build the window.
function Gui.build()
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local width = math.clamp(viewport.X - 40, 560, 780)
	local height = math.clamp(viewport.Y - 110, 320, 430)

	Gui.gui = create("ScreenGui", { Name = "Owera", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 100 })
	Gui.gui.Parent = (gethui and gethui()) or coreGui

	Gui.window = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 26),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = true,
	}, Gui.gui)
	corner(Gui.window, 12)
	create("UIGradient", {
		Rotation = 125,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 34, 96)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(20, 14, 34)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 8, 16)),
		}),
	}, Gui.window)
	Gui.scale = create("UIScale", { Scale = 1 }, Gui.window)

	local asset = Gui.backgroundAsset()
	if asset then
		local picture = create("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = asset,
			ScaleType = Enum.ScaleType.Crop,
			BorderSizePixel = 0,
		}, Gui.window)
		corner(picture, 12)
	end

	Gui.dimmer = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, Gui.window)
	corner(Gui.dimmer, 12)
	Gui.applyLook()

	-- The tabs stand in a column on the left, on a shade that fades out into the page.
	local sideWidth = 150
	Gui.sideWidth = sideWidth
	local side = create("Frame", { Size = UDim2.new(0, sideWidth + 40, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, Gui.window)
	corner(side, 12)
	create("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.78, 0.55), NumberSequenceKeypoint.new(1, 1) }) }, side)
	local wordmark = label(side, {
		Position = UDim2.fromOffset(20, 14),
		Size = UDim2.fromOffset(110, 30),
		Text = "Owera",
		TextColor3 = COLORS.ink,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
	})
	create("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 170, 255)) }, wordmark)

	-- The header holds the close button, and drags the window.
	local header = create("Frame", { Position = UDim2.fromOffset(sideWidth, 0), Size = UDim2.new(1, -sideWidth, 0, 44), BackgroundTransparency = 1, BorderSizePixel = 0, Active = true }, Gui.window)

	local closeButton = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(24, 24),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "x",
		TextColor3 = COLORS.dim,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		AutoButtonColor = false,
	}, header)
	connect(closeButton.MouseButton1Click, function()
		Gui.setOpen(false)
	end)
	hover(closeButton, closeButton, COLORS.dim, Color3.fromRGB(240, 110, 120), "TextColor3")
	connect(header.InputBegan, function(input)
		if isPointer(input) then
			local start = input.Position
			local origin = Gui.window.Position
			Gui.beginDrag(input, function(position)
				local moved = position - start
				Gui.window.Position = UDim2.new(origin.X.Scale, origin.X.Offset + moved.X, origin.Y.Scale, origin.Y.Offset + moved.Y)
			end)
		end
	end)

	Gui.tabBar = create("Frame", {
		Position = UDim2.fromOffset(8, 60),
		Size = UDim2.new(0, sideWidth - 16, 1, -72),
		BackgroundTransparency = 1,
	}, Gui.window)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, Gui.tabBar)

	-- The footer names the tab and carries the version.
	local footer = create("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, sideWidth, 1, 0), Size = UDim2.new(1, -sideWidth, 0, 24), BackgroundTransparency = 1 }, Gui.window)
	Gui.footer = label(footer, { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.5, 0, 1, 0), Text = "", TextColor3 = COLORS.accent, TextSize = 11 })
	label(footer, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
		Text = "v" .. VERSION,
		TextColor3 = COLORS.dim,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = 11,
	})

	-- Combat.
	local studs = function(value)
		return value .. " studs"
	end
	local milliseconds = function(value)
		return value .. " ms"
	end

	local combat = Gui.addTab("Combat")

	-- Auto Block: its switches, then every slider in one settings panel.
	Gui.heading(combat, "Auto Block", 1)
	local main = Gui.panel(combat, "Options", 1)
	Gui.toggle(main, "Auto Block", "Block an enemy's move the moment it shows", "autoBlock")
	Gui.keybind(main, "Toggle key", nil, "keyAutoBlock")
	Gui.toggle(main, "Markers", "Answer what the game puts on a fighter", "markers")
	Gui.toggle(main, "M1 after block", "Answer a block once the swing ends", "autoM1")
	Gui.toggle(main, "Face attacker", "Turn toward the enemy while blocking", "faceAttacker")
	Gui.toggle(main, "Ping compensation", "Judge ranges where the enemy will be when its hit lands", "lagComp")
	Gui.toggle(main, "Barrage block", "Hold block through a barrage", "barrageBlock")
	Gui.toggle(main, "Dash predict", "Block dashes coming at you", "dashPredict")

	local ranges = Gui.panel(combat, "Settings", 1)
	Gui.slider(ranges, "Block range", "Any M1 inside it is blocked", "blockRange", 5, 20, 1, studs)
	Gui.slider(ranges, "Chase range", "M1s from enemies coming at you", "chaseRange", 9, 30, 1, studs)
	Gui.slider(ranges, "Hold", "How long block stays up for an M1", "blockHold", 100, 500, 10, milliseconds)
	Gui.slider(ranges, "Ping lead cap", "The furthest ahead ping compensation looks", "lagMax", 0, 200, 10, milliseconds)

	-- Consecutive Block.
	Gui.heading(combat, "Consecutive Block", 1)
	local consec = Gui.panel(combat, "Options", 1)
	Gui.toggle(consec, "Consecutive Block", "Block while a set of punches lasts, let go when it ends", "consecBlock")
	Gui.slider(consec, "Block chance", "Chance to answer a set of punches", "consecChance", 0, 100, 5, function(value)
		return value .. "%"
	end)
	Gui.slider(consec, "Fixed range", "Block only while the punches are this close", "consecRange", 4, 20, 1, studs)

	-- Side Dash M1: the switch, then Close and Far in one panel. Each mode keeps its own settings; the buttons
	-- only choose which of the two is shown.
	Gui.heading(combat, "Side Dash M1", 2)
	local side = Gui.panel(combat, "Options", 2)
	Gui.toggle(side, "Side Dash M1", "M1 a side dash the moment it starts, close or far", "sideM1")
	Gui.keybind(side, "Toggle key", nil, "keySideM1")

	local modes = Gui.panel(combat, "Modes", 2)
	local closeBody, farBody
	local pickMode = Gui.segment(modes, { "Close", "Far" }, function(index)
		closeBody.Visible = index == 1
		farBody.Visible = index == 2
	end)

	local function modeBody()
		local body = create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(modes) }, modes)
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, body)
		return body
	end

	closeBody = modeBody()
	Gui.toggle(closeBody, "Close mode", "Any side dash this near is answered, aimed or not", "closeMode")
	Gui.slider(closeBody, "Close range", "How near counts as close", "closeRange", 3, 40, 1, studs)
	Gui.slider(closeBody, "Close delay", "Wait before the M1, 0 is the same frame", "closeDelay", 0, 300, 10, milliseconds)

	farBody = modeBody()
	Gui.toggle(farBody, "Far mode", "A side dash coming your way from further off", "farMode")
	Gui.slider(farBody, "Far range", "How far off a dash is answered", "farRange", 10, 60, 1, studs)
	Gui.slider(farBody, "Far delay", "Wait before the M1, 0 is the same frame", "farDelay", 0, 300, 10, milliseconds)
	pickMode(1)

	-- Shove M1.
	Gui.heading(combat, "Shove M1", 2)
	local shove = Gui.panel(combat, "Options", 2)
	Gui.toggle(shove, "Shove M1", "M1 a shove the moment it starts at you", "shoveM1")
	Gui.slider(shove, "Delay", "Wait before the M1", "shoveDelay", 50, 400, 10, milliseconds)

	-- BDC M1.
	Gui.heading(combat, "BDC M1", 2)
	local bdc = Gui.panel(combat, "Options", 2)
	Gui.toggle(bdc, "BDC M1", "M1 the moment a backdash cancel starts", "bdcM1")
	Gui.keybind(bdc, "Toggle key", nil, "keyBdcM1")
	Gui.slider(bdc, "Reach", "M1 only when the enemy will be this close as it lands", "bdcReach", 4, 30, 1, studs)

	-- Comp.
	local tenths = function(value)
		return string.format("%.1f s", value / 10)
	end

	local compTab = Gui.addTab("Comp")
	local loopV2 = Gui.panel(compTab, "Loop Dash V2", 1)
	Gui.toggle(loopV2, "Loop Dash V2", "After your uppercut, jump, dash and lock onto the nearest enemy", "loopV2")
	Gui.toggle(loopV2, "Jump assist", "A higher, surer jump", "loopV2Jump")
	Gui.slider(loopV2, "Jump height", nil, "loopV2JumpHeight", 10, 100, 1, function(value)
		return tostring(value)
	end)

	local loopTiming = Gui.panel(compTab, "Loop Dash timing", 2)
	Gui.slider(loopTiming, "Delay", "Wait after the uppercut", "loopV2Delay", 0, 10, 1, tenths)
	Gui.slider(loopTiming, "First flick delay", "Wait between the dash and the lock", "loopV2Flick", 0, 10, 1, tenths)
	Gui.slider(loopTiming, "Smoothness", "How fast the turn toward the enemy is", "loopV2Smooth", 1, 1000, 10, function(value)
		return tostring(value)
	end)

	-- Timings: the side dash log, nothing else.
	local timings = Gui.addTab("Timings", true)
	local logBody = Gui.panel(timings, "Side Dash log", 1)
	Gui.toggle(logBody, "Log side dash timings", "One line per side dash: decide, send, hit and ping", "timingLog")

	local function redrawLog() end
	Gui.buttons(logBody, {
		{ "Copy", function()
			if #Timing.lines == 0 then
				Gui.notify("Nothing to copy")
			elseif setclipboard then
				setclipboard(table.concat(Timing.lines, "\n"))
				Gui.notify("Copied " .. #Timing.lines .. " lines")
			else
				Gui.notify("No clipboard here")
			end
		end },
		{ "Clear", function()
			table.clear(Timing.lines)
			redrawLog()
			Gui.notify("Log cleared")
		end },
	})

	local viewRow = create("Frame", { Size = UDim2.new(1, 0, 0, 190), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(logBody) }, logBody)
	create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 6) }, viewRow)
	local logBox = create("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = COLORS.field,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = COLORS.line,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, viewRow)
	corner(logBox, 6)
	local logText = label(logBox, {
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.new(1, -16, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.Code,
		TextSize = 11,
	})

	redrawLog = function()
		if #Timing.lines == 0 then
			logText.Text = "No timings yet. Turn the log on and side dash an enemy."
			logText.TextColor3 = COLORS.dim
			return
		end

		logText.Text = table.concat(Timing.lines, "\n")
		logText.TextColor3 = COLORS.text
		task.defer(function()
			logBox.CanvasPosition = Vector2.new(0, logBox.AbsoluteCanvasSize.Y)
		end)
	end

	Timing.onChange = redrawLog
	redrawLog()

	-- Whitelist: players the features ignore.
	local whitelist = Gui.addTab("Whitelist")

	local friendBody = Gui.panel(whitelist, "Friends", 1)
	Gui.toggle(friendBody, "Friend check", "Ignore everyone on your friends list", "whitelistFriends")
	Gui.stat(friendBody, "Ignored now", function()
		local count = 0
		for _, player in ipairs(playersService:GetPlayers()) do
			if player ~= localPlayer and Whitelist.has(player) then
				count = count + 1
			end
		end

		return tostring(count)
	end)

	local listBody = Gui.panel(whitelist, "Players in server", 2)
	local emptyNote = label(listBody, {
		Size = UDim2.new(1, 0, 0, 38),
		Text = "No other players",
		TextColor3 = COLORS.dim,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 2,
	})

	local playerRows = {}
	local shownSignature = nil

	---Redraw every tick from the list: ticked when the player is ignored.
	local function paintRows()
		for _, refresh in ipairs(playerRows) do
			refresh()
		end
	end

	---One row per other player: the display name, the username under it, and a tick beside it.
	local function rebuildPlayers()
		for _, child in ipairs(listBody:GetChildren()) do
			if child:IsA("Frame") and child.LayoutOrder > 1 then
				child:Destroy()
			end
		end

		table.clear(playerRows)
		Gui.orders[listBody] = 1

		local players = {}
		for _, player in ipairs(playersService:GetPlayers()) do
			if player ~= localPlayer then
				table.insert(players, player)
			end
		end

		table.sort(players, function(a, b)
			return string.lower(a.DisplayName) < string.lower(b.DisplayName)
		end)

		emptyNote.Visible = #players == 0
		emptyNote.LayoutOrder = 2
		Gui.orders[listBody] = 2
		for _, player in ipairs(players) do
			local friend = Whitelist.friends[player.UserId] == true
			local refresh = Gui.check(listBody, player.DisplayName, "@" .. player.Name .. (friend and "  -  friend" or ""), function()
				return Whitelist.has(player)
			end, function()
				Gui.set("whitelist", Whitelist.listFor(player, not Whitelist.manual(player)))
			end)

			table.insert(playerRows, refresh)
		end
	end

	---Rebuild the list when someone joins, leaves or turns out to be a friend; otherwise only redraw the ticks.
	function Whitelist.redraw()
		local parts = {}
		for _, player in ipairs(playersService:GetPlayers()) do
			if player ~= localPlayer then
				table.insert(parts, player.UserId .. (Whitelist.friends[player.UserId] and "f" or ""))
			end
		end

		table.sort(parts)
		local signature = table.concat(parts, ",")
		if signature ~= shownSignature then
			shownSignature = signature
			rebuildPlayers()
		else
			paintRows()
		end
	end

	Gui.bindRefresh("whitelist", paintRows)
	Gui.bindRefresh("whitelistFriends", paintRows)
	Whitelist.redraw()

	-- Settings.
	local settings = Gui.addTab("Settings")
	local menu = Gui.panel(settings, "Menu", 1)
	Gui.keybind(menu, "Menu key", nil, "keyMenu")
	local confirming = false
	Gui.button(menu, "Reset all settings", function(button)
		if not confirming then
			confirming = true
			button.Text = "Press again to reset"
			task.delay(3, function()
				confirming = false
				button.Text = "Reset all settings"
			end)

			return
		end

		confirming = false
		button.Text = "Reset all settings"
		for key, value in pairs(DEFAULTS) do
			Gui.set(key, value)
		end

		Gui.notify("Settings reset")
	end)
	local appearance = Gui.panel(settings, "Appearance", 2)
	local percent = function(value)
		return value .. "%"
	end
	Gui.slider(appearance, "Background dim", "How dark the picture behind the window is", "bgDim", 0, 100, 1, percent)
	Gui.slider(appearance, "Panel transparency", "How see-through the cards are", "panelAlpha", 0, 100, 1, percent)
	Gui.bindRefresh("bgDim", Gui.applyLook)
	Gui.bindRefresh("panelAlpha", Gui.applyLook)
	local about = Gui.panel(settings, "About", 2)
	Gui.stat(about, "Version", function()
		return VERSION
	end)

	Gui.select("Combat")

	-- The button that opens the menu on a touch screen.
	local opener = create("TextButton", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = COLORS.bg,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Text = "O",
		TextColor3 = COLORS.accent,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		AutoButtonColor = false,
	}, Gui.gui)
	corner(opener, 20)
	local openerEdge = outline(opener, COLORS.accent, 1)
	openerEdge.Transparency = 1
	connect(opener.MouseEnter, function()
		ease(openerEdge, { Transparency = 0 })
	end)
	connect(opener.MouseLeave, function()
		ease(openerEdge, { Transparency = 1 })
	end)
	connect(opener.MouseButton1Click, function()
		Gui.setOpen(not Gui.window.Visible)
	end)
end

---Keep the status card and the live values up to date.
---@param now number
function Gui.tick(now)
	if not Gui.window or now - (Gui.tickAt or 0) < 0.25 then
		return
	end

	Gui.tickAt = now
	for _, item in ipairs(Gui.stats) do
		item.label.Text = item.read()
	end
end

-- Keys.

---The key a setting names, or nil.
---@param name string
---@return Enum.KeyCode?
local function keyOf(name)
	local value = Settings[name]
	if value == "None" then
		return nil
	end

	return Config.keys[value]
end

---The one input listener: rebinding, the menu key and the auto block key.
local function onInput(input, processed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end

	if Gui.capture then
		Gui.capture(input.KeyCode)
		return
	end

	if processed or userInputService:GetFocusedTextBox() then
		return
	end

	if input.KeyCode == keyOf("keyMenu") then
		Gui.setOpen(not Gui.window.Visible)
	elseif input.KeyCode == keyOf("keyAutoBlock") then
		Gui.set("autoBlock", not Settings.autoBlock)
		Gui.notify("Auto Block " .. (Settings.autoBlock and "on" or "off"))
	elseif input.KeyCode == keyOf("keySideM1") then
		Gui.set("sideM1", not Settings.sideM1)
		Gui.notify("Side Dash M1 " .. (Settings.sideM1 and "on" or "off"))
	elseif input.KeyCode == keyOf("keyBdcM1") then
		Gui.set("bdcM1", not Settings.bdcM1)
		Gui.notify("BDC M1 " .. (Settings.bdcM1 and "on" or "off"))
	end
end

-- Comp: Loop Dash V2.

-- The animation that starts the dash, and the one an enemy plays while it blocks.
local COMP_UPPERCUT_ID = "10503381238"
local COMP_BLOCK_ID = "10471478869"

-- Loop Dash V2: how long it locks on, how far it looks for an enemy, how long it rests, the jump's debounce.
local LOOP_LOCK = 1.5
local LOOP_RADIUS = 50
local LOOP_REST = 1
local LOOP_JUMP_DEBOUNCE = 0.18

-- The dash press.
local COMP_DASH = { Dash = Enum.KeyCode.W, Key = Enum.KeyCode.Q, Goal = "KeyPress" }

local Comp = {
	off = true,
	animation = nil,
	added = nil,
	checker = nil,
	blocked = false,
	-- run identifies the one current loop dash; rotation is the AutoRotate value it has to give back.
	loop = { busy = false, jumpReady = true, lock = nil, run = 0, rotation = nil },
}

---Your character's parts, or nil while one is missing.
---@return Model?, Humanoid?, BasePart?
function Comp.parts()
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return character, humanoid, root
	end

	return nil
end

---Whether an animation id is playing on a humanoid.
---@param humanoid Humanoid
---@param id string
---@return boolean
function Comp.plays(humanoid, id)
	local source = humanoid:FindFirstChildOfClass("Animator") or humanoid
	local ok, tracks = pcall(source.GetPlayingAnimationTracks, source)
	if not ok then
		return false
	end

	for _, track in ipairs(tracks) do
		local animation = track.Animation
		if animation and string.find(animation.AnimationId, id, 1, true) then
			return true
		end
	end

	return false
end

---Whether any other fighter is blocking right now. Loop Dash V2 stands down while one is.
---@return boolean
function Comp.scanBlock()
	local live = workspace:FindFirstChild("Live")
	if not live then
		return false
	end

	for _, model in ipairs(live:GetChildren()) do
		if model:IsA("Model") and model ~= localPlayer.Character then
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 and Comp.plays(humanoid, COMP_BLOCK_ID) then
				return true
			end
		end
	end

	return false
end

---The nearest player or dummy in range, not whitelisted.
---@param radius number
---@return BasePart?
function Comp.nearest(radius)
	local live = workspace:FindFirstChild("Live")
	local _, _, root = Comp.parts()
	if not (live and root) then
		return nil
	end

	local best, bestDistance = nil, radius
	for _, model in ipairs(live:GetChildren()) do
		local target = model:IsA("Model") and model ~= localPlayer.Character and model:FindFirstChild("HumanoidRootPart")
		local humanoid = target and model:FindFirstChildOfClass("Humanoid")
		local isFighter = humanoid and (model.Name == "Weakest Dummy" or playersService:GetPlayerFromCharacter(model) ~= nil)
		if isFighter and humanoid.Health > 0 and not Whitelist.hasModel(model) then
			local distance = (target.Position - root.Position).Magnitude
			if distance <= bestDistance then
				best, bestDistance = target, distance
			end
		end
	end

	return best
end

---Wait, a frame at a time, while a condition holds. Returns false the moment it stops holding.
---@param seconds number
---@param holds function
---@return boolean
function Comp.wait(seconds, holds)
	local startAt = os.clock()
	while os.clock() - startAt < seconds do
		if not holds() then
			return false
		end

		runService.Heartbeat:Wait()
	end

	return holds()
end

-- The render step the lock-on runs in: just after the camera script, which in shift lock turns the character to the
-- camera every frame and would otherwise undo the turn.
local LOCK_STEP = "OweraLoopLock"

---Whether shift lock is on: the mouse is held in the middle of the screen.
---@return boolean
local function shiftLocked()
	return userInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
end

---Turn an angle into the shortest way round.
---@param angle number
---@return number
local function wrapAngle(angle)
	return math.atan2(math.sin(angle), math.cos(angle))
end

---Turn the root toward a part on the flat, easing by how smooth the setting is. In shift lock the camera is turned the
---same way, since the camera is what the character follows there. Runs until the time is up, the part is gone, or the
---dash is switched off or blocked. The returned function stops it.
---@param target BasePart
---@param seconds number
---@param alphaOf function Takes the frame time, gives how much of the turn to take.
---@param enabled function
---@return function
function Comp.lockOn(target, seconds, alphaOf, enabled)
	local _, _, root = Comp.parts()
	if not root or seconds <= 0 then
		return function() end
	end

	local startAt = os.clock()
	local bound = true

	local function stop()
		if bound then
			bound = false
			pcall(runService.UnbindFromRenderStep, runService, LOCK_STEP)
		end
	end

	pcall(runService.UnbindFromRenderStep, runService, LOCK_STEP)
	runService:BindToRenderStep(LOCK_STEP, Enum.RenderPriority.Camera.Value + 1, function(dt)
		if not (enabled() and not Comp.blocked and target.Parent and root.Parent) or os.clock() - startAt >= seconds then
			stop()
			return
		end

		local position = root.Position
		local aim = Vector3.new(target.Position.X, position.Y, target.Position.Z)
		if (aim - position).Magnitude < 0.001 then
			return
		end

		local goal = CFrame.new(position, aim)
		local alpha = alphaOf(dt)

		local camera = workspace.CurrentCamera
		if camera and shiftLocked() then
			local look = camera.CFrame.LookVector
			local turn = wrapAngle(math.atan2(-(aim.X - position.X), -(aim.Z - position.Z)) - math.atan2(-look.X, -look.Z))
			local pivot = CFrame.new(position)
			camera.CFrame = pivot * CFrame.Angles(0, turn * math.min(alpha, 1), 0) * pivot:Inverse() * camera.CFrame
		end

		if alpha >= 0.999999 then
			root.CFrame = goal
		else
			local mixed = root.CFrame:Lerp(goal, alpha)
			root.CFrame = CFrame.new(position) * CFrame.fromMatrix(Vector3.new(), mixed.RightVector, mixed.UpVector)
		end
	end)

	return stop
end

-- Loop Dash V2.

---How much of the turn one frame takes.
---@param dt number
---@return number
local function loopAlpha(dt)
	local smooth = math.clamp(Settings.loopV2Smooth, 1, 10000)
	if smooth >= 1000 then
		return 1
	end

	return math.clamp(1 - math.exp(-0.02 * smooth * dt), 0, 1)
end

---Jump as high as the setting says: a jump, and the speed on top of it.
---@param humanoid Humanoid
---@param root BasePart
function Comp.assistJump(humanoid, root)
	if not Comp.loop.jumpReady then
		return
	end

	Comp.loop.jumpReady = false
	pcall(function()
		humanoid.PlatformStand = false
		humanoid.Jump = true
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, Settings.loopV2JumpHeight, velocity.Z)
	end)

	task.delay(LOOP_JUMP_DEBOUNCE, function()
		Comp.loop.jumpReady = true
	end)
end

---Give back the AutoRotate value the loop dash took. While Face holds rotation, Face gives it back instead.
function Comp.restoreRotation()
	local held = Comp.loop.rotation
	Comp.loop.rotation = nil
	if not held or not held.humanoid.Parent then
		return
	end

	if Face.restore then
		Face.was = held.value
	else
		held.humanoid.AutoRotate = held.value
	end
end

---End the current loop dash now. Its thread sees a stale run number and touches nothing more.
function Comp.cancel()
	local loop = Comp.loop
	loop.run += 1
	loop.busy = false
	if loop.lock then
		loop.lock()
		loop.lock = nil
	end

	Comp.restoreRotation()
end

---The whole Loop Dash V2: after the uppercut, wait, jump, dash, then lock on to the nearest enemy.
function Comp.runLoop()
	local loop = Comp.loop
	local character = localPlayer.Character
	if Comp.off or loop.busy or not character or not Settings.loopV2 or Comp.blocked then
		return
	end

	loop.busy = true
	loop.run += 1
	local run = loop.run

	local function live()
		if run ~= loop.run or Comp.off or not Settings.loopV2 or Comp.blocked or localPlayer.Character ~= character then
			return false
		end

		local _, humanoid = Comp.parts()
		return humanoid ~= nil
	end

	local ok, err = xpcall(function()
		if not live() or not Comp.wait(Settings.loopV2Delay / 10, live) then
			return
		end

		local _, humanoid, root = Comp.parts()
		if not humanoid then
			return
		end

		local value = humanoid.AutoRotate
		if Face.restore then
			value = Face.was
		end

		loop.rotation = { humanoid = humanoid, value = value }
		humanoid.AutoRotate = false

		if Settings.loopV2Jump then
			Comp.assistJump(humanoid, root)
		else
			humanoid.Jump = true
			humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		end

		send(COMP_DASH)
		if not Comp.wait(Settings.loopV2Flick / 10, live) then
			return
		end

		local target = Comp.nearest(LOOP_RADIUS)
		if target then
			loop.lock = Comp.lockOn(target, LOOP_LOCK, loopAlpha, live)
		end

		-- The character stays unturned by the game for as long as the lock holds.
		Comp.wait(math.max(LOOP_LOCK, 1.2), live)
	end, debug.traceback)

	if not ok then
		warn("[owera] loop dash v2: " .. tostring(err))
	end

	-- Cancelled: cancel() has cleaned up, and the shared state may belong to a newer run.
	if run ~= loop.run then
		return
	end

	if loop.lock then
		loop.lock()
		loop.lock = nil
	end

	Comp.restoreRotation()
	task.delay(LOOP_REST, function()
		if run == loop.run then
			loop.busy = false
		end
	end)
end

---Listen to the animations of the current character.
---@param character Model
local function compHook(character)
	if Comp.animation then
		Comp.animation:Disconnect()
		Comp.animation = nil
	end

	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or Comp.off or localPlayer.Character ~= character then
		return
	end

	-- A second hook may have connected while this one waited.
	if Comp.animation then
		Comp.animation:Disconnect()
	end

	Comp.animation = humanoid.AnimationPlayed:Connect(function(track)
		if localPlayer.Character ~= character then
			return
		end

		local animation = track.Animation
		local id = animation and animation.AnimationId
		if not id then
			return
		end

		if Settings.loopV2 and string.find(id, COMP_UPPERCUT_ID, 1, true) then
			task.spawn(Comp.runLoop)
		end
	end)
end

---Start the features.
function Comp.start()
	Comp.off = false

	Comp.added = localPlayer.CharacterAdded:Connect(function(character)
		Comp.cancel()
		-- Our own model can reach the fighter list before Player.Character names it.
		Enemies.remove(character)
		task.spawn(compHook, character)
	end)

	if localPlayer.Character then
		task.spawn(compHook, localPlayer.Character)
	end

	-- Whether another fighter is blocking, a few times a second.
	local elapsed = 0
	Comp.checker = runService.Heartbeat:Connect(function(dt)
		if not Settings.loopV2 then
			Comp.blocked = false
			return
		end

		elapsed += dt
		if elapsed >= 0.12 then
			elapsed = 0
			Owera.guard("block scan", function()
				Comp.blocked = Comp.scanBlock()
			end)
		end
	end)

end

---Stop the features and give back what they held.
function Comp.reset()
	Comp.off = true

	for _, key in ipairs({ "animation", "added", "checker" }) do
		if Comp[key] then
			Comp[key]:Disconnect()
			Comp[key] = nil
		end
	end

	Comp.cancel()
	Comp.blocked = false
end

-- Lifecycle.

---Everything happens once a frame.
---@param dt number
local function onHeartbeat(dt)
	local now = os.clock()
	Owera.guard("auto block", function()
		AutoBlock.step(now, getSelf())
	end)
	Owera.guard("gui", Gui.tick, now)
end

---The only place Side Dash M1 and BDC M1 are stepped: once a frame, before physics, so a dash is answered early.
---Face also turns here, ahead of physics, as well as on Heartbeat; setting the same facing twice is harmless.
---@param dt number
local function onPreSimulation(dt)
	local now = os.clock()
	local myPos = getSelf()
	Owera.guard("side dash", SideDash.step, now, myPos)
	Owera.guard("bdc", Bdc.step, now, myPos)
	if Settings.sideM1 or Settings.bdcM1 then
		Owera.guard("face", Face.step, now)
	end
end

---Let go of everything and remove the script. Each step is isolated so one failure cannot leave the rest running.
function Owera.detach()
	if Owera.detached then
		return
	end

	Owera.detached = true
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end

	table.clear(connections)
	for model in pairs(Enemies.byModel) do
		Owera.guard("detach enemy", Enemies.remove, model)
	end

	Owera.guard("detach auto block", AutoBlock.reset)
	Owera.guard("detach face", Face.stop)
	Owera.guard("detach block", Block.reset)
	Owera.guard("detach comp", Comp.reset)
	Owera.guard("detach config", Config.save)
	Config.closed = true
	if Gui.gui then
		Gui.gui:Destroy()
	end

	if shared.Owera == Owera then
		shared.Owera = nil
	end
end

---Start the script.
local function initialize()
	Config.load()
	Gui.build()

	-- Gui.build connects its own listeners; the rest of the connections follow.
	connect(userInputService.InputChanged, function(input)
		if Gui.dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			Gui.dragging(input.Position)
		end
	end)
	connect(userInputService.InputEnded, function(input)
		if isPointer(input) then
			Gui.dragging = nil
		end
	end)
	connect(userInputService.InputBegan, onInput)
	connect(runService.PreSimulation, onPreSimulation)
	connect(runService.Heartbeat, onHeartbeat)
	connect(localPlayer.CharacterRemoving, function()
		Owera.guard("respawn comp", Comp.cancel)
		Owera.guard("respawn auto block", AutoBlock.reset)
	end)

	Whitelist.start()
	Enemies.start()
	Comp.start()
	shared.Owera = Owera
	Gui.notify("Owera " .. VERSION .. " loaded")
end

local ok, message = xpcall(initialize, debug.traceback)
if not ok then
	warn("Owera failed to start.")
	warn(message)
	Owera.detach()
end
