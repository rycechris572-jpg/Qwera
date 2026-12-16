-- Owera Rage — fork of Owera v0.5.0 with the RAGE tab layered on top.
-- Base: Auto Block, Side Dash M1, Shove M1, Consecutive Block, BDC M1, Interrupt, Whitelist.
-- RAGE: Kill Aura, God Block, Air Juggle, Finisher, Aggressive Interrupt, Speed Hack, Anti-Ragdoll Block, Anti-Ragdoll Jump.
-- Whitelist gates every fire — rage features go through send() like everything else.

if not shared then
	return warn("No shared, no script.")
end

local Owera = {}

if shared.Owera then
	pcall(shared.Owera.detach)
end

local VERSION = "0.6.0-rage"
local CONFIG_FOLDER = "owera"
local CONFIG_FILE = CONFIG_FOLDER .. "/config.json"
local BLOCK_KEY = Enum.KeyCode.F

local M1_GAP = 0.10
local M1_HOLD = 0.05
local M1_RESUME = 0.22

local BARRAGE_RANGE = 18
local BARRAGE_LEAVE = 5
local BARRAGE_GRACE = 0.08
local BARRAGE_CAP = 5
local FAR_DASH_RANGE = 28
local DASH_HOLD = 0.35
local RENEW = 0.15

local AFTER_WINDOW = 0.5
local FACE_FOR = 0.12

local SWING_HOLD = 0.55
local SHORT_HOLD = 0.28
local LONG_HOLD = 1.0
local FACING_DOT = 0.5

local MOVE_RANGE = 10

local SHOVE_IDS = { [10471336737] = true }
local CONSEC_IDS = { [10466974800] = true }

local SHOVE_COOLDOWN = 0.35
local SHOVE_RETRY = 0.15

local CONSEC_RENEW = 0.15
local CONSEC_LEAVE = 8

local AIM_ANGLE = math.rad(70)
local AIM_MAX = math.rad(115)
local HITBOX_HALF = 2.5
local CLOSE_ANY = 5

local IGNORE_IDS = { [10468665991] = true, [10503381238] = true, [13379003796] = true }

local SWING_IDS = {
	[10469493270] = true, [10469630950] = true, [10469639222] = true, [10469643643] = true,
	[13532562418] = true, [13532600125] = true, [13532604085] = true, [13294471966] = true,
	[13491635433] = true, [13296577783] = true, [13295919399] = true, [13295936866] = true,
	[13370310513] = true, [13390230973] = true, [13378751717] = true, [13378708199] = true,
	[14004222985] = true, [13997092940] = true, [14001963401] = true, [14136436157] = true,
	[15259161390] = true, [15240216931] = true, [15240176873] = true, [15162694192] = true,
	[16515503507] = true, [16515520431] = true, [16515448089] = true, [16552234590] = true,
	[17889458563] = true, [17889461810] = true, [17889471098] = true, [17889290569] = true,
	[123005629431309] = true, [100059874351664] = true, [104895379416342] = true,
}

local SHORT_IDS = { [13380255751] = true, [134775406437626] = true }

local LONG_IDS = {
	[10468665991] = true, [10466974800] = true, [10471336737] = true, [12510170988] = true,
	[12272894215] = true, [12296882427] = true, [12307656616] = true, [101588604872680] = true,
	[105442749844047] = true, [109617620932970] = true, [131820095363270] = true, [135289891173395] = true,
	[125955606488863] = true, [12534735382] = true, [12502664044] = true, [12509505723] = true,
	[12618271998] = true, [12684390285] = true, [13376869471] = true, [13294790250] = true,
	[13376962659] = true, [13501296372] = true, [13556985475] = true, [145162735010] = true,
	[14046756619] = true, [14299135500] = true, [14351441234] = true, [15290930205] = true,
	[15145462680] = true, [15295895753] = true, [15295336270] = true, [16139108718] = true,
	[16515850153] = true, [16431491215] = true, [16597322398] = true, [16597912086] = true,
	[17799224866] = true, [17838006839] = true, [17857788598] = true, [18179181663] = true,
	[113166426814229] = true, [116753755471636] = true, [116153572280464] = true, [114095570398448] = true,
	[77509627104305] = true,
}

local SIDE_IDS = { [10480793962] = true, [10480796021] = true }
local BACK_IDS = { [10491993682] = true }

local function setOf(names)
	local set = {}
	for _, name in ipairs(names) do
		set[name] = true
	end
	return set
end

local INTERRUPT_MOVES = setOf({
	"Shove", "Normal Punch", "Uppercut", "Flowing Water", "Lethal Whirlwind Stream", "Hunter's Grasp", "Doom Dive",
	"Crowd Buster", "Hammer Heel", "Binding Cloth", "Jet Dive", "Blitz Shot", "Ignition Burst", "Flash Strike",
	"Scatter", "Explosive Shuriken", "Homerun", "Beatdown", "Four Ball", "Quick Slice", "Atmos Cleave", "Pinpoint Cut",
	"Crushing Pull", "Windstorm Fury", "Stone Coffin", "Expulsive Push", "GoPush", "Vanishing Kick", "Whirlwind Drop",
	"Head First", "Weboom", "Plasma Cannon", "Trinity Tear", "Twin Burst", "TornadoBind",
})

local BARRAGE_MOVES = setOf({ "Consecutive Punches", "Machine Gun Blows", "Bullet Barrage" })
local DASH_FLAGS = setOf({ "dodgevelocity", "InDash", "SideDash" })

local IGNORE_LOCAL = setOf({ "Counter", "HunterCounter", "DoingEmote", "CancelEmote", "CancelEmote2", "BeingLaunched", "Ragdoll", "Freeze", "BarrageBind" })
local IGNORE_ENEMY = setOf({ "DoingEmote", "CancelEmote", "CancelEmote2", "BeingLaunched", "Freeze" })
local IGNORE_M1 = setOf({ "Counter", "AbsoluteImmortal", "AtomicCounter", "HunterCounter", "UpFrames", "Ragdoll", "ForceField", "CanBringUp" })

local STATUS_KIND = { M1ing = "M1", NoBlock = "NOBLOCK" }
for name in pairs(INTERRUPT_MOVES) do STATUS_KIND[name] = "INTERRUPT" end
for name in pairs(BARRAGE_MOVES) do STATUS_KIND[name] = "BARRAGE" end
for name in pairs(DASH_FLAGS) do STATUS_KIND[name] = "DASH" end

local SIDE_START_WINDOW = 0.25
local SIDE_CLOSE_WINDOW = 0.45
local SIDE_COOLDOWN = 0.15
local SIDE_AIM_DOT = 0.2

local FLAT = Vector3.new(1, 0, 1)
local SIDE_BURST_SPEED = 26
local SIDE_BURST_JUMP = 14
local SIDE_CLOSE_SPEED = 22
local SIDE_CLOSE_JUMP = 12
local SIDE_KEEN_SPEED = 18
local SIDE_KEEN_JUMP = 9
local SIDE_MARK_KEEN = 0.25
local SIDE_SIDEWAYS = 0.85

local SIDE_HURT_QUIET = 0.35
local SIDE_AWAY_SPEED = 5

local SIDE_LOOKAHEAD = 0.15
local SIDE_CLOSE_SLACK = 4
local SIDE_REACH_SLACK = 10

local SIDE_RETRY = 0.15
local SIDE_CLOSE_RETRY = 0.25
local SIDE_HOLD = 0.04
local SIDE_LEAD = 0.12
local SIDE_LEAD_CAP = 4

local SIDE_SCAN = 0.02
local SIDE_TRACK_LIFE = 0.4

local SIDE_NO_M1 = setOf({ "Counter", "AtomicCounter", "HunterCounter" })

local ART = { bg = "" }

local playersService = game:GetService("Players")
local runService = game:GetService("RunService")
local userInputService = game:GetService("UserInputService")
local httpService = game:GetService("HttpService")
local tweenService = game:GetService("TweenService")
local statsService = game:GetService("Stats")
local coreGui = game:GetService("CoreGui")

local localPlayer = playersService.LocalPlayer
local connections = {}
local M1 = { nextAt = 0, sentAt = 0, lastEnemy = nil, lastEnemyAt = 0 }
local generation = 0
local detached = false

local Settings = {
	autoBlock = false, markers = true, animations = true,
	blockRange = 9, chaseRange = 15, animDistance = 20, blockHold = 250,
	barrageBlock = true, dashPredict = false, autoM1 = false, faceAttacker = true,
	shoveM1 = false, shoveDelay = 60,
	consecBlock = false, consecChance = 100,
	sideM1 = false, bdcM1 = false, bdcReach = 12,
	closeMode = true, closeRange = 15, closeDelay = 0,
	farMode = false, farRange = 40, farDelay = 0,
	whitelistEnabled = false, whitelistIds = "",
	-- RAGE
	killAura = false, killAuraRange = 12,
	godBlock = false, godBlockRange = 20,
	airJuggle = false,
	finisher = false, finisherHP = 30,
	aggroInterrupt = false,
	speedHack = false, speedAmount = 40,
	antiRagdollBlock = false,
	antiRagdollJump = false,
	keyMenu = "RightShift", keyAutoBlock = "None", keySideM1 = "None", keyBdcM1 = "None",
}

local DEFAULTS = {}
for key, value in pairs(Settings) do DEFAULTS[key] = value end

local RANGES = {
	blockRange = { 5, 20 }, chaseRange = { 9, 30 }, animDistance = { 5, 30 },
	blockHold = { 100, 500 }, shoveDelay = { 50, 400 }, consecChance = { 0, 100 },
	bdcReach = { 4, 30 }, closeRange = { 3, 40 }, closeDelay = { 0, 300 },
	farRange = { 10, 60 }, farDelay = { 0, 300 },
	killAuraRange = { 5, 30 }, godBlockRange = { 5, 30 },
	finisherHP = { 5, 80 }, speedAmount = { 16, 200 },
}

local Stats = { blocks = 0, afters = 0, interrupts = 0, shoves = 0, consecs = 0, sideM1 = 0, bdc = 0, bdcLast = "none yet", sideLag = "none yet", last = "nothing yet", lastAt = nil }

local function connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(connections, connection)
	return connection
end

local function trackDelay(seconds, callback)
	local gen = generation
	task.delay(seconds, function()
		if gen ~= generation then return end
		callback()
	end)
end

local function writeSafe(path, text)
	local temp = path .. ".tmp"
	return (pcall(function()
		writefile(temp, text)
		if readfile(temp) ~= text then error("the copy did not read back") end
		writefile(path, text)
		if delfile and isfile(temp) then delfile(temp) end
	end))
end

local function validKey(name)
	if name == "None" then return true end
	if type(name) ~= "string" then return false end
	local ok, key = pcall(function() return Enum.KeyCode[name] end)
	return ok and key ~= nil
end

local Config = { lastText = nil, queued = false }

function Config.load()
	if not (isfile and readfile) then return end
	local data
	for _, path in ipairs({ CONFIG_FILE, CONFIG_FILE .. ".tmp" }) do
		if isfile(path) then
			local ok, decoded = pcall(function() return httpService:JSONDecode(readfile(path)) end)
			if ok and type(decoded) == "table" then data = decoded; break end
		end
	end
	if not data then return end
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
end

function Config.save()
	if not writefile then return end
	pcall(function()
		if isfolder and makefolder and not isfolder(CONFIG_FOLDER) then makefolder(CONFIG_FOLDER) end
		local text = httpService:JSONEncode(Settings)
		if text ~= Config.lastText and writeSafe(CONFIG_FILE, text) then Config.lastText = text end
	end)
end

function Config.queueSave()
	if Config.queued then return end
	Config.queued = true
	task.delay(1, function() Config.queued = false; Config.save() end)
end

local function parseWhitelist()
	local set = {}
	for entry in string.gmatch(Settings.whitelistIds or "", "([^,]+)") do
		local trimmed = string.gsub(entry, "%s+", "")
		local num = tonumber(trimmed)
		if num and num > 0 then set[num] = true end
	end
	return set
end

local function isWhitelisted()
	if not Settings.whitelistEnabled then return true end
	local id = localPlayer and localPlayer.UserId
	if not id then return false end
	return parseWhitelist()[id] == true
end

local PRESS = { Goal = "KeyPress", Key = BLOCK_KEY }
local RELEASE = { Goal = "KeyRelease", Key = BLOCK_KEY }

local function getCommunicate()
	local character = localPlayer.Character
	return character and character:FindFirstChild("Communicate")
end

local function send(payload)
	if not detached and not isWhitelisted() then return false end
	local communicate = getCommunicate()
	if not communicate then return false end
	communicate:FireServer(payload)
	return true
end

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

local function selfDown()
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return true end
	local ok, state = pcall(humanoid.GetState, humanoid)
	return ok and DOWN_STATES[state] == true
end

local Block = { holding = false, holds = {}, floors = {}, pausedUntil = 0 }

function Block.update(now)
	local latest = 0
	for owner, deadline in pairs(Block.holds) do
		if deadline <= now then Block.holds[owner] = nil
		elseif deadline > latest then latest = deadline end
	end
	if latest > 0 then
		if not Block.holding and now >= Block.pausedUntil and send(PRESS) then Block.holding = true end
		return
	end
	if Block.holding then Block.holding = false; send(RELEASE) end
end

function Block.hold(owner, seconds, now, floor)
	Block.holds[owner] = now + seconds
	Block.floors[owner] = floor and now + floor or nil
	Block.pausedUntil = 0
	Block.update(now)
end

function Block.keep(owner, seconds, now)
	Block.holds[owner] = now + seconds
	Block.update(now)
end

function Block.cut(owner, now, force)
	if Block.holds[owner] == nil then return end
	local floor = Block.floors[owner]
	if not force and floor and now < floor then Block.holds[owner] = floor
	else Block.holds[owner] = nil; Block.floors[owner] = nil end
	Block.update(now)
end

function Block.reset()
	table.clear(Block.holds)
	table.clear(Block.floors)
	Block.pausedUntil = 0
	if Block.holding then Block.holding = false; send(RELEASE) end
end

local firedThisFrame = setmetatable({}, { __mode = "k" })

local function canFireM1(record, now)
	if M1.nextAt > now then return false end
	if record and firedThisFrame[record] and now - firedThisFrame[record] < 0.02 then return false end
	return true
end

local function sendM1(hold, record)
	local now = os.clock()
	if now < M1.nextAt or not getCommunicate() or selfDown() then return false end
	if record and firedThisFrame[record] and now - firedThisFrame[record] < 0.02 then return false end
	M1.nextAt = now + math.max(M1_GAP, hold + 0.02)
	M1.sentAt = now
	M1.lastEnemy = record
	M1.lastEnemyAt = now
	if record then firedThisFrame[record] = now end
	if Block.holding then
		Block.holding = false
		Block.pausedUntil = now + M1_RESUME
		send(RELEASE)
	end
	if not send({ Goal = "LeftClick", Mobile = true }) then return false end
	trackDelay(hold, function() send({ Goal = "LeftClickRelease", Mobile = true }) end)
	return true
end

local AutoBlock = { barrages = {}, afters = {} }
local Enemies = { byModel = {} }

local function enforceWhitelist()
	if Settings.whitelistEnabled and not isWhitelisted() then AutoBlock.reset() end
end

local function hasChild(model, set)
	for _, child in ipairs(model:GetChildren()) do if set[child.Name] then return true end end
	return false
end

local function movingToward(root, myPos)
	local toMe = myPos - root.Position
	if toMe.Magnitude < 0.01 then return true end
	local direction = toMe.Unit
	local velocity = root.AssemblyLinearVelocity
	if velocity.Magnitude >= 0.5 and velocity.Unit:Dot(direction) > 0.1 then return true end
	return root.CFrame.LookVector:Dot(direction) > 0.15
end

local function answerable(record)
	local character = localPlayer.Character
	if not character or selfDown() or hasChild(character, IGNORE_LOCAL) then return false end
	return record.root.Parent ~= nil and record.humanoid.Health > 0 and not hasChild(record.model, IGNORE_ENEMY)
end

local function canM1(record)
	local character = localPlayer.Character
	if character and character:FindFirstChild("CanBringUp") then return false end
	return not hasChild(record.model, IGNORE_M1)
end

local function noteAnswer(record, kind, how)
	if kind == "INTERRUPT" then Stats.interrupts += 1
	elseif kind == "AFTER" then Stats.afters += 1
	elseif kind == "SHOVE" then Stats.shoves += 1
	elseif kind == "CONSEC" then Stats.consecs += 1
	else Stats.blocks += 1 end
	Stats.last = record.model.Name .. ", " .. how
	Stats.lastAt = os.clock()
end

local Face = { target = nil, untilAt = 0, restore = false, lead = 0 }

local function selfHumanoid()
	local character = localPlayer.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

function Face.start(root, seconds, now, lead)
	if not Settings.faceAttacker or not root then return end
	Face.target = root
	Face.lead = lead or 0
	Face.untilAt = math.max(Face.untilAt, now + seconds)
	if not Face.restore then
		local humanoid = selfHumanoid()
		if humanoid then Face.restore = true; humanoid.AutoRotate = false end
	end
end

function Face.stop()
	Face.target = nil; Face.lead = 0; Face.untilAt = 0
	if Face.restore then
		Face.restore = false
		local humanoid = selfHumanoid()
		if humanoid and humanoid.Health > 0 then humanoid.AutoRotate = true end
	end
end

function Face.step(now)
	if not Settings.faceAttacker then
		if Face.restore then Face.stop() end
		return
	end
	local target = Face.target
	if not target then return end
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if now >= Face.untilAt or not root or not target.Parent then Face.stop(); return end
	local position = target.Position
	if Face.lead > 0 then
		local ahead = target.AssemblyLinearVelocity * FLAT * Face.lead
		if ahead.Magnitude > SIDE_LEAD_CAP then ahead = ahead.Unit * SIDE_LEAD_CAP end
		position += ahead
	end
	local aim = Vector3.new(position.X, root.Position.Y, position.Z)
	if (aim - root.Position).Magnitude > 0.1 then root.CFrame = CFrame.new(root.Position, aim) end
end

local function pulse(record, seconds, now)
	record.pulseOwner = record.pulseOwner or {}
	Block.hold(record.pulseOwner, seconds, now, seconds)
	Face.start(record.root, seconds, now)
end

local function queueAfter(record, at, force)
	if not Settings.autoM1 and not force then return end
	if force and Settings.sideM1 and record.sideAt and os.clock() - record.sideAt < SIDE_COOLDOWN * 2 then return end
	if not AutoBlock.afters[record] then AutoBlock.afters[record] = { at = at, expiresAt = at + AFTER_WINDOW } end
end

local function stepAfters(now)
	for record, item in pairs(AutoBlock.afters) do
		if not record.alive or now >= item.expiresAt or not Settings.autoBlock then
			AutoBlock.afters[record] = nil
		elseif now >= item.at then
			if not canM1(record) then AutoBlock.afters[record] = nil
			else
				Face.start(record.root, FACE_FOR, now)
				if sendM1(M1_HOLD, record) then
					noteAnswer(record, "AFTER", "m1")
					AutoBlock.afters[record] = nil
				end
			end
		end
	end
end

local function aimDot(enemyRoot, myPos)
	local toMe = myPos - enemyRoot.Position
	local flat = Vector3.new(toMe.X, 0, toMe.Z)
	local look = enemyRoot.CFrame.LookVector
	local lookFlat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 or lookFlat.Magnitude < 0.01 then return 1 end
	return math.clamp(lookFlat.Unit:Dot(flat.Unit), -1, 1)
end

local function isAimedAt(enemyRoot, myPos, distance)
	if distance <= CLOSE_ANY then return true end
	local limit = math.min(AIM_ANGLE + math.atan(HITBOX_HALF / distance), AIM_MAX)
	return math.acos(aimDot(enemyRoot, myPos)) <= limit
end

local Moves = {}
local Shove = { list = {} }
local Consec = { list = {} }

local function answerShove(record, delay)
	if not canM1(record) then return true end
	Face.start(record.root, FACE_FOR, os.clock())
	if not sendM1(M1_HOLD, record) then return false end
	noteAnswer(record, "SHOVE", string.format("shove, %d ms", delay))
	return true
end

local function startShove(record, track, myPos, now)
	if record.shoveAt and now - record.shoveAt < SHOVE_COOLDOWN then return end
	local distance = (record.root.Position - myPos).Magnitude
	if distance > MOVE_RANGE or not isAimedAt(record.root, myPos, distance) then return end
	record.shoveAt = now
	local delay = math.clamp(Settings.shoveDelay, 50, 400)
	local dueAt = now + delay / 1000
	table.insert(Shove.list, { record = record, track = track, delay = delay, dueAt = dueAt, expiresAt = dueAt + SHOVE_RETRY })
end

local function processShove(now)
	for index = #Shove.list, 1, -1 do
		local item = Shove.list[index]
		local record = item.record
		local gone = now > item.expiresAt or not record.alive or not answerable(record) or not item.track.IsPlaying
		if gone or not Settings.shoveM1 then table.remove(Shove.list, index)
		elseif now >= item.dueAt and answerShove(record, item.delay) then table.remove(Shove.list, index) end
	end
end

local function stepConsec(entry, now, myPos)
	local record, track = entry.record, entry.track
	if entry.over or not record.alive or not Settings.consecBlock or not answerable(record) then return true end
	local position = track.TimePosition
	if not track.IsPlaying or position + 0.03 < entry.lastPos then return true end
	entry.lastPos = position
	local distance = (record.root.Position - myPos).Magnitude
	if entry.holding then
		if distance > MOVE_RANGE + CONSEC_LEAVE then return true end
		Block.keep(entry, CONSEC_RENEW, now)
		Face.start(record.root, CONSEC_RENEW, now)
		return false
	end
	if distance > MOVE_RANGE or not isAimedAt(record.root, myPos, distance) then return false end
	entry.holding = true
	Block.hold(entry, CONSEC_RENEW, now)
	Face.start(record.root, CONSEC_RENEW, now)
	noteAnswer(record, "CONSEC", "consecutive block")
	return false
end

local function startConsec(record, track, myPos, now)
	if math.random(100) > math.clamp(Settings.consecChance, 0, 100) then return end
	local entry = { record = record, track = track, lastPos = track.TimePosition, holding = false, over = false }
	if stepConsec(entry, now, myPos) then Block.cut(entry, now, true); return end
	table.insert(Consec.list, entry)
	pcall(function()
		track.Stopped:Once(function() entry.over = true; Block.cut(entry, os.clock(), true) end)
	end)
end

function Moves.step(now, myPos)
	local punches = Consec.list
	for index = #punches, 1, -1 do
		local entry = punches[index]
		if not myPos or stepConsec(entry, now, myPos) then
			table.remove(punches, index)
			Block.cut(entry, now, true)
		end
	end
	if Settings.shoveM1 and myPos then processShove(now)
	elseif #Shove.list > 0 then table.clear(Shove.list) end
end

function Moves.onTrack(record, track, id)
	local isShove = Settings.shoveM1 and SHOVE_IDS[id] == true
	local isConsec = Settings.consecBlock and CONSEC_IDS[id] == true
	if not isShove and not isConsec then return false end
	local myPos = getSelf()
	if myPos and answerable(record) then
		local now = os.clock()
		if isShove then startShove(record, track, myPos, now) end
		if isConsec then startConsec(record, track, myPos, now) end
	end
	return isConsec
end

function Moves.reset()
	local now = os.clock()
	for _, entry in ipairs(Consec.list) do entry.over = true; Block.cut(entry, now, true) end
	table.clear(Consec.list)
	table.clear(Shove.list)
end

local function startBarrage(record, now)
	if AutoBlock.barrages[record] then return end
	local entry = { startedAt = now, owner = {} }
	AutoBlock.barrages[record] = entry
	Block.hold(entry.owner, RENEW, now)
	Face.start(record.root, RENEW, now)
	noteAnswer(record, "BLOCK", "barrage")
end

local function endBarrage(record, entry, now, answer)
	Block.cut(entry.owner, now, true)
	AutoBlock.barrages[record] = nil
	if answer and record.alive and canM1(record) then
		Face.start(record.root, FACE_FOR, now)
		if sendM1(M1_HOLD, record) then noteAnswer(record, "AFTER", "barrage") end
	end
end

local function stepBarrages(now, myPos)
	for record, entry in pairs(AutoBlock.barrages) do
		local distance = myPos and record.alive and (record.root.Position - myPos).Magnitude or math.huge
		local over = not Settings.autoBlock or not Settings.barrageBlock or not record.alive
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

local function playingSideDash(record)
	for _, track in ipairs(record.humanoid:GetPlayingAnimationTracks()) do
		local id = tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
		if id and SIDE_IDS[id] then return true end
	end
	return false
end

local SideDash = { pending = {} }

local function pushPending(item)
	for i = #SideDash.pending, 1, -1 do
		if SideDash.pending[i].record == item.record then table.remove(SideDash.pending, i) end
	end
	table.insert(SideDash.pending, item)
end

local function animationId(track)
	return tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
end

local function pickZone(distance)
	if Settings.closeMode and distance <= Settings.closeRange then return Settings.closeDelay / 1000, "close" end
	if Settings.farMode and distance <= Settings.farRange then return Settings.farDelay / 1000, "far" end
	return nil, nil
end

local function dashDistance(root, myPos)
	local distance = (root.Position - myPos).Magnitude
	local velocity = root.AssemblyLinearVelocity
	if not velocity then return distance end
	return math.min(distance, (root.Position + velocity * FLAT * SIDE_LOOKAHEAD - myPos).Magnitude)
end

local function canSideM1(record)
	local character = localPlayer.Character
	if character and character:FindFirstChild("CanBringUp") then return false end
	return not hasChild(record.model, SIDE_NO_M1)
end

local function movingAway(record, myPos)
	local velocity = record.root.AssemblyLinearVelocity
	if not velocity then return false end
	local flat = velocity * FLAT
	if flat.Magnitude < SIDE_BURST_SPEED - 4 then return false end
	local offset = (myPos - record.root.Position) * FLAT
	if offset.Magnitude < 0.1 then return false end
	return flat:Dot(offset.Unit) < -SIDE_AWAY_SPEED
end

local function answerSideImmediate(record, zone, seenAt, age, now)
	if not Settings.sideM1 or not record.alive or not answerable(record) or not canSideM1(record) then return true end
	local gapClosed = M1.nextAt <= now
	Face.start(record.root, FACE_FOR, now, SIDE_LEAD)
	Face.step(now)
	if not gapClosed then
		pushPending({ record = record, zone = zone, seenAt = seenAt, age = age,
			dueAt = M1.nextAt, expiresAt = now + (zone == "close" and SIDE_CLOSE_RETRY or SIDE_RETRY), immediate = true })
		return false
	end
	if not sendM1(SIDE_HOLD, record) then
		if M1.nextAt > now then
			pushPending({ record = record, zone = zone, seenAt = seenAt, age = age,
				dueAt = M1.nextAt, expiresAt = now + (zone == "close" and SIDE_CLOSE_RETRY or SIDE_RETRY), immediate = true })
		end
		return false
	end
	Stats.sideM1 += 1
	local waited = math.floor((now - seenAt) * 1000 + 0.5)
	if age then Stats.sideLag = string.format("seen +%d ms in, sent +%d ms", math.floor(age * 1000 + 0.5), waited)
	else Stats.sideLag = string.format("by movement, sent +%d ms", waited) end
	Stats.last = record.model.Name .. ", side dash " .. zone
	Stats.lastAt = now
	AutoBlock.afters[record] = nil
	return true
end

local function startSide(record, myPos, now, age)
	if record.sideAt and now - record.sideAt < SIDE_COOLDOWN then return true end
	if isrbxactive and not isrbxactive() then return false end
	local delay, zone = pickZone(dashDistance(record.root, myPos))
	if not zone then return false end
	if age and age > (zone == "close" and SIDE_CLOSE_WINDOW or SIDE_START_WINDOW) then return true end
	if zone == "far" and (aimDot(record.root, myPos) < SIDE_AIM_DOT or movingAway(record, myPos)) then return false end
	if not answerable(record) then return false end
	record.sideAt = now
	if delay <= 0 then answerSideImmediate(record, zone, now, age, now); return true end
	Face.start(record.root, FACE_FOR + delay, now, SIDE_LEAD)
	pushPending({ record = record, zone = zone, dueAt = now + delay, seenAt = now, age = age,
		expiresAt = now + delay + SIDE_RETRY, immediate = false })
	return true
end

local function stepPending(now)
	local pending = SideDash.pending
	local snapshot = {}
	for i, item in ipairs(pending) do snapshot[i] = item end
	local toRemove = {}
	for _, item in ipairs(snapshot) do
		if now > item.expiresAt or not item.record.alive or not Settings.sideM1 then toRemove[item] = true
		elseif now >= item.dueAt then
			if answerSideImmediate(item.record, item.zone, item.seenAt, item.age, now) then toRemove[item] = true end
		end
	end
	for index = #pending, 1, -1 do
		if toRemove[pending[index]] then table.remove(pending, index) end
	end
end

function SideDash.onTrack(record, track, id)
	if not Settings.sideM1 or not SIDE_IDS[id] or record.sideDone[track] then return end
	local myPos = getSelf()
	if not myPos then return end
	if startSide(record, myPos, os.clock(), track.TimePosition) then record.sideDone[track] = true
	else record.sideTracks[track] = os.clock() end
end

function SideDash.onMarker(record, instance)
	if not Settings.sideM1 or not record.ready or not record.alive then return end
	local name = instance.Name
	if not DASH_FLAGS[name] then return end
	local myPos = getSelf()
	if not myPos then return end
	local now = os.clock()
	if name == "SideDash" or playingSideDash(record) then startSide(record, myPos, now, 0)
	else record.dashMarkAt = now end
end

local function burstSideways(record, myPos, now)
	local root, humanoid = record.root, record.humanoid
	if record.lastHealth and humanoid.Health < record.lastHealth then record.hurtAt = now end
	record.lastHealth = humanoid.Health
	local velocity = root.AssemblyLinearVelocity * FLAT
	if velocity.Magnitude < 1 and record.motionPos and now > record.motionAt then
		velocity = (root.Position - record.motionPos) * FLAT / (now - record.motionAt)
	end
	record.motionPos, record.motionAt = root.Position, now
	local previous = record.planar or velocity
	local older = record.planarOlder or previous
	local oldest = record.planarOldest or older
	record.planarOldest, record.planarOlder, record.planar = older, previous, velocity
	local close = (root.Position - myPos).Magnitude <= (Settings.closeMode and Settings.closeRange or 0) + SIDE_CLOSE_SLACK
	local keen = record.dashMarkAt and now - record.dashMarkAt < SIDE_MARK_KEEN
	local speed = keen and SIDE_KEEN_SPEED or (close and SIDE_CLOSE_SPEED or SIDE_BURST_SPEED)
	local leap = keen and SIDE_KEEN_JUMP or (close and SIDE_CLOSE_JUMP or SIDE_BURST_JUMP)
	if velocity.Magnitude < speed or now - (record.hurtAt or 0) <= SIDE_HURT_QUIET then return false end
	if math.max((velocity - previous).Magnitude, (velocity - older).Magnitude, (velocity - oldest).Magnitude) < leap then return false end
	local state = humanoid:GetState()
	if state == Enum.HumanoidStateType.Ragdoll or state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.PlatformStanding then return false end
	local look = root.CFrame.LookVector * FLAT
	local along = look.Magnitude >= 0.1 and look.Unit:Dot(velocity.Unit) or 0
	return math.abs(along) < SIDE_SIDEWAYS
end

function SideDash.step(now, myPos)
	if not Settings.sideM1 then
		if #SideDash.pending > 0 then table.clear(SideDash.pending) end
		return
	end
	if not myPos then return end
	stepPending(now)
	local closeRange = Settings.closeMode and Settings.closeRange or 0
	local reach = SIDE_REACH_SLACK + math.max(closeRange, Settings.farMode and Settings.farRange or 0)
	for model, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and model ~= localPlayer.Character and record.root.Parent and record.humanoid.Health > 0 then
			local distance = (record.root.Position - myPos).Magnitude
			if distance <= reach then
				for track, seenAt in pairs(record.sideTracks) do
					if not track.IsPlaying or now - seenAt > SIDE_TRACK_LIFE or record.sideDone[track] then record.sideTracks[track] = nil
					elseif startSide(record, myPos, now, track.TimePosition) then record.sideDone[track] = true; record.sideTracks[track] = nil end
				end
				if distance <= closeRange + SIDE_REACH_SLACK and now - (record.scanAt or 0) >= SIDE_SCAN then
					record.scanAt = now
					for _, track in ipairs(record.humanoid:GetPlayingAnimationTracks()) do
						local id = animationId(track)
						if id and SIDE_IDS[id] and not record.sideDone[track] and not record.sideTracks[track] then SideDash.onTrack(record, track, id) end
					end
				end
				if burstSideways(record, myPos, now) then startSide(record, myPos, now, nil) end
			else
				record.planar, record.planarOlder, record.planarOldest, record.motionPos = nil, nil, nil, nil
			end
		end
	end
end

function SideDash.reset()
	table.clear(SideDash.pending)
	for _, record in pairs(Enemies.byModel) do table.clear(record.sideTracks); record.sideAt = nil end
end

local Bdc = {
	active = {}, memory = shared.OweraBdc or {},
	ping = { at = -1, value = 0 }, ownHurtAt = 0, ownHealth = nil, speed = 60,
	WINDOW = 0.45, LATE = 0.4, SLACK = 0.16, CUT = 0.2, TRACK = 25,
	LENGTH = 0.45, STARTUP = 0.04, LEAD_CAP = 0.5, RETRY = 0.08, COOLDOWN = 0.3,
	REACTION = 0.2, MIN_SPEED = 26, MIN_JUMP = 13, BACKWARD = -0.6, HURT_QUIET = 0.35, SETTLE = 0.4,
}
shared.OweraBdc = Bdc.memory

function Bdc.lead(now)
	if now - Bdc.ping.at >= 0.5 then
		Bdc.ping.at = now
		local ok, value = pcall(function() return statsService.Network.ServerStatsItem["Data Ping"]:GetValue() end)
		Bdc.ping.value = ok and type(value) == "number" and math.clamp(value / 2000, 0, 0.12) or 0
	end
	return Bdc.ping.value
end

function Bdc.bonus(model)
	local memory = Bdc.memory[model.Name]
	return memory and memory.bonus or 0
end

function Bdc.blocking(model)
	if model:GetAttribute("Blocking") or model:FindFirstChild("Blocking") then return true end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then return false end
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		if string.find(string.lower(track.Name), "block", 1, true) and track.WeightCurrent > 0.1 then return true end
	end
	return false
end

function Bdc.learn(record, firedAt)
	if not record.model.Parent or Bdc.blocking(record.model) or hasChild(record.model, SIDE_NO_M1) or Bdc.ownHurtAt >= firedAt then return end
	local memory = Bdc.memory[record.model.Name]
	if not memory then memory = { bonus = 0, hits = 0, whiffs = 0, clean = 0 }; Bdc.memory[record.model.Name] = memory end
	if (record.hurtAt or 0) >= firedAt then
		memory.hits += 1; memory.clean += 1
		if memory.clean >= 4 then memory.clean = 0; memory.bonus = math.max(memory.bonus - 0.004, 0) end
	else
		memory.whiffs += 1; memory.clean = 0
		memory.bonus = math.min(memory.bonus + 0.015, 0.12)
	end
end

function Bdc.isMove(record, track, id, now)
	if BACK_IDS[id] or SIDE_IDS[id] then return false end
	local listed = SWING_IDS[id] or SHORT_IDS[id] or LONG_IDS[id]
	local action = track.Priority == Enum.AnimationPriority.Action or track.Priority == Enum.AnimationPriority.Action2
		or track.Priority == Enum.AnimationPriority.Action3 or track.Priority == Enum.AnimationPriority.Action4
	if not listed and not action then return false end
	if record.model:FindFirstChild("Ragdoll") or hasChild(record.model, IGNORE_ENEMY) then return false end
	if now - (record.hurtAt or 0) < Bdc.REACTION then return false end
	return listed or now - (M1.sentAt or 0) >= Bdc.REACTION
end

function Bdc.confirm(record, how, now, speed)
	if record.bdcAt and now - record.bdcAt < Bdc.COOLDOWN then return end
	local myPos = getSelf()
	if not myPos or ((record.root.Position - myPos) * FLAT).Magnitude > Bdc.TRACK then return end
	record.bdcAt = now; record.bdcDash = nil
	local entry = { record = record, how = how, startedAt = now, speed = math.clamp(speed or Bdc.speed, 35, 90) }
	Bdc.active[record] = entry
	Bdc.advance(entry, now, myPos)
end

function Bdc.advance(entry, now, myPos)
	local record = entry.record
	local humanoid, root = record.humanoid, record.root
	local elapsed = now - entry.startedAt
	local interrupted = (record.hurtAt or 0) > entry.startedAt or record.model:FindFirstChild("Ragdoll")
	if not Settings.bdcM1 or not record.alive or not root.Parent or humanoid.Health <= 0 or interrupted or elapsed > Bdc.LENGTH + Bdc.RETRY then
		Bdc.active[record] = nil
		return
	end
	if not answerable(record) or not canM1(record) or not canSideM1(record) then return end
	local character = localPlayer.Character
	local myRoot = character and character:FindFirstChild("HumanoidRootPart")
	if not myRoot then return end
	local look = root.CFrame.LookVector * FLAT
	local measured = root.AssemblyLinearVelocity * FLAT
	local direction = look.Magnitude > 0.1 and -look.Unit or Vector3.zero
	local speed = entry.speed
	if measured.Magnitude >= 20 then direction = measured.Unit; speed = measured.Magnitude * 0.35 + entry.speed * 0.65 end
	local flatOffset = (root.Position - myPos) * FLAT
	local lookahead = math.clamp(Bdc.lead(now) + Bdc.STARTUP + Bdc.bonus(record.model), 0, Bdc.LEAD_CAP)
	local travel = math.min(lookahead, math.max(Bdc.LENGTH - elapsed, 0))
	local mine = myRoot.AssemblyLinearVelocity * FLAT
	local landing = (flatOffset + direction * speed * travel - mine * Bdc.STARTUP).Magnitude
	if landing > Settings.bdcReach then return end
	Face.start(root, FACE_FOR, now, SIDE_LEAD)
	Face.step(now)
	if not sendM1(SIDE_HOLD, record) then
		if M1.nextAt <= now then Bdc.active[record] = nil end
		return
	end
	Bdc.active[record] = nil
	Stats.bdc += 1
	Stats.bdcLast = string.format("%s, %s, %.0f studs", record.model.Name, entry.how, landing)
	Stats.last = record.model.Name .. ", backdash cancel"
	Stats.lastAt = now
	AutoBlock.afters[record] = nil
	trackDelay(Bdc.SETTLE, function() Bdc.learn(record, now) end)
end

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

function Bdc.onBack(record, track, now)
	local began = now - track.TimePosition / (track.Speed > 0 and track.Speed or 1)
	local dash = record.bdcDash
	if dash and math.abs(began - dash.at) <= Bdc.SLACK then dash.visible = true end
	if Bdc.cancelOf(record, began) then Bdc.confirm(record, "move, then back dash", now, dash and dash.speed)
	elseif not dash or math.abs(began - dash.at) > Bdc.SLACK then record.bdcDash = { at = began, visible = true } end
end

function Bdc.cancelOf(record, at)
	local move = record.bdcMove
	if not move or at < move.at - 0.05 or at - move.at > Bdc.WINDOW then return false end
	if move.track.IsPlaying then return true end
	return move.cut == true and move.stoppedAt ~= nil and at - move.stoppedAt <= Bdc.CUT
end

function Bdc.onTrack(record, track, id)
	if not Settings.bdcM1 then return end
	local now = os.clock()
	if BACK_IDS[id] then Bdc.onBack(record, track, now)
	elseif Bdc.isMove(record, track, id, now) then Bdc.onMove(record, track, id, now) end
end

function Bdc.onBurst(record, velocity, now)
	if record.bdcBurstAt and now - record.bdcBurstAt < 0.3 then return end
	record.bdcBurstAt = now
	Bdc.speed = Bdc.speed * 0.8 + math.clamp(velocity.Magnitude, 35, 90) * 0.2
	local seen = record.bdcDash
	if seen and seen.visible and math.abs(seen.at - now) <= Bdc.SLACK then return end
	if Bdc.cancelOf(record, now) then Bdc.confirm(record, "move, then back dash", now, velocity.Magnitude)
	else record.bdcDash = { at = now, visible = false, speed = velocity.Magnitude } end
end

function Bdc.sample(record, now)
	local root, humanoid = record.root, record.humanoid
	if record.bdcHealth and humanoid.Health < record.bdcHealth then record.hurtAt = now end
	record.bdcHealth = humanoid.Health
	if record.bdcAtFrame and now - record.bdcAtFrame < 0.002 then return end
	local velocity = root.AssemblyLinearVelocity * FLAT
	if velocity.Magnitude < 1 and record.bdcPos and record.bdcAtFrame then
		velocity = (root.Position - record.bdcPos) * FLAT / (now - record.bdcAtFrame)
	end
	record.bdcPos, record.bdcAtFrame = root.Position, now
	local previous = record.bdcPrev or velocity
	local older = record.bdcOlder or previous
	local oldest = record.bdcOldest or older
	record.bdcOldest, record.bdcOlder, record.bdcPrev = older, previous, velocity
	if velocity.Magnitude < Bdc.MIN_SPEED or now - (record.hurtAt or 0) <= Bdc.HURT_QUIET then return end
	if math.max((velocity - previous).Magnitude, (velocity - older).Magnitude, (velocity - oldest).Magnitude) < Bdc.MIN_JUMP then return end
	local state = humanoid:GetState()
	if state == Enum.HumanoidStateType.Ragdoll or state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.PlatformStanding
		or record.model:FindFirstChild("Ragdoll") or hasChild(record.model, IGNORE_ENEMY) then return end
	local look = root.CFrame.LookVector * FLAT
	if look.Magnitude < 0.1 or look.Unit:Dot(velocity.Unit) > Bdc.BACKWARD then return end
	Bdc.onBurst(record, velocity, now)
end

function Bdc.step(now, myPos)
	if not Settings.bdcM1 then
		if next(Bdc.active) ~= nil then Bdc.reset() end
		return
	end
	local humanoid = selfHumanoid()
	if humanoid then
		if Bdc.ownHealth and humanoid.Health < Bdc.ownHealth then Bdc.ownHurtAt = now end
		Bdc.ownHealth = humanoid.Health
	end
	if not myPos then return end
	for model, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and model ~= localPlayer.Character and record.root.Parent and record.humanoid.Health > 0 then
			if (record.root.Position - myPos).Magnitude <= Bdc.TRACK + 10 then Bdc.sample(record, now)
			else record.bdcPrev, record.bdcOlder, record.bdcOldest, record.bdcPos, record.bdcAtFrame = nil, nil, nil, nil, nil end
		end
	end
	for _, entry in pairs(Bdc.active) do Bdc.advance(entry, now, myPos) end
end

function Bdc.reset()
	table.clear(Bdc.active)
	for _, record in pairs(Enemies.byModel) do record.bdcMove, record.bdcDash, record.bdcAt = nil, nil, nil end
end

local function interruptM1(record, name, distance, now)
	if distance > Settings.chaseRange then return false end
	if not canM1(record) then return false end
	Face.start(record.root, FACE_FOR, now, SIDE_LEAD)
	if sendM1(M1_HOLD, record) then noteAnswer(record, "INTERRUPT", name); return true end
	return false
end

local function onMarker(record, instance)
	SideDash.onMarker(record, instance)
	if not Settings.autoBlock or not Settings.markers or not record.ready or not record.alive then
		if Settings.bdcM1 and record.ready and record.alive and INTERRUPT_MOVES[instance.Name] then
			if isrbxactive and not isrbxactive() then return end
			local myPos = getSelf()
			if myPos and answerable(record) then
				local now = os.clock()
				local distance = (record.root.Position - myPos).Magnitude
				interruptM1(record, instance.Name, distance, now)
			end
		end
		return
	end
	if isrbxactive and not isrbxactive() then return end
	local myPos = getSelf()
	if not myPos or not answerable(record) then return end
	local now = os.clock()
	local root = record.root
	local distance = (root.Position - myPos).Magnitude
	local kind = STATUS_KIND[instance.Name]
	local dashRange = Settings.dashPredict and distance <= FAR_DASH_RANGE
	if kind ~= "M1" and kind ~= "INTERRUPT" and kind ~= "BARRAGE" and not dashRange then return end
	local near = distance <= Settings.blockRange
	local moving = distance <= Settings.chaseRange and movingToward(root, myPos)
	local dash = dashRange and (kind == "DASH" or playingSideDash(record))
	if kind == "M1" then
		if near or moving or dash then
			local hold = Settings.blockHold / 1000
			pulse(record, hold, now)
			noteAnswer(record, "BLOCK", dash and "dash" or "m1")
			if near or moving then
				if Settings.autoM1 then queueAfter(record, now + hold, false) end
			elseif dash then queueAfter(record, now + hold, true) end
		end
	elseif kind == "INTERRUPT" then interruptM1(record, instance.Name, distance, now)
	elseif kind == "BARRAGE" then
		if Settings.barrageBlock and distance <= BARRAGE_RANGE then startBarrage(record, now) end
	elseif dash then
		pulse(record, DASH_HOLD, now)
		noteAnswer(record, "BLOCK", "dash")
	end
end

local function onTrack(record, track)
	if not record.ready or not record.alive then return end
	local id = tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+"))
	if not id then return end
	SideDash.onTrack(record, track, id)
	Bdc.onTrack(record, track, id)

	-- RAGE: Aggressive Interrupt — fire M1 on any attack animation, not just the marker list.
	if Settings.aggroInterrupt and (SWING_IDS[id] or SHORT_IDS[id] or LONG_IDS[id]) then
		local now = os.clock()
		if not record.aggroAt or now - record.aggroAt >= 0.3 then
			record.aggroAt = now
			local myPos = getSelf()
			if myPos and answerable(record) and canM1(record) then
				local dist = (record.root.Position - myPos).Magnitude
				if dist <= Settings.chaseRange then
					Face.start(record.root, FACE_FOR, now, SIDE_LEAD)
					if sendM1(M1_HOLD, record) then noteAnswer(record, "INTERRUPT", "aggro") end
				end
			end
		end
	end

	if Moves.onTrack(record, track, id) then return end
	if not Settings.autoBlock or not Settings.animations or IGNORE_IDS[id] then return end
	local hold, cooldown
	if LONG_IDS[id] then hold, cooldown = LONG_HOLD, LONG_HOLD
	elseif SHORT_IDS[id] then hold, cooldown = SHORT_HOLD, SWING_HOLD
	elseif SWING_IDS[id] then hold, cooldown = SWING_HOLD, SWING_HOLD
	else return end
	record.watched[track] = { id = id, hold = hold, cooldown = cooldown, at = os.clock() }
end

local function stepAnimations(now, myPos)
	local character = localPlayer.Character
	local head = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
	if not head then return end
	for _, record in pairs(Enemies.byModel) do
		local watched = record.watched
		if next(watched) ~= nil then
			local root = record.root
			for track, item in pairs(watched) do
				if not record.alive or not track.IsPlaying or now - item.at > 3 then watched[track] = nil
				elseif now >= (record.cooldowns[item.id] or 0) then
					local offset = root.Position - head.Position
					local distance = (myPos - root.Position).Magnitude
					local facing = offset.Magnitude < 0.01 or head.CFrame.LookVector:Dot(offset.Unit) > FACING_DOT
					if distance <= Settings.animDistance and facing and answerable(record) then
						record.cooldowns[item.id] = now + item.cooldown
						pulse(record, item.hold, now)
						noteAnswer(record, "BLOCK", "animation")
						if Settings.autoM1 then queueAfter(record, now + item.hold, false) end
					end
				end
			end
		end
	end
end

-- RAGE MODULE — the offensive layer. All new features live here.
local Aggro = { lastJumpAt = 0 }

function Aggro.step(now, myPos)
	if not myPos then return end
	local character = localPlayer.Character
	if not character then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	-- Speed hack — reapply every frame while toggle is on.
	if Settings.speedHack then
		if not selfDown() and humanoid.WalkSpeed ~= Settings.speedAmount then
			humanoid.WalkSpeed = Settings.speedAmount
		end
	end

	-- Anti-ragdoll: block spam + jump spam while ragdolled.
	local selfState = humanoid:GetState()
	local selfRagdolled = (selfState == Enum.HumanoidStateType.Ragdoll or selfState == Enum.HumanoidStateType.FallingDown)
	if selfRagdolled then
		if Settings.antiRagdollBlock then
			Block.holds["__antiRag"] = now + 0.5
		end
		if Settings.antiRagdollJump and now - Aggro.lastJumpAt >= 0.1 then
			Aggro.lastJumpAt = now
			send({ Goal = "KeyPress", Key = Enum.KeyCode.Space })
			send({ Goal = "KeyRelease", Key = Enum.KeyCode.Space })
		end
	end

	if selfDown() then return end

	-- Find nearest enemy in range.
	local nearestRecord, nearestDist = nil, math.huge
	for model, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and model ~= character and record.root.Parent and record.humanoid and record.humanoid.Health > 0 then
			local dist = (record.root.Position - myPos).Magnitude
			if dist < nearestDist then
				nearestRecord = record
				nearestDist = dist
			end
		end
	end
	if not nearestRecord then return end

	-- God Block — permanent block hold when enemy in range.
	if Settings.godBlock and nearestDist <= Settings.godBlockRange then
		Block.holds["__godBlock"] = now + 0.5
	end

	-- Kill Aura — auto M1 spam while enemy in range.
	if Settings.killAura and nearestDist <= Settings.killAuraRange then
		if answerable(nearestRecord) and canM1(nearestRecord) then
			Face.start(nearestRecord.root, 0.1, now)
			if sendM1(M1_HOLD, nearestRecord) then
				Stats.last = nearestRecord.model.Name .. ", kill aura"
				Stats.lastAt = now
			end
		end
	end

	-- Air Juggle — M1 while enemy airborne.
	if Settings.airJuggle and nearestDist <= Settings.blockRange then
		local eState = nearestRecord.humanoid:GetState()
		if eState == Enum.HumanoidStateType.Freefall or eState == Enum.HumanoidStateType.Jumping then
			if answerable(nearestRecord) and canM1(nearestRecord) then
				Face.start(nearestRecord.root, 0.1, now)
				if sendM1(M1_HOLD, nearestRecord) then
					Stats.last = nearestRecord.model.Name .. ", air juggle"
					Stats.lastAt = now
				end
			end
		end
	end

	-- Finisher — dump M1s on low HP enemy.
	if Settings.finisher and nearestDist <= Settings.blockRange then
		local eHum = nearestRecord.humanoid
		if eHum and eHum.MaxHealth > 0 then
			local pct = (eHum.Health / eHum.MaxHealth) * 100
			if pct <= Settings.finisherHP then
				if answerable(nearestRecord) and canM1(nearestRecord) then
					Face.start(nearestRecord.root, 0.1, now)
					if sendM1(M1_HOLD, nearestRecord) then
						Stats.last = nearestRecord.model.Name .. ", finisher"
						Stats.lastAt = now
					end
				end
			end
		end
	end
end

function AutoBlock.step(now, myPos)
	SideDash.step(now, myPos)
	Bdc.step(now, myPos)
	if myPos and Settings.autoBlock and Settings.animations then stepAnimations(now, myPos) end
	if next(AutoBlock.afters) ~= nil then stepAfters(now) end
	if next(AutoBlock.barrages) ~= nil then stepBarrages(now, myPos) end
	Moves.step(now, myPos)
	Aggro.step(now, myPos)
	Face.step(now)
	Block.update(now)
end

function AutoBlock.reset()
	local now = os.clock()
	for _, entry in pairs(AutoBlock.barrages) do Block.cut(entry.owner, now, true) end
	for _, record in pairs(Enemies.byModel) do
		table.clear(record.watched)
		if record.pulseOwner then Block.cut(record.pulseOwner, now, true) end
	end
	table.clear(AutoBlock.barrages)
	table.clear(AutoBlock.afters)
	Moves.reset()
	SideDash.reset()
	Bdc.reset()
	Face.stop()
	Block.reset()
end

function AutoBlock.release(record, now)
	if record.pulseOwner then Block.cut(record.pulseOwner, now, true) end
	AutoBlock.afters[record] = nil
	local entry = AutoBlock.barrages[record]
	if entry then Block.cut(entry.owner, now, true); AutoBlock.barrages[record] = nil end
end

function Enemies.add(model)
	if Enemies.byModel[model] or not model:IsA("Model") or playersService:GetPlayerFromCharacter(model) == localPlayer then return end
	local record = { model = model, alive = true, ready = false, connections = {}, watched = {}, cooldowns = {}, sideTracks = {}, sideDone = setmetatable({}, { __mode = "k" }) }
	Enemies.byModel[model] = record
	local myGen = generation
	task.spawn(function()
		local humanoid = model:WaitForChild("Humanoid", 5)
		local root = model:WaitForChild("HumanoidRootPart", 5)
		if myGen ~= generation then Enemies.byModel[model] = nil; return end
		if not record.alive or not humanoid or not root then Enemies.remove(model); return end
		record.humanoid = humanoid
		record.root = root
		local function listen(source)
			table.insert(record.connections, source.AnimationPlayed:Connect(function(track) onTrack(record, track) end))
		end
		local animator = humanoid:FindFirstChildOfClass("Animator")
		listen(animator or humanoid)
		if not animator then
			table.insert(record.connections, humanoid.ChildAdded:Connect(function(child) if child:IsA("Animator") then listen(child) end end))
		end
		table.insert(record.connections, model.DescendantAdded:Connect(function(instance) onMarker(record, instance) end))
		table.insert(record.connections, humanoid.Died:Connect(function() record.alive = false; AutoBlock.release(record, os.clock()) end))
		record.ready = true
	end)
end

function Enemies.remove(model)
	local record = Enemies.byModel[model]
	if not record then return end
	record.alive = false
	AutoBlock.release(record, os.clock())
	for _, connection in ipairs(record.connections) do connection:Disconnect() end
	table.clear(record.connections)
	Enemies.byModel[model] = nil
end

function Enemies.start()
	local myGen = generation
	task.spawn(function()
		local live = workspace:WaitForChild("Live", 15)
		if not live or myGen ~= generation then return end
		for _, model in ipairs(live:GetChildren()) do Enemies.add(model) end
		connect(live.ChildAdded, Enemies.add)
		connect(live.ChildRemoved, Enemies.remove)
	end)
end

local COLORS = {
	bg = Color3.fromRGB(11, 11, 13), panel = Color3.fromRGB(20, 20, 23),
	side = Color3.fromRGB(13, 13, 15), field = Color3.fromRGB(26, 26, 30),
	line = Color3.fromRGB(44, 44, 50), ink = Color3.fromRGB(250, 245, 247),
	accent = Color3.fromRGB(190, 120, 144), text = Color3.fromRGB(224, 224, 228),
	dim = Color3.fromRGB(140, 140, 150), off = Color3.fromRGB(36, 36, 42),
}

local Gui = { pages = {}, refreshers = {}, orders = setmetatable({}, { __mode = "k" }), stats = {} }

local function create(class, props, parent)
	local instance = Instance.new(class)
	for key, value in pairs(props) do instance[key] = value end
	instance.Parent = parent
	return instance
end

local function corner(instance, radius) create("UICorner", { CornerRadius = UDim.new(0, radius) }, instance) end
local function outline(instance, color, thickness)
	return create("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, instance)
end
local function label(parent, props)
	local base = { BackgroundTransparency = 1, TextColor3 = COLORS.text, Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }
	for key, value in pairs(props) do base[key] = value end
	return create("TextLabel", base, parent)
end
local function isPointer(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

function Gui.nextOrder(parent)
	Gui.orders[parent] = (Gui.orders[parent] or 0) + 1
	return Gui.orders[parent]
end

function Gui.set(key, value)
	if Settings[key] == value then return end
	Settings[key] = value
	for _, refresh in ipairs(Gui.refreshers[key] or {}) do refresh() end
	if key == "autoBlock" and not value then AutoBlock.reset() end
	if (key == "consecBlock" or key == "shoveM1") and not value then Moves.reset() end
	if key == "sideM1" and not value then SideDash.reset() end
	if key == "bdcM1" and not value then Bdc.reset() end
	if key == "faceAttacker" and not value then Face.stop() end
	if key == "whitelistEnabled" and value then enforceWhitelist() end
	-- RAGE: toggling any rage feature off should also drop its dedicated hold key.
	if key == "godBlock" and not value and Block.holds["__godBlock"] then
		Block.holds["__godBlock"] = nil
		Block.update(os.clock())
	end
	if key == "antiRagdollBlock" and not value and Block.holds["__antiRag"] then
		Block.holds["__antiRag"] = nil
		Block.update(os.clock())
	end
	Config.queueSave()
end

function Gui.bindRefresh(key, refresh)
	Gui.refreshers[key] = Gui.refreshers[key] or {}
	table.insert(Gui.refreshers[key], refresh)
end

function Gui.notify(text)
	if not Gui.gui then return end
	if Gui.toast then Gui.toast:Destroy() end
	local toast = create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14),
		Size = UDim2.fromOffset(220, 30), BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0, Text = text, TextColor3 = COLORS.text,
		Font = Enum.Font.GothamMedium, TextSize = 12,
	}, Gui.gui)
	corner(toast, 9); outline(toast, COLORS.line, 1)
	Gui.toast = toast
	task.delay(1.8, function() if Gui.toast == toast then toast:Destroy(); Gui.toast = nil end end)
end

function Gui.beginDrag(input, callback)
	Gui.dragging = callback
	callback(input.Position)
end

function Gui.panel(page, title, column)
	local parent = page.columns[column]
	local body = create("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLORS.panel, BackgroundTransparency = 0.2,
		BorderSizePixel = 0, LayoutOrder = Gui.nextOrder(parent),
	}, parent)
	corner(body, 10); outline(body, COLORS.line, 1)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, body)
	create("UIPadding", { PaddingBottom = UDim.new(0, 8) }, body)
	local header = create("Frame", { Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	label(header, { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -32, 1, 0), Text = title, TextColor3 = COLORS.dim, TextTruncate = Enum.TextTruncate.AtEnd })
	return body
end

function Gui.row(body, title, subtitle, left, right)
	left = left or 16; right = right or 14
	local row = create("Frame", { Size = UDim2.new(1, 0, 0, subtitle and 46 or 38), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	local name = label(row, { Position = UDim2.fromOffset(left, subtitle and 6 or 0), Size = UDim2.new(1, -(left + right), 0, subtitle and 20 or 38), Text = title, TextScaled = true })
	create("UITextSizeConstraint", { MaxTextSize = 13, MinTextSize = 8 }, name)
	if subtitle then
		local small = label(row, { Position = UDim2.fromOffset(left, 26), Size = UDim2.new(1, -(left + right), 0, 14), Text = subtitle, TextColor3 = COLORS.dim, Font = Enum.Font.Gotham, TextScaled = true })
		create("UITextSizeConstraint", { MaxTextSize = 11, MinTextSize = 7 }, small)
	end
	return row
end

function Gui.toggle(body, title, subtitle, key)
	local row = Gui.row(body, title, subtitle, 46, 14)
	local box = create("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = COLORS.field, BorderSizePixel = 0 }, row)
	corner(box, 5)
	local edge = outline(box, COLORS.line, 1)
	local tick = {}
	for index, spec in ipairs({ { Vector2.new(6, 11), Vector2.new(2, 6), -45 }, { Vector2.new(10.5, 9), Vector2.new(2, 11), 45 } }) do
		tick[index] = create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(spec[1].X, spec[1].Y), Size = UDim2.fromOffset(spec[2].X, spec[2].Y), Rotation = spec[3], BackgroundColor3 = COLORS.accent, BorderSizePixel = 0, Visible = false }, box)
	end
	local hit = create("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, row)
	local function refresh()
		local on = Settings[key] == true
		edge.Color = on and COLORS.accent or COLORS.line
		for _, bar in ipairs(tick) do bar.Visible = on end
	end
	Gui.bindRefresh(key, refresh); refresh()
	connect(hit.MouseButton1Click, function() Gui.set(key, not Settings[key]) end)
end

function Gui.keybind(body, title, subtitle, key)
	local row = Gui.row(body, title, subtitle, 16, 104)
	local button = create("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(78, 26), BackgroundColor3 = COLORS.field, Text = "", TextColor3 = COLORS.text, Font = Enum.Font.GothamMedium, TextSize = 12, AutoButtonColor = false }, row)
	corner(button, 6); outline(button, COLORS.line, 1)
	local function refresh()
		local value = tostring(Settings[key])
		button.Text = value
		button.TextColor3 = value == "None" and COLORS.dim or COLORS.text
	end
	Gui.bindRefresh(key, refresh); refresh()
	connect(button.MouseButton1Click, function()
		button.Text = "press a key"; button.TextColor3 = COLORS.accent
		Gui.capture = function(code)
			Gui.capture = nil
			if code == Enum.KeyCode.Escape then refresh()
			elseif code == Enum.KeyCode.Backspace then Gui.set(key, "None"); refresh()
			else
				local taken = false
				for _, other in ipairs({ "keyMenu", "keyAutoBlock", "keySideM1", "keyBdcM1" }) do
					if other ~= key and Settings[other] == code.Name then taken = true end
				end
				if taken then Gui.notify(code.Name .. " is already used"); refresh()
				else Gui.set(key, code.Name) end
			end
		end
	end)
end

function Gui.slider(body, title, subtitle, key, minimum, maximum, step, format)
	local row = Gui.row(body, title, subtitle, 16, 150)
	local control = create("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(130, 26), BackgroundTransparency = 1 }, row)
	local valueLabel = label(control, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(52, 16), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COLORS.dim, TextScaled = true })
	create("UITextSizeConstraint", { MaxTextSize = 12, MinTextSize = 8 }, valueLabel)
	local hit = create("TextButton", { Size = UDim2.fromOffset(74, 26), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, control)
	local track = create("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, -8, 0, 4), BackgroundColor3 = COLORS.off, BorderSizePixel = 0 }, hit)
	corner(track, 2)
	local fill = create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.accent, BorderSizePixel = 0 }, track)
	corner(fill, 2)
	local knob = create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = COLORS.text, BorderSizePixel = 0, ZIndex = 2 }, track)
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
	Gui.bindRefresh(key, refresh); refresh()
	connect(hit.InputBegan, function(input) if isPointer(input) then Gui.beginDrag(input, setFromPosition) end end)
end

function Gui.stat(body, title, read)
	local row = Gui.row(body, title, nil, 16, 150)
	local value = label(row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(130, 18), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COLORS.text, Font = Enum.Font.GothamBold, TextScaled = true })
	create("UITextSizeConstraint", { MaxTextSize = 12, MinTextSize = 8 }, value)
	table.insert(Gui.stats, { label = value, read = read })
end

function Gui.button(body, text, callback)
	local row = create("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(body) }, body)
	local button = create("TextButton", { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 1, -12), BackgroundColor3 = COLORS.accent, BackgroundTransparency = 0.25, BorderSizePixel = 0, Text = text, TextColor3 = COLORS.ink, Font = Enum.Font.GothamMedium, TextSize = 13, AutoButtonColor = false }, row)
	corner(button, 8)
	connect(button.MouseButton1Click, function() callback(button) end)
	return button
end

function Gui.sidebarHeader(text)
	local header = label(Gui.sidebar, { Size = UDim2.new(1, 0, 0, 28), Text = text, TextColor3 = COLORS.dim, Font = Enum.Font.Gotham, TextSize = 11, LayoutOrder = Gui.nextOrder(Gui.sidebar) })
	create("UIPadding", { PaddingLeft = UDim.new(0, 14) }, header)
end

function Gui.addTab(name)
	local scroller = create("ScrollingFrame", {
		Position = UDim2.fromOffset(Gui.contentX, 46), Size = UDim2.new(1, -(Gui.contentX + 12), 1, -56),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = COLORS.line,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
	}, Gui.window)
	local columns = {}
	for index = 1, 2 do
		local column = create("Frame", { Position = UDim2.new((index - 1) * 0.5, index == 2 and 6 or 0, 0, 0), Size = UDim2.new(0.5, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, scroller)
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }, column)
		columns[index] = column
	end
	local button = create("TextButton", { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = COLORS.panel, BackgroundTransparency = 1, BorderSizePixel = 0, Text = "", AutoButtonColor = false, LayoutOrder = Gui.nextOrder(Gui.sidebar) }, Gui.sidebar)
	corner(button, 7)
	local bar = create("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 18), BackgroundColor3 = COLORS.accent, BorderSizePixel = 0, Visible = false }, button)
	corner(bar, 2)
	local text = label(button, { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -20, 1, 0), Text = name, TextColor3 = COLORS.dim })
	local page = { name = name, scroller = scroller, columns = columns, button = button, bar = bar, text = text }
	table.insert(Gui.pages, page)
	connect(button.MouseButton1Click, function() Gui.select(name) end)
	return page
end

function Gui.select(name)
	for _, page in ipairs(Gui.pages) do
		local selected = page.name == name
		page.scroller.Visible = selected
		page.bar.Visible = selected
		page.text.TextColor3 = selected and COLORS.text or COLORS.dim
		tweenService:Create(page.button, TweenInfo.new(0.12), { BackgroundTransparency = selected and 0.1 or 1 }):Play()
	end
end

function Gui.setOpen(open)
	if Gui.window then Gui.window.Visible = open end
	if Gui.reopenButton then Gui.reopenButton.Visible = not open end
end

function Gui.refreshWhitelist()
	if not Gui.wlContainer then return end
	for _, child in ipairs(Gui.wlContainer:GetChildren()) do if child:IsA("Frame") then child:Destroy() end end
	local order = 0
	for entry in string.gmatch(Settings.whitelistIds or "", "([^,]+)") do
		local trimmed = string.gsub(entry, "%s+", "")
		if trimmed ~= "" then
			order = order + 1
			local row = create("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = COLORS.field, BackgroundTransparency = 0.2, BorderSizePixel = 0, LayoutOrder = order }, Gui.wlContainer)
			corner(row, 6)
			label(row, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -46, 1, 0), Text = trimmed, TextColor3 = COLORS.text, Font = Enum.Font.GothamMedium, TextSize = 12 })
			local removeBtn = create("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(28, 22), BackgroundColor3 = COLORS.accent, BackgroundTransparency = 0.3, BorderSizePixel = 0, Text = "X", TextColor3 = COLORS.ink, Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false }, row)
			corner(removeBtn, 5)
			connect(removeBtn.MouseButton1Click, function()
				local newEntries = {}
				for e in string.gmatch(Settings.whitelistIds or "", "([^,]+)") do
					local t = string.gsub(e, "%s+", "")
					if t ~= "" and t ~= trimmed then table.insert(newEntries, t) end
				end
				Settings.whitelistIds = table.concat(newEntries, ",")
				Config.queueSave()
				Gui.refreshWhitelist()
				enforceWhitelist()
			end)
		end
	end
end

function Gui.build()
	Gui.gui = create("ScreenGui", { Name = "OweraRage", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, coreGui)

	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
	local baseW, baseH = 620, 420
	local scale = math.min((viewport.X - 40) / baseW, (viewport.Y - 40) / baseH, 1)
	if scale < 0.35 then scale = 0.35 end
	Gui.scale = scale

	Gui.window = create("Frame", { Size = UDim2.fromOffset(baseW, baseH), Position = UDim2.new(0.5, -baseW * scale / 2, 0.5, -baseH * scale / 2), BackgroundColor3 = COLORS.bg, BorderSizePixel = 0, Visible = true }, Gui.gui)
	corner(Gui.window, 14); outline(Gui.window, COLORS.line, 1)
	Gui.windowScale = create("UIScale", { Scale = scale }, Gui.window)

	Gui.sidebar = create("Frame", { Size = UDim2.new(0, 140, 1, 0), BackgroundColor3 = COLORS.side, BorderSizePixel = 0 }, Gui.window)
	corner(Gui.sidebar, 14)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, Gui.sidebar)
	create("UIPadding", { PaddingTop = UDim.new(0, 46), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, Gui.sidebar)
	Gui.contentX = 152

	local title = label(Gui.window, { Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(200, 24), Text = "OWERA RAGE", TextColor3 = COLORS.accent, Font = Enum.Font.GothamBold, TextSize = 16 })
	create("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 12 }, title)

	Gui.closeButton = create("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = COLORS.field, BorderSizePixel = 0, Text = "X", TextColor3 = COLORS.text, Font = Enum.Font.GothamBold, TextSize = 14, AutoButtonColor = false, ZIndex = 10 }, Gui.window)
	corner(Gui.closeButton, 8); outline(Gui.closeButton, COLORS.line, 1)
	connect(Gui.closeButton.MouseButton1Click, function() Gui.setOpen(false) end)

	Gui.reopenButton = create("TextButton", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = COLORS.accent, BackgroundTransparency = 0.1, BorderSizePixel = 0, Text = "R", TextColor3 = COLORS.ink, Font = Enum.Font.GothamBold, TextSize = 20, AutoButtonColor = false, Visible = false, ZIndex = 10 }, Gui.gui)
	corner(Gui.reopenButton, 12); outline(Gui.reopenButton, COLORS.line, 1)
	connect(Gui.reopenButton.MouseButton1Click, function() Gui.setOpen(true) end)

	Gui.sidebarHeader("COMBAT")
	local combat = Gui.addTab("Combat")
	Gui.sidebarHeader("RAGE")
	local rage = Gui.addTab("Rage")
	Gui.sidebarHeader("MISC")
	local misc = Gui.addTab("Misc")
	Gui.sidebarHeader("ACCESS")
	local wlTab = Gui.addTab("Whitelist")

	-- COMBAT (unchanged from v0.5.0)
	local abPanel = Gui.panel(combat, "Auto Block", 1)
	Gui.toggle(abPanel, "Auto Block", "Master switch", "autoBlock")
	Gui.toggle(abPanel, "Markers", "KittyWare status markers", "markers")
	Gui.toggle(abPanel, "M1 After Block", "Send M1 after blocking", "autoM1")
	Gui.toggle(abPanel, "Barrage Block", "Hold through barrages", "barrageBlock")
	Gui.toggle(abPanel, "Dash Predict", "Block predicted dashes", "dashPredict")
	Gui.toggle(abPanel, "Face Attacker", "Turn to the enemy", "faceAttacker")
	Gui.slider(abPanel, "Block Range", "studs", "blockRange", 5, 20, 1, function(v) return string.format("%.0f", v) end)
	Gui.slider(abPanel, "Chase Range", "studs", "chaseRange", 9, 30, 1, function(v) return string.format("%.0f", v) end)
	Gui.slider(abPanel, "Block Hold", "ms", "blockHold", 100, 500, 10, function(v) return string.format("%.0f", v) end)

	local animPanel = Gui.panel(combat, "Animations", 1)
	Gui.toggle(animPanel, "Animations", "Animation-based blocking", "animations")
	Gui.slider(animPanel, "Anim Distance", "studs", "animDistance", 5, 30, 1, function(v) return string.format("%.0f", v) end)

	local sdPanel = Gui.panel(combat, "Side Dash M1", 2)
	Gui.toggle(sdPanel, "Side Dash M1", "M1 on enemy side dash", "sideM1")
	Gui.toggle(sdPanel, "Close Mode", "Delay near", "closeMode")
	Gui.slider(sdPanel, "Close Range", "studs", "closeRange", 3, 40, 1, function(v) return string.format("%.0f", v) end)
	Gui.slider(sdPanel, "Close Delay", "ms", "closeDelay", 0, 300, 5, function(v) return string.format("%.0f", v) end)
	Gui.toggle(sdPanel, "Far Mode", "Delay far", "farMode")
	Gui.slider(sdPanel, "Far Range", "studs", "farRange", 10, 60, 1, function(v) return string.format("%.0f", v) end)
	Gui.slider(sdPanel, "Far Delay", "ms", "farDelay", 0, 300, 5, function(v) return string.format("%.0f", v) end)

	local shPanel = Gui.panel(combat, "Shove M1", 2)
	Gui.toggle(shPanel, "Shove M1", "M1 on enemy shove", "shoveM1")
	Gui.slider(shPanel, "Shove Delay", "ms", "shoveDelay", 50, 400, 5, function(v) return string.format("%.0f", v) end)

	local cbPanel = Gui.panel(combat, "Consecutive Block", 2)
	Gui.toggle(cbPanel, "Consecutive Block", "Hold through punches", "consecBlock")
	Gui.slider(cbPanel, "Chance", "%", "consecChance", 0, 100, 5, function(v) return string.format("%.0f%%", v) end)

	local bdcPanel = Gui.panel(combat, "BDC M1", 2)
	Gui.toggle(bdcPanel, "BDC M1", "M1 on backdash cancel", "bdcM1")
	Gui.slider(bdcPanel, "Reach", "studs", "bdcReach", 4, 30, 1, function(v) return string.format("%.0f", v) end)

	-- RAGE tab
	local ragePanel1 = Gui.panel(rage, "Offense", 1)
	Gui.toggle(ragePanel1, "Kill Aura", "M1 spam while enemy in range", "killAura")
	Gui.slider(ragePanel1, "Kill Aura Range", "studs", "killAuraRange", 5, 30, 1, function(v) return string.format("%.0f", v) end)
	Gui.toggle(ragePanel1, "Air Juggle", "M1 while enemy airborne", "airJuggle")
	Gui.toggle(ragePanel1, "Finisher", "Dump M1s on low HP", "finisher")
	Gui.slider(ragePanel1, "Finisher HP %", "%", "finisherHP", 5, 80, 5, function(v) return string.format("%.0f%%", v) end)
	Gui.toggle(ragePanel1, "Aggressive Interrupt", "M1 on any attack animation", "aggroInterrupt")

	local ragePanel2 = Gui.panel(rage, "Defense", 2)
	Gui.toggle(ragePanel2, "God Block", "Permanent block hold in range", "godBlock")
	Gui.slider(ragePanel2, "God Block Range", "studs", "godBlockRange", 5, 30, 1, function(v) return string.format("%.0f", v) end)
	Gui.toggle(ragePanel2, "Anti-Ragdoll Block", "Block while ragdolled", "antiRagdollBlock")
	Gui.toggle(ragePanel2, "Anti-Ragdoll Jump", "Jump spam while ragdolled", "antiRagdollJump")

	local ragePanel3 = Gui.panel(rage, "Movement", 2)
	Gui.toggle(ragePanel3, "Speed Hack", "WalkSpeed boost", "speedHack")
	Gui.slider(ragePanel3, "Speed Amount", "", "speedAmount", 16, 200, 4, function(v) return string.format("%.0f", v) end)

	local ragePanel4 = Gui.panel(rage, "Master", 1)
	Gui.button(ragePanel4, "Toggle all RAGE", function()
		local allOn = true
		for _, key in ipairs({ "killAura", "godBlock", "airJuggle", "finisher", "aggroInterrupt", "antiRagdollBlock", "antiRagdollJump" }) do
			if not Settings[key] then allOn = false end
		end
		for _, key in ipairs({ "killAura", "godBlock", "airJuggle", "finisher", "aggroInterrupt", "antiRagdollBlock", "antiRagdollJump" }) do
			Gui.set(key, not allOn)
		end
		Gui.notify(allOn and "RAGE OFF" or "RAGE ON")
	end)

	-- MISC (unchanged)
	local keyPanel = Gui.panel(misc, "Keys", 1)
	Gui.keybind(keyPanel, "Menu Key", nil, "keyMenu")
	Gui.keybind(keyPanel, "Auto Block Key", nil, "keyAutoBlock")
	Gui.keybind(keyPanel, "Side M1 Key", nil, "keySideM1")
	Gui.keybind(keyPanel, "BDC M1 Key", nil, "keyBdcM1")

	-- ACCESS / WHITELIST (unchanged)
	local wlPanel = Gui.panel(wlTab, "Whitelist", 1)
	Gui.toggle(wlPanel, "Whitelist Enabled", "Only listed UserIds can fire", "whitelistEnabled")

	Gui.wlContainer = create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = COLORS.panel, BackgroundTransparency = 0.4, BorderSizePixel = 0, LayoutOrder = Gui.nextOrder(wlPanel) }, wlPanel)
	corner(Gui.wlContainer, 8)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, Gui.wlContainer)
	create("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, Gui.wlContainer)

	local addRow = create("Frame", { Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(wlPanel) }, wlPanel)
	local input = create("TextBox", { Position = UDim2.fromOffset(16, 4), Size = UDim2.new(1, -110, 0, 28), BackgroundColor3 = COLORS.field, BorderSizePixel = 0, Text = "", PlaceholderText = "User ID", TextColor3 = COLORS.text, PlaceholderColor3 = COLORS.dim, Font = Enum.Font.GothamMedium, TextSize = 12, ClearTextOnFocus = false }, addRow)
	corner(input, 6); outline(input, COLORS.line, 1)
	local addBtn = create("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(78, 26), BackgroundColor3 = COLORS.accent, BackgroundTransparency = 0.2, BorderSizePixel = 0, Text = "Add", TextColor3 = COLORS.ink, Font = Enum.Font.GothamMedium, TextSize = 12, AutoButtonColor = false }, addRow)
	corner(addBtn, 6)

	local function doAdd()
		local raw = string.gsub(input.Text or "", "%s+", "")
		local id = tonumber(raw)
		if not id or id <= 0 then Gui.notify("enter a valid UserId"); return end
		for entry in string.gmatch(Settings.whitelistIds or "", "([^,]+)") do
			if tonumber(string.gsub(entry, "%s+", "")) == id then Gui.notify("already listed"); return end
		end
		local idStr = tostring(math.floor(id))
		if (Settings.whitelistIds or "") == "" then Settings.whitelistIds = idStr
		else Settings.whitelistIds = Settings.whitelistIds .. "," .. idStr end
		input.Text = ""
		Config.queueSave()
		Gui.refreshWhitelist()
		enforceWhitelist()
		Gui.notify("added " .. idStr)
	end

	connect(addBtn.MouseButton1Click, doAdd)
	connect(input.FocusLost, function(enterPressed) if enterPressed then doAdd() end end)

	local btnRow = create("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = Gui.nextOrder(wlPanel) }, wlPanel)
	local meBtn = create("TextButton", { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.5, -20, 1, -12), BackgroundColor3 = COLORS.field, BorderSizePixel = 0, Text = "Add me", TextColor3 = COLORS.text, Font = Enum.Font.GothamMedium, TextSize = 12, AutoButtonColor = false }, btnRow)
	corner(meBtn, 6); outline(meBtn, COLORS.line, 1)
	connect(meBtn.MouseButton1Click, function()
		local id = localPlayer and localPlayer.UserId
		if not id then return end
		for entry in string.gmatch(Settings.whitelistIds or "", "([^,]+)") do
			if tonumber(string.gsub(entry, "%s+", "")) == id then Gui.notify("already listed"); return end
		end
		local idStr = tostring(id)
		if (Settings.whitelistIds or "") == "" then Settings.whitelistIds = idStr
		else Settings.whitelistIds = Settings.whitelistIds .. "," .. idStr end
		Config.queueSave()
		Gui.refreshWhitelist()
		enforceWhitelist()
		Gui.notify("added self")
	end)

	local clearBtn = create("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 6), Size = UDim2.new(0.5, -20, 1, -12), BackgroundColor3 = COLORS.accent, BackgroundTransparency = 0.4, BorderSizePixel = 0, Text = "Clear all", TextColor3 = COLORS.ink, Font = Enum.Font.GothamMedium, TextSize = 12, AutoButtonColor = false }, btnRow)
	corner(clearBtn, 6)
	connect(clearBtn.MouseButton1Click, function()
		Settings.whitelistIds = ""
		Config.queueSave()
		Gui.refreshWhitelist()
		enforceWhitelist()
		Gui.notify("cleared")
	end)

	local statusPanel = Gui.panel(wlTab, "Status", 2)
	Gui.stat(statusPanel, "Your UserId", function() return tostring(localPlayer and localPlayer.UserId or "?") end)
	Gui.stat(statusPanel, "Whitelisted", function() return isWhitelisted() and "yes" or "no" end)
	Gui.stat(statusPanel, "Count", function()
		local n = 0
		for entry in string.gmatch(Settings.whitelistIds or "", "([^,]+)") do
			local t = string.gsub(entry, "%s+", "")
			if t ~= "" then n = n + 1 end
		end
		return tostring(n)
	end)

	Gui.refreshWhitelist()
	Gui.select("Combat")

	local dragging = false
	local dragOffset = nil
	connect(Gui.window.InputBegan, function(input)
		local t = input.UserInputType
		if not (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) then return end
		if Gui.closeButton then
			local cbAbs = Gui.closeButton.AbsolutePosition
			local cbSize = Gui.closeButton.AbsoluteSize
			if input.Position.X >= cbAbs.X and input.Position.X <= cbAbs.X + cbSize.X
				and input.Position.Y >= cbAbs.Y and input.Position.Y <= cbAbs.Y + cbSize.Y then return end
		end
		local absPos = Gui.window.AbsolutePosition
		local sc = Gui.windowScale and Gui.windowScale.Scale or 1
		if input.Position.Y - absPos.Y <= 40 * sc then
			dragging = true
			dragOffset = Vector2.new(input.Position.X - absPos.X, input.Position.Y - absPos.Y)
		end
	end)
	connect(userInputService.InputEnded, function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then dragging = false; dragOffset = nil end
	end)
	connect(userInputService.InputChanged, function(input)
		if not dragging or not dragOffset then return end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
			Gui.window.Position = UDim2.fromOffset(input.Position.X - dragOffset.X, input.Position.Y - dragOffset.Y)
		end
	end)
end

connect(userInputService.InputBegan, function(input, processed)
	if processed then return end
	if Gui.capture then Gui.capture(input.KeyCode); return end
	if input.KeyCode == Enum.KeyCode[Settings.keyMenu] then Gui.setOpen(not Gui.window.Visible)
	elseif Settings.keyAutoBlock ~= "None" and input.KeyCode == Enum.KeyCode[Settings.keyAutoBlock] then Gui.set("autoBlock", not Settings.autoBlock)
	elseif Settings.keySideM1 ~= "None" and input.KeyCode == Enum.KeyCode[Settings.keySideM1] then Gui.set("sideM1", not Settings.sideM1)
	elseif Settings.keyBdcM1 ~= "None" and input.KeyCode == Enum.KeyCode[Settings.keyBdcM1] then Gui.set("bdcM1", not Settings.bdcM1) end
end)

connect(userInputService.InputChanged, function(input)
	if Gui.dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then Gui.dragging(input.Position) end
end)

connect(userInputService.InputEnded, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then Gui.dragging = nil end
end)

local function step()
	local now = os.clock()
	local myPos = getSelf()
	AutoBlock.step(now, myPos)
	for _, entry in ipairs(Gui.stats) do entry.label.Text = tostring(entry.read()) end
end
connect(runService.RenderStepped, step)

Config.load()
Gui.build()
Enemies.start()
Gui.notify("Owera Rage " .. VERSION .. " loaded")
if Settings.whitelistEnabled and not isWhitelisted() then
	task.delay(2, function() Gui.notify("not whitelisted — firing disabled") end)
end

connect(localPlayer.CharacterAdded, function()
	Block.holding = false
	Face.stop()
end)

shared.Owera = {
	detach = function()
		if detached then return end
		detached = true
		generation = generation + 1
		if Block.holding then Block.holding = false; send(RELEASE) end
		send({ Goal = "LeftClickRelease", Mobile = true })
		AutoBlock.reset()
		SideDash.reset()
		Bdc.reset()
		for _, record in pairs(Enemies.byModel) do
			record.alive = false
			for _, connection in ipairs(record.connections) do connection:Disconnect() end
			table.clear(record.connections)
		end
		table.clear(Enemies.byModel)
		for _, connection in ipairs(connections) do connection:Disconnect() end
		table.clear(connections)
		if Gui.gui then Gui.gui:Destroy(); Gui.gui = nil end
		shared.Owera = nil
	end,
}
