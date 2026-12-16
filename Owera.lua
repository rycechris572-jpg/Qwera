-- Owera: Auto Block, built from two sources. The markers the game puts into a fighter's character while it acts (the
-- KittyWare hub), and the animation lists (Auto Tech). Each can be switched on or off on its own.

-- Check for table that is shared between executions.
if not shared then
	return warn("No shared, no script.")
end

-- Module table.
local Owera = {}

-- A second execution replaces the first instead of running beside it.
if shared.Owera then
	pcall(shared.Owera.detach)
end

-- Constants.
local VERSION = "0.2.0"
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

-- Animations: how long each kind of move is blocked, and how squarely we have to face the enemy.
local SWING_HOLD = 0.6
local SHORT_HOLD = 0.35
local LONG_HOLD = 1.1
local FACING_DOT = 0.6

-- Shove M1 and Consecutive Block both look at enemies inside this tested range.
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
-- Moves Auto Block never answers by animation: Saitama's Normal Punch and Uppercut.
local IGNORE_IDS = {
	[10468665991] = true,
	[10503381238] = true,
	[13379003796] = true,
}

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


-- The picture behind the window.
local ART = {
	bg = table.concat({
		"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",
		"EAM/EP8Alrz/ALn/AP/Z",
	}, ""),
}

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
	animations = true,
	blockRange = 9,
	chaseRange = 15,
	animDistance = 20,
	blockHold = 250,
	barrageBlock = true,
	dashPredict = false,
	interruptM1 = true,
	autoM1 = false,
	faceAttacker = true,
	shoveM1 = false,
	shoveDelay = 100,
	consecBlock = false,
	consecChance = 100,
	sideM1 = false,
	bdcM1 = false,
	bdcReach = 12,
	m1Reach = false,
	reachRange = 12,
	reachAngle = 45,
	hitbox = false,
	hitboxSilent = false,
	hitboxShow = false,
	hitboxAngle = 45,
	hitboxDuration = 50,
	hitboxDelay = 0,
	loopV2 = false,
	loopV2Jump = true,
	loopV2JumpHeight = 52,
	loopV2Delay = 3,
	loopV2Flick = 1,
	loopV2Smooth = 600,
	lethalDash = false,
	lethalFlick = 1,
	lethalSmooth = 300,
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
	keyM1Reach = "None",
}

-- What a reset goes back to, and the range of every number.
local DEFAULTS = {}
for key, value in pairs(Settings) do
	DEFAULTS[key] = value
end

local RANGES = {
	blockRange = { 5, 20 },
	chaseRange = { 9, 30 },
	animDistance = { 5, 30 },
	blockHold = { 100, 500 },
	shoveDelay = { 50, 400 },
	consecChance = { 0, 100 },
	bdcReach = { 4, 30 },
	reachRange = { 4, 30 },
	reachAngle = { 10, 90 },
	hitboxAngle = { 0, 180 },
	hitboxDuration = { 10, 500 },
	hitboxDelay = { 0, 200 },
	loopV2JumpHeight = { 10, 100 },
	loopV2Delay = { 0, 10 },
	loopV2Flick = { 0, 10 },
	loopV2Smooth = { 1, 1000 },
	lethalFlick = { 0, 10 },
	lethalSmooth = { 20, 1000 },
	closeRange = { 3, 40 },
	closeDelay = { 0, 300 },
	farRange = { 10, 60 },
	farDelay = { 0, 300 },
}

-- This session.
local Stats = { blocks = 0, afters = 0, interrupts = 0, shoves = 0, consecs = 0, sideM1 = 0, bdc = 0, bdcLast = "none yet", sideLag = "none yet", last = "nothing yet", lastAt = nil }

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

---Write a file without ever leaving it half written: to a copy first, read back, then swapped in.
---@param path string
---@param text string
---@return boolean
local function writeSafe(path, text)
	local temp = path .. ".tmp"
	return (pcall(function()
		writefile(temp, text)
		if readfile(temp) ~= text then
			error("the copy did not read back")
		end

		writefile(path, text)
		if delfile and isfile(temp) then
			delfile(temp)
		end
	end))
end

---Whether a key setting names a real key, or None.
---@param name any
---@return boolean
local function validKey(name)
	if name == "None" then
		return true
	end

	return type(name) == "string" and (pcall(function()
		return Enum.KeyCode[name]
	end))
end

local Config = { lastText = nil, queued = false }

---Load the saved settings over the defaults. A value of the wrong type or outside its range is skipped.
function Config.load()
	if not (isfile and readfile) then
		return
	end

	local data
	for _, path in ipairs({ CONFIG_FILE, CONFIG_FILE .. ".tmp" }) do
		if isfile(path) then
			local ok, decoded = pcall(function()
				return httpService:JSONDecode(readfile(path))
			end)
			if ok and type(decoded) == "table" then
				data = decoded
				break
			end
		end
	end

	if not data then
		return
	end

	for key, default in pairs(DEFAULTS) do
		local value = data[key]
		local range = RANGES[key]
		if type(value) == type(default) then
			if type(value) == "number" then
				if value == value and (not range or (value >= range[1] and value <= range[2])) then
					Settings[key] = value
				end
			elseif string.sub(key, 1, 3) ~= "key" or validKey(value) then
				Settings[key] = value
			end
		end
	end

	Settings.whitelist = (string.gsub(Settings.whitelist, "[^%d,]", ""))
end

---Write the settings, only when they changed.
function Config.save()
	if not writefile then
		return
	end

	pcall(function()
		if isfolder and makefolder and not isfolder(CONFIG_FOLDER) then
			makefolder(CONFIG_FOLDER)
		end

		local text = httpService:JSONEncode(Settings)
		if text ~= Config.lastText and writeSafe(CONFIG_FILE, text) then
			Config.lastText = text
		end
	end)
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

---Count one answer.
---@param record table
---@param kind string
---@param how string
local function noteAnswer(record, kind, how)
	if kind == "INTERRUPT" then
		Stats.interrupts += 1
	elseif kind == "AFTER" then
		Stats.afters += 1
	elseif kind == "SHOVE" then
		Stats.shoves += 1
	elseif kind == "CONSEC" then
		Stats.consecs += 1
	else
		Stats.blocks += 1
	end

	Stats.last = record.model.Name .. ", " .. how
	Stats.lastAt = os.clock()
end

-- Turning to face the enemy while block is up, since block only covers the front.
local Face = { target = nil, untilAt = 0, restore = false, lead = 0 }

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
			humanoid.AutoRotate = true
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

---Block for a set time, facing the enemy.
---@param record table
---@param seconds number
---@param now number
local function pulse(record, seconds, now)
	record.pulseOwner = record.pulseOwner or {}
	Block.hold(record.pulseOwner, seconds, now, seconds)
	Face.start(record.root, seconds, now)
end

---Plan an M1 for after a block. It goes out once the block has been let go of; a predicted dash gets one even
---with M1 after block off.
---@param record table
---@param at number
---@param force boolean?
local function queueAfter(record, at, force)
	-- A dash the side dash M1 just answered does not get a second M1 from its predicted block.
	if force and Settings.sideM1 and record.sideAt and os.clock() - record.sideAt < SIDE_COOLDOWN * 2 then
		return
	end

	if (Settings.autoM1 or force) and not AutoBlock.afters[record] then
		AutoBlock.afters[record] = { at = at, expiresAt = at + AFTER_WINDOW }
	end
end

---Send the M1s that follow a block.
---@param now number
local function stepAfters(now)
	for record, item in pairs(AutoBlock.afters) do
		if not record.alive or now >= item.expiresAt or not Settings.autoBlock then
			AutoBlock.afters[record] = nil
		elseif now >= item.at then
			if not canM1(record) then
				AutoBlock.afters[record] = nil
			else
				Face.start(record.root, FACE_FOR, now)
				if sendM1(M1_HOLD) then
					noteAnswer(record, "AFTER", "m1")
					AutoBlock.afters[record] = nil
				end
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

---Send the M1 for a shove and note it. sendM1 lets go of block in the same call, so the click goes out even
---while we are blocking.
---@param record table
---@param delay number Milliseconds waited.
---@return boolean
local function answerShove(record, delay)
	if not canM1(record) then
		return true
	end

	Face.start(record.root, FACE_FOR, os.clock())
	if not sendM1(M1_HOLD) then
		return false
	end

	noteAnswer(record, "SHOVE", string.format("shove, %d ms", delay))
	return true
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
	table.insert(Shove.list, { record = record, track = track, delay = delay, dueAt = dueAt, expiresAt = dueAt + SHOVE_RETRY })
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
		elseif now >= item.dueAt and answerShove(record, item.delay) then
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
		if distance > MOVE_RANGE + CONSEC_LEAVE then
			return true
		end

		Block.keep(entry, CONSEC_RENEW, now)
		Face.start(record.root, CONSEC_RENEW, now)
		return false
	end

	if distance > MOVE_RANGE or not isAimedAt(record.root, myPos, distance) then
		return false
	end

	entry.holding = true
	Block.hold(entry, CONSEC_RENEW, now)
	Face.start(record.root, CONSEC_RENEW, now)
	noteAnswer(record, "CONSEC", "consecutive block")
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
	noteAnswer(record, "BLOCK", "barrage")
end

---Let go of a barrage, and answer it with an M1 when asked.
---@param record table
---@param entry table
---@param now number
---@param answer boolean
local function endBarrage(record, entry, now, answer)
	Block.cut(entry.owner, now, true)
	AutoBlock.barrages[record] = nil

	if answer and record.alive and canM1(record) then
		Face.start(record.root, FACE_FOR, now)
		if sendM1(M1_HOLD) then
			noteAnswer(record, "AFTER", "barrage")
		end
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

	return math.min(distance, (root.Position + velocity * FLAT * SIDE_LOOKAHEAD - myPos).Magnitude)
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

---Turn to the dasher, ahead of where it is going, and click on the same frame. sendM1 lets go of block in the
---same call, so the click goes out through a block.
---@param record table
---@param zone string
---@param seenAt number When the dash was seen.
---@param age number? How far into its animation the dash was then, nil when it was seen by its movement.
---@return boolean done False when only the M1 gap turned it down, so it is worth another try.
local function answerSide(record, zone, seenAt, age)
	if not Settings.sideM1 or not record.alive or not answerable(record) or not canSideM1(record) then
		return true
	end

	local now = os.clock()
	Face.start(record.root, FACE_FOR, now, SIDE_LEAD)
	Face.step(now)
	if not sendM1(SIDE_HOLD) then
		return M1.nextAt <= now
	end

	Stats.sideM1 += 1
	local waited = math.floor((now - seenAt) * 1000 + 0.5)
	if age then
		Stats.sideLag = string.format("seen +%d ms in, sent +%d ms", math.floor(age * 1000 + 0.5), waited)
	else
		Stats.sideLag = string.format("by movement, sent +%d ms", waited)
	end

	Stats.last = record.model.Name .. ", side dash " .. zone
	Stats.lastAt = now

	-- The dash is answered: no second M1 for the same dash from a predicted block.
	AutoBlock.afters[record] = nil
	return true
end

---A side dash has just begun. Answered on this very frame, or when its delay is up. Returns whether the dash is
---dealt with: answered, queued, already answered by another source, or too old to be answered.
---@param record table
---@param myPos Vector3
---@param now number
---@param age number? How far into its animation the dash was when seen.
---@return boolean
local function startSide(record, myPos, now, age)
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
	if delay <= 0 then
		if not answerSide(record, zone, now, age) then
			-- The gap after an earlier M1 turned it down: try again every frame while the dash is young.
			table.insert(SideDash.pending, { record = record, zone = zone, dueAt = now, seenAt = now, age = age, expiresAt = now + (zone == "close" and SIDE_CLOSE_RETRY or SIDE_RETRY) })
		end

		return true
	end

	table.insert(SideDash.pending, { record = record, zone = zone, dueAt = now + delay, seenAt = now, age = age, expiresAt = now + delay + SIDE_RETRY })
	return true
end

---Send the answers whose delay is up, and drop the ones that took too long or no longer make sense. An answer the
---M1 gap turned down stays until its window ends and goes out the frame the gap clears.
---@param now number
local function stepPending(now)
	local pending = SideDash.pending
	for index = #pending, 1, -1 do
		local item = pending[index]
		if now > item.expiresAt or not item.record.alive or not Settings.sideM1 then
			table.remove(pending, index)
		elseif now >= item.dueAt and answerSide(item.record, item.zone, item.seenAt, item.age) then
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
	if startSide(record, myPos, os.clock(), track.TimePosition) then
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

	local look = root.CFrame.LookVector * FLAT
	local along = look.Magnitude >= 0.1 and look.Unit:Dot(velocity.Unit) or 0
	return math.abs(along) < SIDE_SIDEWAYS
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
			local distance = (record.root.Position - myPos).Magnitude
			if distance <= reach then
				-- A dash seen by its animation but not yet answerable is tried again on every frame.
				for track, seenAt in pairs(record.sideTracks) do
					if not track.IsPlaying or now - seenAt > SIDE_TRACK_LIFE or record.sideDone[track] then
						record.sideTracks[track] = nil
					elseif startSide(record, myPos, now, track.TimePosition) then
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
			else
				record.planar, record.planarOlder, record.motionPos = nil, nil, nil
			end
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
	ping = { at = -1, value = 0 },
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
	if now - Bdc.ping.at >= 0.5 then
		Bdc.ping.at = now
		local ok, value = pcall(function()
			return statsService.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		Bdc.ping.value = ok and type(value) == "number" and math.clamp(value / 2000, 0, 0.12) or 0
	end

	return Bdc.ping.value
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

	Face.start(root, FACE_FOR, now, SIDE_LEAD)
	Face.step(now)
	if not sendM1(SIDE_HOLD) then
		-- Only the gap after an earlier M1 is worth another try on the next frame.
		if M1.nextAt <= now then
			Bdc.active[record] = nil
		end

		return
	end

	Bdc.active[record] = nil
	Stats.bdc += 1
	Stats.bdcLast = string.format("%s, %s, %.0f studs", record.model.Name, entry.how, landing)
	Stats.last = record.model.Name .. ", backdash cancel"
	Stats.lastAt = now

	-- The cancel is answered: no second M1 for the same moment from a predicted block.
	AutoBlock.afters[record] = nil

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

	-- Twice in one frame sees the same positions: the second look has nothing new.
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
				Bdc.sample(record, now)
			else
				record.bdcPrev, record.bdcOlder, record.bdcPos, record.bdcAtFrame = nil, nil, nil, nil
			end
		end
	end

	for _, entry in pairs(Bdc.active) do
		Bdc.advance(entry, now, myPos)
	end
end

---Forget every cancel in progress.
function Bdc.reset()
	table.clear(Bdc.active)
	for _, record in pairs(Enemies.byModel) do
		record.bdcMove, record.bdcDash, record.bdcAt = nil, nil, nil
	end
end

---A marker appeared in an enemy's character: answer it.
---@param record table
---@param instance Instance
local function onMarker(record, instance)
	SideDash.onMarker(record, instance)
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
	local kind = STATUS_KIND[instance.Name]
	local dashRange = Settings.dashPredict and distance <= FAR_DASH_RANGE

	if kind ~= "M1" and kind ~= "INTERRUPT" and kind ~= "BARRAGE" and not dashRange then
		return
	end

	local near = distance <= Settings.blockRange
	local moving = distance <= Settings.chaseRange and movingToward(root, myPos)
	local dash = dashRange and (kind == "DASH" or playingSideDash(record))

	if kind == "M1" then
		if near or moving or dash then
			local hold = Settings.blockHold / 1000
			pulse(record, hold, now)
			noteAnswer(record, "BLOCK", dash and "dash" or "m1")
			if near or moving then
				queueAfter(record, now + hold, dash)
			elseif dash then
				queueAfter(record, now + hold, true)
			end
		end
	elseif kind == "INTERRUPT" then
		if Settings.interruptM1 and distance <= Settings.chaseRange and canM1(record) then
			Face.start(root, FACE_FOR, now)
			if sendM1(M1_HOLD) then
				noteAnswer(record, "INTERRUPT", instance.Name)
			end
		end
	elseif kind == "BARRAGE" then
		if Settings.barrageBlock and distance <= BARRAGE_RANGE then
			startBarrage(record, now)
		end
	elseif dash then
		pulse(record, DASH_HOLD, now)
		noteAnswer(record, "BLOCK", "dash")
	end
end

---An enemy played an animation: if it is one of the move lists, it is watched while it plays.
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

	SideDash.onTrack(record, track, id)
	Bdc.onTrack(record, track, id)

	-- Consecutive Block owns its move: a timed hold for it would keep block up past the last punch.
	if Moves.onTrack(record, track, id) then
		return
	end

	if not Settings.autoBlock or not Settings.animations or IGNORE_IDS[id] then
		return
	end

	local hold, cooldown
	if LONG_IDS[id] then
		hold, cooldown = LONG_HOLD, LONG_HOLD
	elseif SHORT_IDS[id] then
		hold, cooldown = SHORT_HOLD, SWING_HOLD
	elseif SWING_IDS[id] then
		hold, cooldown = SWING_HOLD, SWING_HOLD
	else
		return
	end

	record.watched[track] = { id = id, hold = hold, cooldown = cooldown, at = os.clock() }
end

---Block the animations being watched once the enemy is close enough and we face them.
---@param now number
---@param myPos Vector3
local function stepAnimations(now, myPos)
	local character = localPlayer.Character
	local head = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
	if not head then
		return
	end

	for _, record in pairs(Enemies.byModel) do
		local watched = record.watched
		if next(watched) ~= nil then
			local root = record.root
			for track, item in pairs(watched) do
				if not record.alive or not track.IsPlaying or now - item.at > 3 then
					watched[track] = nil
				elseif now >= (record.cooldowns[item.id] or 0) then
					local offset = root.Position - head.Position
					local distance = (myPos - root.Position).Magnitude
					local facing = offset.Magnitude < 0.01 or head.CFrame.LookVector:Dot(offset.Unit) > FACING_DOT
					if distance <= Settings.animDistance and facing and answerable(record) then
						record.cooldowns[item.id] = now + item.cooldown
						pulse(record, item.hold, now)
						noteAnswer(record, "BLOCK", "animation")
						queueAfter(record, now + item.hold)
					end
				end
			end
		end
	end
end

---Everything Auto Block does in one frame.
---@param now number
---@param myPos Vector3?
function AutoBlock.step(now, myPos)
	SideDash.step(now, myPos)
	Bdc.step(now, myPos)
	if myPos and Settings.autoBlock and Settings.animations then
		stepAnimations(now, myPos)
	end

	if next(AutoBlock.afters) ~= nil then
		stepAfters(now)
	end

	if next(AutoBlock.barrages) ~= nil then
		stepBarrages(now, myPos)
	end

	Moves.step(now, myPos)
	Face.step(now)
	Block.update(now)
end

---Let go of everything Auto Block holds.
function AutoBlock.reset()
	local now = os.clock()
	for _, entry in pairs(AutoBlock.barrages) do
		Block.cut(entry.owner, now, true)
	end

	for _, record in pairs(Enemies.byModel) do
		table.clear(record.watched)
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

---Start listening to a fighter.
---@param model Instance
function Enemies.add(model)
	if Enemies.byModel[model] or not model:IsA("Model") or playersService:GetPlayerFromCharacter(model) == localPlayer or Whitelist.hasModel(model) then
		return
	end

	local record = { model = model, alive = true, ready = false, connections = {}, watched = {}, cooldowns = {}, sideTracks = {}, sideDone = setmetatable({}, { __mode = "k" }) }
	Enemies.byModel[model] = record

	task.spawn(function()
		local humanoid = model:WaitForChild("Humanoid", 5)
		local root = model:WaitForChild("HumanoidRootPart", 5)
		if not record.alive or not humanoid or not root then
			Enemies.remove(model)
			return
		end

		record.humanoid = humanoid
		record.root = root

		local function listen(source)
			table.insert(record.connections, source.AnimationPlayed:Connect(function(track)
				onTrack(record, track)
			end))
		end

		local animator = humanoid:FindFirstChildOfClass("Animator")
		listen(animator or humanoid)
		if not animator then
			table.insert(record.connections, humanoid.ChildAdded:Connect(function(child)
				if child:IsA("Animator") then
					listen(child)
				end
			end))
		end

		table.insert(record.connections, model.DescendantAdded:Connect(function(instance)
			onMarker(record, instance)
		end))
		table.insert(record.connections, humanoid.Died:Connect(function()
			record.alive = false
			AutoBlock.release(record, os.clock())
		end))

		record.ready = true
	end)
end

---Stop listening to a fighter.
---@param model Instance
function Enemies.remove(model)
	local record = Enemies.byModel[model]
	if not record then
		return
	end

	record.alive = false
	AutoBlock.release(record, os.clock())
	for _, connection in ipairs(record.connections) do
		connection:Disconnect()
	end

	Enemies.byModel[model] = nil
end

---Watch the folder the fighters stand in.
function Enemies.start()
	task.spawn(function()
		local live = workspace:WaitForChild("Live", 15)
		if not live then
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
	bg = Color3.fromRGB(11, 11, 13),
	panel = Color3.fromRGB(20, 20, 23),
	side = Color3.fromRGB(13, 13, 15),
	field = Color3.fromRGB(26, 26, 30),
	line = Color3.fromRGB(44, 44, 50),
	ink = Color3.fromRGB(250, 245, 247),
	accent = Color3.fromRGB(190, 120, 144),
	text = Color3.fromRGB(224, 224, 228),
	dim = Color3.fromRGB(140, 140, 150),
	off = Color3.fromRGB(36, 36, 42),
}

local Gui = { pages = {}, refreshers = {}, orders = setmetatable({}, { __mode = "k" }), stats = {} }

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
	outline(toast, COLORS.line, 1)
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
	local parent = page.columns[column]
	local body = create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		LayoutOrder = Gui.nextOrder(parent),
	}, parent)
	corner(body, 10)
	outline(body, COLORS.line, 1)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, body)
	create("UIPadding", { PaddingBottom = UDim.new(0, 8) }, body)

	local header = create("Frame", { Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	label(header, {
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -32, 1, 0),
		Text = title,
		TextColor3 = COLORS.dim,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	return body
end

---A row with a title and a small line under it. The text scales to fit between its edges: `left` is the space before
---it and `right` the space kept for the control on the right.
---@param body Frame
---@param title string
---@param subtitle string?
---@param left number?
---@param right number?
---@return Frame
function Gui.row(body, title, subtitle, left, right)
	left = left or 16
	right = right or 14
	local row = create("Frame", {
		Size = UDim2.new(1, 0, 0, subtitle and 46 or 38),
		BackgroundTransparency = 1,
		LayoutOrder = Gui.nextOrder(body),
	}, body)

	local name = label(row, {
		Position = UDim2.fromOffset(left, subtitle and 6 or 0),
		Size = UDim2.new(1, -(left + right), 0, subtitle and 20 or 38),
		Text = title,
		TextScaled = true,
	})
	create("UITextSizeConstraint", { MaxTextSize = 13, MinTextSize = 8 }, name)

	if subtitle then
		local small = label(row, {
			Position = UDim2.fromOffset(left, 26),
			Size = UDim2.new(1, -(left + right), 0, 14),
			Text = subtitle,
			TextColor3 = COLORS.dim,
			Font = Enum.Font.Gotham,
			TextScaled = true,
		})
		create("UITextSizeConstraint", { MaxTextSize = 11, MinTextSize = 7 }, small)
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
	local row = Gui.row(body, title, subtitle, 46, 14)
	local box = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = COLORS.field,
		BorderSizePixel = 0,
	}, row)
	corner(box, 5)
	local edge = outline(box, COLORS.line, 1)

	-- The tick is two short bars: a small one and a long one.
	local tick = {}
	for index, spec in ipairs({
		{ Vector2.new(6, 11), Vector2.new(2, 6), -45 },
		{ Vector2.new(10.5, 9), Vector2.new(2, 11), 45 },
	}) do
		tick[index] = create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(spec[1].X, spec[1].Y),
			Size = UDim2.fromOffset(spec[2].X, spec[2].Y),
			Rotation = spec[3],
			BackgroundColor3 = COLORS.accent,
			BorderSizePixel = 0,
			Visible = false,
		}, box)
	end

	local hit = create("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, row)

	local function refresh()
		local on = read() == true
		edge.Color = on and COLORS.accent or COLORS.line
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
	local row = Gui.row(body, title, subtitle, 16, 104)
	local button = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(78, 26),
		BackgroundColor3 = COLORS.field,
		Text = "",
		TextColor3 = COLORS.text,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		AutoButtonColor = false,
	}, row)
	corner(button, 6)
	outline(button, COLORS.line, 1)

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
	local row = Gui.row(body, title, subtitle, 16, 150)
	local control = create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(130, 26),
		BackgroundTransparency = 1,
	}, row)
	local valueLabel = label(control, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(52, 16),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = COLORS.dim,
		TextScaled = true,
	})
	create("UITextSizeConstraint", { MaxTextSize = 12, MinTextSize = 8 }, valueLabel)
	local hit = create("TextButton", { Size = UDim2.fromOffset(74, 26), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, control)
	local track = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, -8, 0, 4),
		BackgroundColor3 = COLORS.off,
		BorderSizePixel = 0,
	}, hit)
	corner(track, 2)
	local fill = create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.accent, BorderSizePixel = 0 }, track)
	corner(fill, 2)
	local knob = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = COLORS.text,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, track)
	corner(knob, 6)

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
			Gui.beginDrag(input, setFromPosition)
		end
	end)
end

---A live value on a row; `read` returns the text.
---@param body Frame
---@param title string
---@param read function
function Gui.stat(body, title, read)
	local row = Gui.row(body, title, nil, 16, 150)
	local value = label(row, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(130, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = COLORS.text,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
	})
	create("UITextSizeConstraint", { MaxTextSize = 12, MinTextSize = 8 }, value)
	table.insert(Gui.stats, { label = value, read = read })
end

---A full width button.
---@param body Frame
---@param text string
---@param callback function
---@return TextButton
function Gui.button(body, text, callback)
	local row = create("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	local button = create("TextButton", {
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.new(1, -28, 1, -12),
		BackgroundColor3 = COLORS.accent,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Text = text,
		TextColor3 = COLORS.ink,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		AutoButtonColor = false,
	}, row)
	corner(button, 8)
	connect(button.MouseButton1Click, function()
		callback(button)
	end)

	return button
end

---A small heading in the sidebar that starts a group of tabs.
---@param text string
function Gui.sidebarHeader(text)
	local header = label(Gui.sidebar, {
		Size = UDim2.new(1, 0, 0, 28),
		Text = text,
		TextColor3 = COLORS.dim,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		LayoutOrder = Gui.nextOrder(Gui.sidebar),
	})
	create("UIPadding", { PaddingLeft = UDim.new(0, 14) }, header)
end

---Add a tab with a page of two columns.
---@param name string
---@return table
function Gui.addTab(name)
	local scroller = create("ScrollingFrame", {
		Position = UDim2.fromOffset(Gui.contentX, 46),
		Size = UDim2.new(1, -(Gui.contentX + 12), 1, -56),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = COLORS.line,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, Gui.window)

	local columns = {}
	for index = 1, 2 do
		local column = create("Frame", {
			Position = UDim2.new((index - 1) * 0.5, index == 2 and 6 or 0, 0, 0),
			Size = UDim2.new(0.5, -6, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, scroller)
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }, column)
		columns[index] = column
	end

	local button = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = Gui.nextOrder(Gui.sidebar),
	}, Gui.sidebar)
	corner(button, 7)
	local bar = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(3, 18),
		BackgroundColor3 = COLORS.accent,
		BorderSizePixel = 0,
		Visible = false,
	}, button)
	corner(bar, 2)
	local text = label(button, { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -20, 1, 0), Text = name, TextColor3 = COLORS.dim })

	local page = { name = name, scroller = scroller, columns = columns, button = button, bar = bar, text = text }
	table.insert(Gui.pages, page)
	connect(button.MouseButton1Click, function()
		Gui.select(name)
	end)

	return page
end

---Show one page.
---@param name string
function Gui.select(name)
	for _, page in ipairs(Gui.pages) do
		local selected = page.name == name
		page.scroller.Visible = selected
		page.bar.Visible = selected
		page.text.TextColor3 = selected and COLORS.text or COLORS.dim
		tweenService:Create(page.button, TweenInfo.new(0.12), { BackgroundTransparency = selected and 0.1 or 1 }):Play()
	end
end

---Show or hide the window.
---@param open boolean
function Gui.setOpen(open)
	Gui.window.Visible = open
end

---The picture behind the window: one of your own in the folder, or the one inside the script.
---@return string?
local function backgroundAsset()
	local decode = (crypt and crypt.base64decode) or base64decode
	if not (isfile and getcustomasset) then
		return nil
	end

	for _, extension in ipairs({ "png", "jpg", "jpeg" }) do
		local path = CONFIG_FOLDER .. "/background." .. extension
		if isfile(path) then
			local ok, asset = pcall(getcustomasset, path)
			if ok then
				return asset
			end
		end
	end

	if not (writefile and decode) then
		return nil
	end

	pcall(makefolder, CONFIG_FOLDER)
	local path = CONFIG_FOLDER .. "/art_bg_1.jpg"
	local wrote = pcall(function()
		if not isfile(path) then
			writefile(path, decode(ART.bg))
		end
	end)
	if not wrote then
		return nil
	end

	local ok, asset = pcall(getcustomasset, path)
	return ok and asset or nil
end

---Build the window.
function Gui.build()
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local width = math.clamp(viewport.X - 40, 460, 780)
	local height = math.clamp(viewport.Y - 110, 320, 470)
	local sideWidth = 168

	Gui.gui = create("ScreenGui", { Name = "Owera", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 100 })
	Gui.gui.Parent = (gethui and gethui()) or coreGui

	Gui.window = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 26),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = COLORS.bg,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = true,
	}, Gui.gui)
	corner(Gui.window, 12)
	outline(Gui.window, COLORS.line, 1)

	-- The picture sits behind the pages, darkened and fading in from the sidebar, so the cards stay readable.
	local asset = backgroundAsset()
	if asset then
		local picture = create("ImageLabel", {
			Position = UDim2.fromOffset(sideWidth, 0),
			Size = UDim2.new(1, -sideWidth, 1, 0),
			BackgroundTransparency = 1,
			Image = asset,
			ImageColor3 = Color3.fromRGB(150, 150, 160),
			ImageTransparency = 0.3,
			ScaleType = Enum.ScaleType.Crop,
			ZIndex = 0,
		}, Gui.window)
		create("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.45),
				NumberSequenceKeypoint.new(1, 0),
			}),
		}, picture)
		create("Frame", {
			Position = UDim2.fromOffset(sideWidth, 0),
			Size = UDim2.new(1, -sideWidth, 1, 0),
			BackgroundColor3 = COLORS.bg,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
			ZIndex = 0,
		}, Gui.window)
	end

	-- The sidebar is solid and a shade darker than the pages.
	create("Frame", { Size = UDim2.new(0, sideWidth, 1, 0), BackgroundColor3 = COLORS.side, BorderSizePixel = 0 }, Gui.window)
	create("Frame", { Position = UDim2.fromOffset(sideWidth, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = COLORS.line, BorderSizePixel = 0 }, Gui.window)

	local brand = label(Gui.window, {
		Position = UDim2.fromOffset(20, 16),
		Size = UDim2.fromOffset(sideWidth - 30, 28),
		Text = 'Owera<font color="#BE7890">.</font>',
		RichText = true,
		TextScaled = true,
	})
	create("UITextSizeConstraint", { MaxTextSize = 24, MinTextSize = 12 }, brand)
	label(Gui.window, {
		Position = UDim2.fromOffset(21, 46),
		Size = UDim2.fromOffset(sideWidth - 30, 12),
		Text = "AUTO BLOCK",
		TextColor3 = COLORS.dim,
		Font = Enum.Font.Gotham,
		TextSize = 9,
	})

	-- The top strip drags the window; the close button sits at its right.
	local titleBar = create("Frame", {
		Position = UDim2.fromOffset(sideWidth + 1, 0),
		Size = UDim2.new(1, -(sideWidth + 1), 0, 40),
		BackgroundTransparency = 1,
		Active = true,
	}, Gui.window)
	local closeButton = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = COLORS.field,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Text = "x",
		TextColor3 = COLORS.dim,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		AutoButtonColor = false,
	}, titleBar)
	corner(closeButton, 13)
	connect(closeButton.MouseButton1Click, function()
		Gui.setOpen(false)
	end)
	connect(titleBar.InputBegan, function(input)
		if isPointer(input) then
			local start = input.Position
			local origin = Gui.window.Position
			Gui.beginDrag(input, function(position)
				local moved = position - start
				Gui.window.Position = UDim2.new(origin.X.Scale, origin.X.Offset + moved.X, origin.Y.Scale, origin.Y.Offset + moved.Y)
			end)
		end
	end)

	-- The tabs, in two groups.
	Gui.sidebar = create("Frame", {
		Position = UDim2.fromOffset(8, 74),
		Size = UDim2.new(0, sideWidth - 16, 1, -140),
		BackgroundTransparency = 1,
	}, Gui.window)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, Gui.sidebar)
	Gui.contentX = sideWidth + 14

	-- The status card at the bottom of the sidebar.
	local card = create("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 8, 1, -12),
		Size = UDim2.new(0, sideWidth - 16, 0, 46),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
	}, Gui.window)
	corner(card, 9)
	outline(card, COLORS.line, 1)
	Gui.dot = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(8, 8),
		BackgroundColor3 = COLORS.off,
		BorderSizePixel = 0,
	}, card)
	corner(Gui.dot, 4)
	Gui.status = label(card, { Position = UDim2.fromOffset(28, 7), Size = UDim2.new(1, -36, 0, 16), Text = "Off", TextScaled = true })
	create("UITextSizeConstraint", { MaxTextSize = 12, MinTextSize = 8 }, Gui.status)
	Gui.statusSub = label(card, {
		Position = UDim2.fromOffset(28, 24),
		Size = UDim2.new(1, -36, 0, 14),
		Text = "auto block is off",
		TextColor3 = COLORS.dim,
		Font = Enum.Font.Gotham,
		TextScaled = true,
	})
	create("UITextSizeConstraint", { MaxTextSize = 10, MinTextSize = 7 }, Gui.statusSub)

	-- Features.
	Gui.sidebarHeader("Features")
	local combat = Gui.addTab("Auto Block")

	local main = Gui.panel(combat, "Auto Block", 1)
	Gui.toggle(main, "Auto Block", "Block an enemy's move the moment it shows", "autoBlock")
	Gui.keybind(main, "Toggle key", nil, "keyAutoBlock")
	Gui.toggle(main, "Markers", "Answer what the game puts on a fighter", "markers")
	Gui.toggle(main, "Animations", "Answer the moves in the animation lists", "animations")
	Gui.toggle(main, "M1 after block", "Answer a block once the swing ends", "autoM1")
	Gui.toggle(main, "Face attacker", "Turn toward the enemy while blocking", "faceAttacker")

	local moves = Gui.panel(combat, "Moves", 1)
	Gui.toggle(moves, "Barrage block", "Hold block through a barrage", "barrageBlock")
	Gui.toggle(moves, "Interrupt M1", "M1 an enemy's interruptible move", "interruptM1")
	Gui.toggle(moves, "Dash predict", "Block dashes coming at you", "dashPredict")

	local studs = function(value)
		return value .. " studs"
	end
	local ranges = Gui.panel(combat, "Ranges and timing", 2)
	Gui.slider(ranges, "Block range", "Any M1 inside it is blocked", "blockRange", 5, 20, 1, studs)
	Gui.slider(ranges, "Chase range", "M1s from enemies coming at you", "chaseRange", 9, 30, 1, studs)
	Gui.slider(ranges, "Animation range", "How near an animation move is blocked", "animDistance", 5, 30, 1, studs)
	Gui.slider(ranges, "Hold", "How long block stays up for an M1", "blockHold", 100, 500, 10, function(value)
		return value .. " ms"
	end)

	local session = Gui.panel(combat, "This session", 2)
	Gui.stat(session, "Blocks", function()
		return tostring(Stats.blocks)
	end)
	Gui.stat(session, "M1s after block", function()
		return tostring(Stats.afters)
	end)
	Gui.stat(session, "Interrupts", function()
		return tostring(Stats.interrupts)
	end)
	Gui.stat(session, "Last", function()
		return Stats.last
	end)

	local sideTab = Gui.addTab("Side Dash")

	local side = Gui.panel(sideTab, "Side Dash M1", 1)
	Gui.toggle(side, "Side Dash M1", "M1 a side dash the moment it starts, close or far", "sideM1")
	Gui.keybind(side, "Toggle key", nil, "keySideM1")
	Gui.stat(side, "Side dash M1s", function()
		return tostring(Stats.sideM1)
	end)
	Gui.stat(side, "Last answer", function()
		return Stats.sideLag
	end)

	local close = Gui.panel(sideTab, "Close mode", 1)
	Gui.toggle(close, "Close mode", "Any side dash this near is answered, aimed or not", "closeMode")
	Gui.slider(close, "Close range", "How near counts as close", "closeRange", 3, 40, 1, studs)
	Gui.slider(close, "Close delay", "Wait before the M1, 0 is the same frame", "closeDelay", 0, 300, 10, function(value)
		return value .. " ms"
	end)

	local far = Gui.panel(sideTab, "Far mode", 2)
	Gui.toggle(far, "Far mode", "A side dash coming your way from further off", "farMode")
	Gui.slider(far, "Far range", "How far off a dash is answered", "farRange", 10, 60, 1, studs)
	Gui.slider(far, "Far delay", "Wait before the M1, 0 is the same frame", "farDelay", 0, 300, 10, function(value)
		return value .. " ms"
	end)

	local bdcTab = Gui.addTab("BDC M1")

	local bdc = Gui.panel(bdcTab, "BDC M1", 1)
	Gui.toggle(bdc, "BDC M1", "M1 the moment a backdash cancel starts", "bdcM1")
	Gui.keybind(bdc, "Toggle key", nil, "keyBdcM1")
	Gui.slider(bdc, "Reach", "M1 only when the enemy will be this close as it lands", "bdcReach", 4, 30, 1, studs)
	Gui.stat(bdc, "BDC M1s", function()
		return tostring(Stats.bdc)
	end)
	Gui.stat(bdc, "Last cancel", function()
		return Stats.bdcLast
	end)

	local reachTab = Gui.addTab("M1 Reach")

	local reach = Gui.panel(reachTab, "M1 Reach", 1)
	Gui.toggle(reach, "M1 Reach", "Your M1 nudges the camera toward an enemy it would miss", "m1Reach")
	Gui.keybind(reach, "Toggle key", nil, "keyM1Reach")
	Gui.slider(reach, "Flick range", "Enemies this close can be reached", "reachRange", 4, 30, 1, studs)
	Gui.slider(reach, "Max angle", "How far off your aim the enemy can be", "reachAngle", 10, 90, 5, function(value)
		return value .. "°"
	end)

	local compTab = Gui.addTab("Comp")

	local hitbox = Gui.panel(compTab, "Hitbox Abuse", 1)
	Gui.toggle(hitbox, "Hitbox Abuse", "Turn for a moment on every M1 so the swing reaches the side", "hitbox")
	Gui.toggle(hitbox, "Silent lock", "Turn only the character, not the camera", "hitboxSilent")
	Gui.toggle(hitbox, "Show hitbox", "Outline the box in front of you", "hitboxShow")
	Gui.slider(hitbox, "Angle", "How far the turn is", "hitboxAngle", 0, 180, 1, function(value)
		return value .. "°"
	end)
	Gui.slider(hitbox, "Duration", "How long the turn is held", "hitboxDuration", 10, 500, 10, function(value)
		return value .. " ms"
	end)
	Gui.slider(hitbox, "Delay", "Wait after the M1 before the turn", "hitboxDelay", 0, 200, 5, function(value)
		return value .. " ms"
	end)

	local tenths = function(value)
		return string.format("%.1f s", value / 10)
	end

	local loopV2 = Gui.panel(compTab, "Loop Dash V2", 2)
	Gui.toggle(loopV2, "Loop Dash V2", "After your uppercut, jump, dash and lock onto the nearest enemy", "loopV2")
	Gui.toggle(loopV2, "Jump assist", "A higher, surer jump", "loopV2Jump")
	Gui.slider(loopV2, "Jump height", nil, "loopV2JumpHeight", 10, 100, 1, function(value)
		return tostring(value)
	end)
	Gui.slider(loopV2, "Delay", "Wait after the uppercut", "loopV2Delay", 0, 10, 1, tenths)
	Gui.slider(loopV2, "First flick delay", "Wait between the dash and the lock", "loopV2Flick", 0, 10, 1, tenths)
	Gui.slider(loopV2, "Smoothness", "How fast the turn toward the enemy is", "loopV2Smooth", 1, 1000, 10, function(value)
		return tostring(value)
	end)

	local lethal = Gui.panel(compTab, "Lethal Dash", 1)
	Gui.toggle(lethal, "Lethal Dash", "After your lethal move, jump, dash and lock onto the nearest enemy", "lethalDash")
	Gui.slider(lethal, "First flick delay", "Wait between the dash and the lock", "lethalFlick", 0, 10, 1, tenths)
	Gui.slider(lethal, "Smoothness", "How fast the turn toward the enemy is", "lethalSmooth", 20, 1000, 10, function(value)
		return tostring(value)
	end)

	local shoveTab = Gui.addTab("Shove & Consec")

	local shove = Gui.panel(shoveTab, "Shove M1", 1)
	Gui.toggle(shove, "Shove M1", "M1 a shove the moment it starts at you", "shoveM1")
	Gui.slider(shove, "Delay", "Wait before the M1", "shoveDelay", 50, 400, 10, function(value)
		return value .. " ms"
	end)
	Gui.stat(shove, "Reach", function()
		return MOVE_RANGE .. " studs"
	end)
	Gui.stat(shove, "Shove M1s", function()
		return tostring(Stats.shoves)
	end)

	local consec = Gui.panel(shoveTab, "Consecutive Block", 2)
	Gui.toggle(consec, "Consecutive Block", "Block while a set of punches lasts, let go when it ends", "consecBlock")
	Gui.slider(consec, "Block chance", "Chance to answer a set of punches", "consecChance", 0, 100, 5, function(value)
		return value .. "%"
	end)
	Gui.stat(consec, "Reach", function()
		return MOVE_RANGE .. " studs"
	end)
	Gui.stat(consec, "Consecutive blocks", function()
		return tostring(Stats.consecs)
	end)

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

	-- Utility.
	Gui.sidebarHeader("Utility")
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
	local about = Gui.panel(settings, "About", 2)
	Gui.stat(about, "Version", function()
		return VERSION
	end)

	Gui.select("Auto Block")

	-- The button that opens the menu on a touch screen.
	local opener = create("TextButton", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		Text = "O",
		TextColor3 = COLORS.accent,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		AutoButtonColor = false,
	}, Gui.gui)
	corner(opener, 20)
	outline(opener, COLORS.line, 1)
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
	local on = Settings.autoBlock
	Gui.status.Text = on and "On" or "Off"
	Gui.statusSub.Text = on and ((Settings.markers and Settings.animations and "markers and animations") or (Settings.markers and "markers only") or (Settings.animations and "animations only") or "no source on") or "auto block is off"
	Gui.dot.BackgroundColor3 = on and COLORS.accent or COLORS.off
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

	local ok, key = pcall(function()
		return Enum.KeyCode[value]
	end)

	return ok and key or nil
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
	elseif input.KeyCode == keyOf("keyM1Reach") then
		Gui.set("m1Reach", not Settings.m1Reach)
		Gui.notify("M1 Reach " .. (Settings.m1Reach and "on" or "off"))
	end
end

-- M1 Reach.

-- The nudge is held this long after a click, and is skipped when the enemy is already this close to where we look.
local REACH_HOLD = 0.15
local REACH_MIN_ANGLE = 3

local Reach = { bound = false, untilAt = 0, target = nil }

---Turn an angle into the shortest way round.
---@param angle number
---@return number
local function wrapAngle(angle)
	return math.atan2(math.sin(angle), math.cos(angle))
end

---The enemy to nudge toward: inside the flick range and inside the angle, the one nearest where the camera looks.
---@param camera Camera
---@param myPos Vector3
---@return BasePart?
function Reach.pick(camera, myPos)
	local look = camera.CFrame.LookVector
	local lookYaw = math.atan2(-look.X, -look.Z)
	local limit = math.rad(Settings.reachAngle)
	local best, bestAngle = nil, math.huge

	for _, record in pairs(Enemies.byModel) do
		local root = record.ready and record.alive and record.root
		local humanoid = record.humanoid
		if root and root.Parent and humanoid and humanoid.Health > 0 and not hasChild(record.model, IGNORE_M1) then
			local offset = root.Position - myPos
			if offset.Magnitude <= Settings.reachRange then
				local angle = math.abs(wrapAngle(math.atan2(-offset.X, -offset.Z) - lookYaw))
				if angle <= limit and angle < bestAngle then
					best, bestAngle = root, angle
				end
			end
		end
	end

	if best and bestAngle < math.rad(REACH_MIN_ANGLE) then
		return nil
	end

	return best
end

---Turn the camera around the character toward the target, keeping its height and distance.
function Reach.apply()
	local target = Reach.target
	local camera = workspace.CurrentCamera
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (target and target.Parent and camera and root) or os.clock() >= Reach.untilAt then
		Reach.stop()
		return
	end

	local look = camera.CFrame.LookVector
	local offset = target.Position - root.Position
	if offset.Magnitude < 0.1 then
		return
	end

	local turn = wrapAngle(math.atan2(-offset.X, -offset.Z) - math.atan2(-look.X, -look.Z))
	local pivot = CFrame.new(root.Position)
	camera.CFrame = pivot * CFrame.Angles(0, turn, 0) * pivot:Inverse() * camera.CFrame
end

---Let the camera go back to the game's own control.
function Reach.stop()
	Reach.target = nil
	Reach.untilAt = 0
	if Reach.bound then
		Reach.bound = false
		pcall(runService.UnbindFromRenderStep, runService, "OweraM1Reach")
	end
end

---Our own M1 click: nudge toward an enemy that the click would otherwise miss.
---@param input InputObject
---@param processed boolean
function Reach.onClick(input, processed)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 or processed or not Settings.m1Reach then
		return
	end

	local camera = workspace.CurrentCamera
	local myPos = getSelf()
	if not (camera and myPos) or selfDown() then
		return
	end

	local target = Reach.pick(camera, myPos)
	if not target then
		return
	end

	Reach.target = target
	Reach.untilAt = os.clock() + REACH_HOLD
	Reach.apply()

	-- The camera script writes the camera every frame; the nudge is written after it for as long as it is held.
	if not Reach.bound and Reach.target then
		Reach.bound = true
		runService:BindToRenderStep("OweraM1Reach", Enum.RenderPriority.Camera.Value + 1, Reach.apply)
	end
end

-- Comp: Hitbox Abuse, Loop Dash V2 and Lethal Dash.

-- The animations that start the dashes, and the one an enemy plays while it blocks.
local COMP_UPPERCUT_ID = "10503381238"
local COMP_LETHAL_ID = "12296113986"
local COMP_BLOCK_ID = "10471478869"

-- Loop Dash V2: how long it locks on, how far it looks for an enemy, how long it rests, the jump's debounce.
local LOOP_LOCK = 1.5
local LOOP_RADIUS = 50
local LOOP_REST = 1
local LOOP_JUMP_DEBOUNCE = 0.18

-- Lethal Dash: the wait after the lethal move, how long it locks on, how far it looks, the jump's speed.
local LETHAL_WAIT = 1.625
local LETHAL_LOCK = 1.6
local LETHAL_RADIUS = 25
local LETHAL_JUMP = 70

-- The dash press, and the size of the hitbox outline.
local COMP_DASH = { Dash = Enum.KeyCode.W, Key = Enum.KeyCode.Q, Goal = "KeyPress" }
local HITBOX_SIZE = Vector3.new(8, 5, 8)

local Comp = {
	off = true,
	animation = nil,
	added = nil,
	checker = nil,
	renderer = nil,
	namecall = false,
	blocked = false,
	loop = { busy = false, jumpReady = true, lock = nil },
	lethal = { busy = false, lock = nil },
	hitbox = { busy = false, part = nil, box = nil },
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

---Whether any other fighter is blocking right now. Loop Dash V2 and Lethal Dash stand down while one is.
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

---Turn the root toward a part on the flat, easing by how smooth the setting is. Runs until the time is up, the part is
---gone, or the dash is switched off or blocked. The returned function stops it.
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
	local connection
	connection = runService.RenderStepped:Connect(function(dt)
		if not (enabled() and not Comp.blocked and target.Parent and root.Parent) or os.clock() - startAt >= seconds then
			connection:Disconnect()
			return
		end

		local position = root.Position
		local aim = Vector3.new(target.Position.X, position.Y, target.Position.Z)
		if (aim - position).Magnitude < 0.001 then
			return
		end

		local goal = CFrame.new(position, aim)
		local alpha = alphaOf(dt)
		if alpha >= 0.999999 then
			root.CFrame = goal
		else
			local mixed = root.CFrame:Lerp(goal, alpha)
			root.CFrame = CFrame.new(position) * CFrame.fromMatrix(Vector3.new(), mixed.RightVector, mixed.UpVector)
		end
	end)

	return function()
		connection:Disconnect()
	end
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

---The whole Loop Dash V2: after the uppercut, wait, jump, dash, then lock on to the nearest enemy.
function Comp.runLoop()
	local loop = Comp.loop
	if loop.busy or not Settings.loopV2 or Comp.blocked then
		return
	end

	loop.busy = true

	local function enabled()
		return Settings.loopV2 and not Comp.off
	end

	local function live()
		return enabled() and not Comp.blocked
	end

	local _, humanoid, root = Comp.parts()
	local autoRotate = humanoid and humanoid.AutoRotate
	local ok, err = pcall(function()
		if not live() or not Comp.wait(Settings.loopV2Delay / 10, live) then
			return
		end

		_, humanoid, root = Comp.parts()
		if not humanoid then
			return
		end

		autoRotate = humanoid.AutoRotate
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
	end)

	if loop.lock then
		loop.lock()
		loop.lock = nil
	end

	if humanoid and humanoid.Parent and autoRotate ~= nil then
		humanoid.AutoRotate = autoRotate
	end

	if not ok then
		warn("[owera] loop dash v2: " .. tostring(err))
	end

	task.delay(LOOP_REST, function()
		loop.busy = false
	end)
end

-- Lethal Dash.

---How much of the turn one frame takes.
---@param dt number
---@return number
local function lethalAlpha(dt)
	local weight = 0.6 + 119.4 * (math.clamp(Settings.lethalSmooth, 0, 1000) / 1000) ^ 2
	return math.clamp(1 - math.exp(-weight * dt), 0, 1)
end

---The whole Lethal Dash: long after the lethal move, jump, dash three times, then lock on.
function Comp.runLethal()
	local lethal = Comp.lethal
	if lethal.busy or not Settings.lethalDash or Comp.blocked then
		return
	end

	lethal.busy = true

	local function live()
		return Settings.lethalDash and not Comp.off and not Comp.blocked
	end

	local _, humanoid, root
	local autoRotate
	local ok, err = pcall(function()
		if not Comp.wait(LETHAL_WAIT, live) then
			return
		end

		_, humanoid, root = Comp.parts()
		if not humanoid then
			return
		end

		autoRotate = humanoid.AutoRotate
		humanoid.AutoRotate = false

		-- A jump that has to take: three tries, then the speed.
		for _ = 1, 3 do
			humanoid.Jump = true
			humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			runService.Heartbeat:Wait()
		end

		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, LETHAL_JUMP, velocity.Z)

		for _ = 1, 3 do
			send(COMP_DASH)
			runService.Heartbeat:Wait()
		end

		if not Comp.wait(Settings.lethalFlick / 10, live) then
			return
		end

		local target = Comp.nearest(LETHAL_RADIUS)
		if target then
			lethal.lock = Comp.lockOn(target, LETHAL_LOCK, lethalAlpha, live)
		end

		Comp.wait(math.max(LETHAL_LOCK, 1.2), live)
	end)

	if lethal.lock then
		lethal.lock()
		lethal.lock = nil
	end

	if humanoid and humanoid.Parent and autoRotate ~= nil then
		humanoid.AutoRotate = autoRotate
	end

	if not ok then
		warn("[owera] lethal dash: " .. tostring(err))
	end

	lethal.busy = false
end

-- Hitbox Abuse.

---Turn the character by an angle, and the camera around it, so the next swing's hitbox points that way.
---@param root BasePart
---@param degrees number
---@param withCamera boolean
local function hitboxTurn(root, degrees, withCamera)
	root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(degrees), 0)

	local camera = workspace.CurrentCamera
	if withCamera and camera then
		local pivot = CFrame.new(root.Position)
		camera.CFrame = pivot * CFrame.Angles(0, math.rad(degrees), 0) * pivot:Inverse() * camera.CFrame
	end
end

---An M1 of ours: turn for a moment so the swing's box reaches the side, then turn back.
function Comp.onM1()
	local hitbox = Comp.hitbox
	if not Settings.hitbox or hitbox.busy or Comp.off then
		return
	end

	hitbox.busy = true

	local ok, err = pcall(function()
		if Settings.hitboxDelay > 0 then
			task.wait(Settings.hitboxDelay / 1000)
		end

		local _, humanoid, root = Comp.parts()
		if not humanoid then
			return
		end

		local autoRotate = humanoid.AutoRotate
		humanoid.AutoRotate = false

		local angle = Settings.hitboxAngle
		local withCamera = not Settings.hitboxSilent
		hitboxTurn(root, angle, withCamera)

		task.wait(Settings.hitboxDuration / 1000)

		if humanoid.Parent and root.Parent then
			hitboxTurn(root, -angle, withCamera)
			humanoid.AutoRotate = autoRotate
		end
	end)

	hitbox.busy = false

	if not ok then
		warn("[owera] hitbox abuse: " .. tostring(err))
	end
end

---Draw or remove the outline of the box in front of the character, every frame.
function Comp.drawHitbox()
	local hitbox = Comp.hitbox
	local _, _, root = Comp.parts()

	if not (Settings.hitboxShow and root) then
		if hitbox.part then
			hitbox.part:Destroy()
			hitbox.part = nil
			hitbox.box = nil
		end

		return
	end

	if not (hitbox.part and hitbox.part.Parent) then
		local part = Instance.new("Part")
		part.Name = "OweraHitbox"
		part.Size = HITBOX_SIZE
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Parent = workspace

		local box = Instance.new("SelectionBox")
		box.Adornee = part
		box.LineThickness = 0.05
		box.Color3 = Color3.fromRGB(190, 120, 144)
		box.Transparency = 0.5
		box.Parent = part

		hitbox.part = part
		hitbox.box = box
	end

	hitbox.part.CFrame = root.CFrame * CFrame.new(0, 0, -(HITBOX_SIZE.Z / 2 - 1))
end

-- Hooks.

---The game sent an M1: Hitbox Abuse answers it. This catches the touch button as well as the mouse, because both end
---in the same message.
---@param payload any
local function onGameSend(payload)
	if type(payload) == "table" and payload.Goal == "LeftClick" then
		task.defer(Comp.onM1)
	end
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

	Comp.animation = humanoid.AnimationPlayed:Connect(function(track)
		local animation = track.Animation
		local id = animation and animation.AnimationId
		if not id then
			return
		end

		if Settings.loopV2 and string.find(id, COMP_UPPERCUT_ID, 1, true) then
			task.spawn(Comp.runLoop)
		elseif Settings.lethalDash and string.find(id, COMP_LETHAL_ID, 1, true) then
			task.spawn(Comp.runLethal)
		end
	end)
end

---Start the features.
function Comp.start()
	Comp.off = false

	Comp.added = localPlayer.CharacterAdded:Connect(function(character)
		Comp.loop.busy = false
		Comp.lethal.busy = false
		task.spawn(compHook, character)
	end)

	if localPlayer.Character then
		task.spawn(compHook, localPlayer.Character)
	end

	-- Whether another fighter is blocking, a few times a second.
	local elapsed = 0
	Comp.checker = runService.Heartbeat:Connect(function(dt)
		if not (Settings.loopV2 or Settings.lethalDash) then
			Comp.blocked = false
			return
		end

		elapsed += dt
		if elapsed >= 0.12 then
			elapsed = 0
			Comp.blocked = Comp.scanBlock()
		end
	end)

	Comp.renderer = runService.RenderStepped:Connect(Comp.drawHitbox)

	-- The game's own M1 click goes through the message hook; without hooks the mouse is used instead.
	if hookmetamethod and getnamecallmethod and newcclosure then
		Comp.namecall = true
		local original
		original = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
			if Comp.namecall and getnamecallmethod() == "FireServer" and not (checkcaller and checkcaller()) then
				local ok, name = pcall(function()
					return self.Name
				end)
				if ok and name == "Communicate" then
					onGameSend((...))
				end
			end

			return original(self, ...)
		end))
	else
		Comp.input = userInputService.InputBegan:Connect(function(input, processed)
			if input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then
				task.defer(Comp.onM1)
			end
		end)
	end
end

---Stop the features and give back what they held.
function Comp.reset()
	Comp.off = true
	Comp.namecall = false

	for _, key in ipairs({ "animation", "added", "checker", "renderer", "input" }) do
		if Comp[key] then
			Comp[key]:Disconnect()
			Comp[key] = nil
		end
	end

	for _, feature in ipairs({ Comp.loop, Comp.lethal }) do
		if feature.lock then
			feature.lock()
			feature.lock = nil
		end

		feature.busy = false
	end

	Comp.hitbox.busy = false
	if Comp.hitbox.part then
		Comp.hitbox.part:Destroy()
		Comp.hitbox.part = nil
		Comp.hitbox.box = nil
	end

	local _, humanoid = Comp.parts()
	if humanoid then
		humanoid.AutoRotate = true
	end
end

-- Lifecycle.

---Everything happens once a frame.
---@param dt number
local function onHeartbeat(dt)
	local now = os.clock()
	local ok, message = pcall(AutoBlock.step, now, getSelf())
	if not ok and now - (Owera.errorAt or 0) > 5 then
		Owera.errorAt = now
		warn("[owera] auto block: " .. tostring(message))
	end

	Gui.tick(now)
end

---Side dash M1 and the turn toward the dasher run before the physics step as well, so a dash is answered a frame sooner.
---@param dt number
local function onPreSimulation(dt)
	if not Settings.sideM1 and not Settings.bdcM1 then
		return
	end

	local now = os.clock()
	local ok, message = pcall(function()
		local myPos = getSelf()
		SideDash.step(now, myPos)
		Bdc.step(now, myPos)
		Face.step(now)
	end)
	if not ok and now - (Owera.errorAt or 0) > 5 then
		Owera.errorAt = now
		warn("[owera] side dash: " .. tostring(message))
	end
end

---Let go of everything and remove the script.
function Owera.detach()
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end

	table.clear(connections)
	for model in pairs(Enemies.byModel) do
		Enemies.remove(model)
	end

	AutoBlock.reset()
	Reach.stop()
	Comp.reset()
	Config.save()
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
	connect(userInputService.InputBegan, Reach.onClick)
	connect(runService.PreSimulation, onPreSimulation)
	connect(runService.Heartbeat, onHeartbeat)
	connect(localPlayer.CharacterRemoving, function()
		AutoBlock.reset()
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
