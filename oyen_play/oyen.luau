--!strict
-- The controller for Oyen, Momo and Tobi: reads the buttons, the keyboard and the drag, then writes every pose value each frame.
-- Two places: the field, where one of them plays freely, and the arena, where all three race (from "the race" on).
-- Poses are written as if he faces right; `mirror` turns them round for the left. Nothing here squashes him; `size` only makes a whole pet smaller when he is further away.

-- ---- things to tune
local WALK, RUN = 155, 570 -- pixels per second
local RUN_LIMIT = 5 -- seconds of running before he tires
local DASH = 930 -- top speed when left and right are tapped in turn; the quicker the taps, the closer he gets
local DASH_LIMIT = 4 -- seconds of that before he is worn out and drops to his knees
local ALTERNATE = 0.32 -- seconds between a left tap and a right tap that still count as one after the other
local KNEEL_BREATHS, KNEEL_BREATH = 8, 0.56 -- heavy breaths on hands and knees, seconds the first one takes; each is a little slower than the last
local KNEEL_DEEP, DEEP_BREATH = 2, 2.2 -- then deep ones, still on hands and knees
local TIRE_TIME = 3 -- seconds it takes him to slow down and stop once tired
local BREATHS, BREATH = 4, 0.8 -- heavy breaths, seconds each
local DOUBLE_TAP, HOLD = 0.3, 0.18 -- seconds between two taps, and how long the second one has to be held before he runs
local STOP = 1100 -- how hard he brakes
local TURN_PIXELS = 520 -- drag this far for one full turn
local JUMP_HEIGHT, JUMP_TIME = 125, 0.7
local FLICK = 1.2 -- let go of him while he turns this fast and he spins on. 2 is one full turn a second
local SPIN_MIN, SPIN_MAX, SPIN_DRAG = 2.8, 9, 0.75 -- slowest start, fastest, and how soon it wears off
local DIZZY_SPEED, DIZZY_TURNS, DIZZY_TIME = 4.2, 7, 4.6 -- this fast, or this far at speed, and his head spins; for so many seconds

-- ---- the race
local LENGTH = 12500 -- how long the track is, in the same pixels as the speeds above
local TEMPO = { { 0, 0 }, { 1, 170 }, { 2, 380 }, { 3, 510 }, { 4.2, 610 }, { 7, DASH } } -- taps per second, and the speed they give
local ENERGY = 6 -- seconds of flat-out sprinting in a full bar
local REFILL_RUN, REFILL_WALK = 13, 5 -- seconds to fill it again while running, and while walking or standing
local RACE_BREATHS, RACE_DEEP, RACE_TIRE = 3, 1, 0.9 -- a shorter rest than in the field
-- the others, for each level: slowest and fastest cruising and sprinting, the chance that one forgets his energy and has to rest,
-- and how much he slows down when he is far ahead
type Level = { cruise: { number }, burst: { number }, stumble: number, wait: number }
local LEVELS: { Level } = {
	{ cruise = { 190, 290 }, burst = { 300, 450 }, stumble = 0.5, wait = 0.75 }, -- easy
	{ cruise = { 290, 400 }, burst = { 480, 630 }, stumble = 0.3, wait = 0.85 }, -- medium
	{ cruise = { 400, 480 }, burst = { 650, 780 }, stumble = 0.15, wait = 0.95 }, -- hard
	{ cruise = { 500, 560 }, burst = { 820, 920 }, stumble = 0, wait = 1 }, -- world class
}
local LEVEL_AT = { { 516, 66 }, { 697, 78 }, { 872, 60 }, { 1069, 100 } } -- x and half the width of the four buttons, repeated in arena.py
local LEVEL_Y = 152
local LANES = { { 0, 640, 0.66 }, { 114, 552, 0.6 }, { 208, 480, 0.545 } } -- x, feet and size: the player in front, then the others
local GROUND = 0.6 -- pixels on screen for a pixel of track
local SPOTS = { 560, 810, 1060 } -- where they stand to be picked, repeated in arena.py
local QUARTERS = 4 -- how many marks on the way give a split time
local PHOTO = { close = 0.5, front = 1.9, face = 3.6, open = 5.9, finish = 6.6 } -- seconds: the frame closes, second picture, third picture, the frame opens, the race goes on
local SLOW = 0.13 -- how fast time runs in the first picture
local BLINK = 0.12 -- seconds the shutter takes to shut, and as long to open
local HOLE = { 640, 398, 500 } -- middle of the photo and its height, repeated in arena.py
local TAIL_LINE = { 37, 17, 0 } -- two of them have a tail that is itself a line, this thick
local RIM = 30 -- the white line round the pet that is marked, repeated in rim.py
local TITLES = { "titleOyen", "titleMomo", "titleTobi" }

local CENTRE, FEET, RIG = 640, 600, 518
local RIG_X = 218.59
local SIDE, HEAD = 0.42, -0.22 -- how far he turns to run; his head stays a little toward us
local KNEEL_TURN = 0.38 -- how far he faces away from us on his knees
local CROUCH = 40
local FOLD, TUCK = 0.2, 0.22 -- how far a forearm folds in before it needs the front layer; seconds it takes to get there
local LOOK = 0.24 -- how far his head turns after the cursor
local STRIP = { front = 1700, middle = 1900, back = 1500, ridge = 900 }
local PACE = { front = 1.5, middle = 1, back = 0.27, ridge = 0.09 }
local BUTTONS: { [string]: { number } } =
	{ goLeft = { 104, 640 }, goRight = { 222, 640 }, pace = { 940, 640 }, slide = { 1058, 640 }, hop = { 1176, 640 }, swap = { 84, 84 }, toRace = { 206, 84 }, sound = { 328, 84 } }
local ARENA: { [string]: { number } } = { home = { 84, 84 }, sound = { 206, 84 }, tapL = { 104, 634 }, tapR = { 1176, 634 }, again = { 1176, 634 }, play = { 900, 350 } }
local ARENA_KEYS: { [number]: string } = { [262] = "tapR", [68] = "tapR", [263] = "tapL", [65] = "tapL", [32] = "ok", [257] = "ok", [335] = "ok", [256] = "home", [77] = "sound",
	[49] = "level1", [50] = "level2", [51] = "level3", [52] = "level4", [265] = "harder", [264] = "easier" }
-- length of each tune in seconds, before it starts again; repeated in sounds.py
local TUNES: { [string]: number } = { home = 32 * 60 / 116, menu = 32 * 60 / 105, race = 64 * 60 / 176, won = 32 * 60 / 138, lost = 32 * 60 / 92 }
local MUSIC = 0.5 -- how loud
local ARENA_STRIP = { track = 1320, crowd = 1320, tents = 1500, verge = 1400 }
local ARENA_PACE = { track = 1, crowd = 0.62, tents = 0.2, verge = 1.35 }
local KEYS: { [number]: string } = {
	[262] = "goRight", [68] = "goRight", [263] = "goLeft", [65] = "goLeft",
	[265] = "hop", [32] = "hop", [87] = "hop", [264] = "slide", [83] = "slide", [340] = "pace", [344] = "pace", [67] = "swap", [82] = "toRace", [77] = "sound",
}
local MOUTHS = { "smile", "smile_small", "open", "laugh", "o_small", "o", "o_big", "chew", "chew_open", "flat", "frown", "worried", "kiss" } -- his own mouths, same order as face.py
local MOUTH: { [string]: number } = {}
for i, name in MOUTHS do
	MOUTH[name] = (i - 1) / #MOUTHS
end
local PETS = { "Oyen", "Momo", "Tobi" } -- same order as in build_play.py
local LEAVE = 1500 -- how fast a pet hops out at the top when another takes its place
local MORPH = 0.15 -- seconds one mouth takes to turn into the next

type Pose = {
	nx: number, ny: number, nh: number, fx: number, fy: number, fh: number, -- near and far leg: ahead, up, turn
	nb: number, fb: number, side: number, -- knees, backwards is positive; the whole body ahead
	na: number, fa: number, ne: number, fe: number, -- arms and elbows, forward is negative
	tail: number, dip: number, up: number, lean: number, nod: number, lids: number,
	wave: number, waveBend: number, -- one arm on its own, his right
}
-- what an idle action asks of his face. look and pitch: -1 .. 1, right and down
type Mood = { mouth: string, look: number, pitch: number, eyesX: number, eyesY: number, roll: number, wink: number, cross: number, shut: number, happy: number }
type Puff = { kind: string, x: number, y: number, dx: number, dy: number, size: number, age: number, life: number, spin: number }
type Num = Property<number>
type Oyen = {
	out: { [string]: Num },
	held: { [string]: boolean }, touch: { [number]: string }, tap: { [string]: number },
	runMode: boolean, sprint: boolean, twice: boolean,
	mode: string, clock: number, now: number,
	vel: number, dir: number, cam: number, phase: number,
	yaw: number, yawVel: number, grabX: number, grabYaw: number, finger: number,
	height: number, rise: number, airborne: boolean, squat: number, landing: number,
	ran: number, tired: number, brake: number, spit: number, drip: number, breath: number,
	weight: { [string]: number }, puffs: { Puff },
	act: string, actClock: number, actOn: number, wait: number, bag: { string }, still: number,
	pointX: number, pointY: number, pointAge: number, grabAge: number, grabFar: number,
	face: Mood, mouthNow: string, mouthTo: string, mouthMix: number, sink: number, tuck: { [string]: number }, lid: number, air: number,
	chain: number, lastTap: string, lastAt: number, gap: number, dashDir: number, burn: number, spent: boolean, -- left and right in turn, and what it costs him
	seen: number, seenBefore: number, mouthX: number, mouthY: number, browX: number, browY: number, -- on his knees
	pet: number, leaving: boolean, greet: boolean, -- who is on, is he on his way out, has the next one yet to land
	x: number, y: number, size: number, -- where he stands on screen
	racing: boolean, ready: boolean, done: boolean, goal: number, energy: number, breaths: number, deeps: number, tire: number, -- in a race
	cruise: number, burst: number, low: number, fast: boolean, change: number, lateBy: number, -- how one of the others runs
	whirl: number, dizzy: boolean, was: number, turnTo: number, soft: boolean, -- being spun round
	mark: number, splits: { number }, finish: number, -- marks passed, the time at each, the time at the line
	hopX: number, hopFrom: number, hopTo: number, hops: number, hopTime: number, home: number, -- the winner's dance
}

local function clamp(v: number, a: number, b: number): number
	return math.max(a, math.min(b, v))
end
local function ease(t: number): number
	local c = clamp(t, 0, 1)
	return c * c * (3 - 2 * c)
end
local function approach(v: number, target: number, step: number): number
	return if v < target then math.min(v + step, target) else math.max(v - step, target)
end
local function wrap(v: number): number -- -1 .. 1, both ends are his back
	return (v + 1) % 2 - 1
end

local function rest(): Pose
	return { nx = 0, ny = 0, nh = 0, fx = 0, fy = 0, fh = 0, nb = 0, fb = 0, side = 0, na = 0, fa = 0, ne = 0, fe = 0, tail = 0, dip = 0, up = 0, lean = 0, nod = 0, lids = 0, wave = 0, waveBend = 0 }
end

-- ---------------------------------------------------------------- poses

local POSES: { [string]: (self: Oyen) -> Pose } = {}

-- ---------------------------------------------------------------- idle actions

-- time: how long it lasts. face(m, t) sets the face, body(p, t, on) the pose. on: 0 .. 1, eases it in and out
type Act = { time: number, face: (m: Mood, t: number) -> (), body: (p: Pose, t: number, on: number) -> () }

local function between(t: number, a: number, b: number): boolean
	return t >= a and t < b
end
local function still(_p: Pose, _t: number, _on: number) end

local ACTS: { [string]: Act } = {
	giggle = {
		time = 2.1,
		face = function(m, t)
			m.mouth, m.shut, m.happy, m.roll = if t % 0.3 < 0.17 then "laugh" else "open", 1, 1, 0.05 * math.sin(t * 6)
		end,
		body = function(p, t, on)
			local b = math.abs(math.sin(t * 10.5))
			p.dip, p.na, p.fa, p.ne, p.fe = on * 6 * b, on * (0.18 + 0.05 * b), -on * (0.18 + 0.05 * b), -on * 1.25, on * 1.25
			p.tail = on * 0.15 * math.sin(t * 10.5)
		end,
	},
	smile = {
		time = 1.9,
		face = function(m, t)
			m.mouth, m.roll, m.shut, m.happy = "open", 0.11, if between(t, 0.5, 1.4) then 1 else 0, 1
		end,
		body = function(p, t, on)
			p.na, p.fa, p.ne, p.fe, p.tail = on * 0.3, -on * 0.3, -on * 0.5, on * 0.5, on * 0.2 * math.sin(t * 7)
		end,
	},
	wink = {
		time = 1.6,
		face = function(m, t)
			m.mouth, m.roll, m.look, m.wink = "smile", -0.09, 0.25, if between(t, 0.45, 1.05) then 1 else 0
		end,
		body = still,
	},
	silly = {
		time = 2.4,
		face = function(m, t)
			m.mouth, m.cross, m.roll = "chew_open", 1, 0.13 * math.sin(t * 7)
		end,
		body = function(p, t, on)
			p.na, p.fa, p.ne, p.fe = on * 1.25, -on * 1.25, on * (0.9 + 0.25 * math.sin(t * 14)), -on * (0.9 + 0.25 * math.sin(t * 14))
		end,
	},
	pout = {
		time = 2.6,
		face = function(m, t)
			m.mouth, m.look, m.pitch, m.roll = "frown", 0.55, 0.45, 0.05
			m.eyesX, m.eyesY = if t < 1.5 then 0.6 else -1, if t < 1.5 then 0.7 else -0.2 -- looks away, then peeks back
		end,
		body = function(p, t, on)
			p.na, p.fa, p.ne, p.fe, p.dip = on * 0.1, -on * 0.1, -on * 1.45, on * 1.45, on * 4
		end,
	},
	look = {
		time = 3,
		face = function(m, t)
			m.mouth = if between(t, 1.4, 2.6) then "o_small" else "smile_small"
			m.look = if t < 1.3 then -0.8 elseif t < 2.6 then 0.8 else 0
			m.eyesX, m.pitch = m.look, if between(t, 1.6, 2.6) then -0.6 else 0
		end,
		body = still,
	},
	wave = {
		time = 2.3,
		face = function(m, t)
			m.mouth, m.roll = if t < 0.4 then "open" else "laugh", 0.06
		end,
		body = function(p, t, on)
			p.wave, p.waveBend, p.tail = on * 1.75, on * (0.55 + 0.4 * math.sin(t * 12)), on * 0.15 * math.sin(t * 8)
		end,
	},
	wiggle = {
		time = 2.6,
		face = function(m, t)
			m.mouth, m.roll = "open", 0.09 * math.sin(t * 6)
			m.eyesX = math.sin(t * 6)
		end,
		body = function(p, t, on)
			local w = math.sin(t * 6)
			p.nx, p.fx = on * 3, -on * 3
			p.na, p.fa, p.ne, p.fe = on * (0.45 + 0.35 * w), on * (-0.45 + 0.35 * w), -on * 0.8, on * 0.8
			p.dip, p.tail = on * 6 * w * w, on * 0.25 * w
		end,
	},
	yawn = {
		time = 2.9,
		face = function(m, t)
			m.mouth, m.pitch, m.shut = if t < 0.4 then "o" elseif t < 1.9 then "o_big" else "smile_small", if t < 1.9 then -0.7 else 0.1, if between(t, 0.5, 2.2) then 1 else 0
		end,
		body = function(p, t, on)
			local up = on * ease(t / 0.8) * (1 - ease((t - 1.8) / 0.7))
			p.na, p.fa, p.ne, p.fe = 1.5 * up, -1.5 * up, 0.6 * up, -0.6 * up
		end,
	},
	surprise = {
		time = 1.5,
		face = function(m, t)
			m.mouth, m.pitch, m.eyesY = if t < 1 then "o" else "smile", if t < 1 then -0.4 else 0, if t < 1 then -0.5 else 0
		end,
		body = function(p, t, on)
			p.na, p.fa, p.ne, p.fe = on * 0.6, -on * 0.6, -on * 1.2, on * 1.2
		end,
	},
}
ACTS.next = { -- did not win: a sheepish smile, a scratch of the head, then a nod: next time!
	time = 3.4,
	face = function(m, t)
		m.mouth = if t < 1.7 then "smile" elseif t < 2.8 then "open" else "smile"
		m.roll, m.shut, m.happy = if t < 1.7 then 0.09 else 0, if between(t, 0.5, 1.5) then 1 else 0, 1
		m.pitch = if between(t, 1.8, 2.8) then 0.35 * math.sin((t - 1.8) * 12.5) else 0
	end,
	body = function(p, t, on)
		local scratch = on * ease(t / 0.3) * (1 - ease((t - 1.6) / 0.35))
		p.wave, p.waveBend = 2.05 * scratch, (1.25 + 0.16 * math.sin(t * 17)) * scratch
		local fist = on * ease((t - 1.75) / 0.25)
		p.fa, p.fe, p.dip = -0.35 * fist, 1.7 * fist, on * 4 * math.abs(math.sin(t * 6)) * fist
	end,
}
ACTS.pick = {
	time = 1.2,
	face = function(m, _t)
		m.mouth = "laugh"
	end,
	body = function(p, t, on)
		p.na, p.fa, p.tail = on * 1.4, -on * 1.4, on * 0.2 * math.sin(t * 12)
	end,
}
local BAG = { "giggle", "wink", "look", "silly", "smile", "pout", "wave", "wiggle", "yawn", "surprise" }

local function play(self: Oyen, name: string)
	if self.actOn < 0.05 then
		self.act, self.actClock = name, 0
	end
end

function POSES.idle(self: Oyen): Pose
	local p = rest()
	if self.act ~= "" then
		ACTS[self.act].body(p, self.actClock, ease(self.actOn))
	end
	return p
end

function POSES.run(self: Oyen): Pose
	local p, a = rest(), -math.cos(math.pi * self.phase)
	local fast = clamp((math.abs(self.vel) - RUN) / (DASH - RUN), 0, 1)
	local s = math.sin(math.pi * self.phase)
	p.nx, p.fx = (32 + 10 * fast) * a, -(32 + 10 * fast) * a
	p.nh, p.fh = -0.46 * a, 0.46 * a
	p.ny = -24 * math.max(s, 0) - 7 * math.max(a, 0)
	p.fy = -24 * math.max(-s, 0) - 7 * math.max(-a, 0)
	p.na, p.fa = (0.6 + 0.25 * fast) * a, -(0.6 + 0.25 * fast) * a
	p.ne, p.fe = -1.75 + 0.35 * a, -1.75 - 0.35 * a
	p.up, p.lean, p.tail = (13 + 5 * fast) * math.abs(s), 0.07 + 0.08 * fast, 0.02 + 0.12 * a
	return p
end

function POSES.walk(self: Oyen): Pose
	-- the planted foot moves with the ground, the other swings through
	local p, t = rest(), self.phase % 2
	local u = t % 1
	local plant, swing, lift = 22 - 44 * u, -22 + 44 * ease(u), -10 * math.sin(math.pi * u)
	if t < 1 then
		p.nx, p.ny, p.fx, p.fy = swing, lift, plant, 0
	else
		p.fx, p.fy, p.nx, p.ny = swing, lift, plant, 0
	end
	p.nh, p.fh = -0.008 * p.nx, -0.008 * p.fx
	local weary = self.tired * math.sin(math.pi * u) -- tired: the foot hardly leaves the ground, the knee gives
	p.nb, p.fb = if t < 1 then 0.75 * weary else 0, if t < 1 then 0 else 0.75 * weary
	p.na, p.fa = p.nx * 0.013, p.fx * 0.013
	p.ne, p.fe = -0.35, -0.35
	p.up, p.lean, p.tail = 4 * math.sin(math.pi * u), 0.025, 0.06 * math.cos(math.pi * t)
	return p
end

function POSES.skid(self: Oyen): Pose
	local p = rest()
	p.nx, p.fx, p.nh, p.fh = 6, 46, -0.1, -0.6
	p.lean, p.nod, p.tail = -0.15, 0.05, 0.3
	p.ny, p.fy = -6 * math.sin(p.lean), -46 * math.sin(p.lean)
	p.na, p.fa, p.ne, p.fe = 1.05 + 0.1 * math.sin(self.now * 9), -1.1 - 0.1 * math.sin(self.now * 9), -0.25, -0.25
	return p
end

function POSES.crouch(self: Oyen): Pose
	-- low, feet out in front, arms around his knees
	local p, shake = rest(), 0.02 * math.sin(self.now * 22)
	p.nx, p.fx, p.nh, p.fh = 40, 58, -0.38, -0.38
	p.lean, p.nod, p.dip, p.tail = -0.1, 0.06, CROUCH, 0.25 + shake
	p.ny, p.fy = -40 * math.sin(p.lean), -58 * math.sin(p.lean)
	p.na, p.fa, p.ne, p.fe = -0.45 + shake, -0.55 + shake, -0.85, -0.85
	return p
end

function POSES.duck(self: Oyen): Pose
	-- from the front: a small ball, knees up before his tummy, arms around them
	local p = rest()
	p.nx, p.fx, p.dip = -7, 7, CROUCH
	p.na, p.fa, p.ne, p.fe = 0.12, -0.12, -1.3, 1.3
	p.tail = 0.15
	return p
end

function POSES.dizzy(self: Oyen): Pose
	-- arms out for balance, one foot up, then the other
	local p, t = rest(), self.clock
	local on = 1 - ease((t - DIZZY_TIME + 1.5) / 0.6)
	local step, sway = math.sin(t * 5.8 + 0.6), math.sin(t * 2.9)
	p.ny, p.fy = -11 * on * math.max(step, 0), -11 * on * math.max(-step, 0)
	p.na, p.fa = on * (0.75 + 0.35 * sway), on * (-0.75 + 0.35 * sway)
	p.ne, p.fe = on * (0.2 + 0.2 * math.sin(t * 7)), -on * (0.2 + 0.2 * math.sin(t * 7 + 1))
	p.dip, p.tail = on * (5 + 4 * math.sin(t * 5.8)), 0.25 * on * math.sin(t * 4)
	return p
end

function POSES.ready(self: Oyen): Pose
	-- on the start line: one foot back, knees soft, arms cocked, bouncing a little
	local p, b = rest(), 0.5 + 0.5 * math.sin(self.now * 9)
	p.nx, p.fx, p.nh, p.fh = -16, 18, 0.12, -0.16
	p.nb, p.fb = 0.28, 0.1
	p.lean, p.nod, p.dip, p.tail = 0.11, -0.03, 6 + 4 * b, 0.12 * math.sin(self.now * 6)
	p.ny, p.fy = 16 * math.sin(p.lean), -18 * math.sin(p.lean)
	p.na, p.fa, p.ne, p.fe = 0.5, -0.6, -1.5, -1.6
	return p
end

function POSES.squat(self: Oyen): Pose
	local p = rest()
	p.nx, p.fx, p.dip = 8, -8, 24
	p.na, p.fa, p.ne, p.fe = 0.35, -0.35, -0.15, 0.15
	return p
end

function POSES.air(self: Oyen): Pose
	-- a star: arms and legs as wide as they go. From the side that is a leap
	local p, flap = rest(), 0.12 * math.sin(self.now * 16)
	p.nx, p.fx, p.ny, p.fy, p.nh, p.fh = -4, 4, -10, -10, 0.55, -0.55
	local wide = 1.6 - 0.5 * math.min(math.abs(self.yaw) / SIDE, 1) + flap -- lower from the side, or his head hides them
	p.na, p.fa, p.ne, p.fe = wide, -wide, 0.12, -0.12
	p.tail = clamp(self.rise / 2400, -0.28, 0.28)
	return p
end

function POSES.pant(self: Oyen): Pose
	-- upright; his head hangs and his knees give as the air goes out
	local p, inhale = rest(), 0.5 - 0.5 * math.cos(math.tau * self.breath)
	p.dip = 9 * (1 - inhale)
	p.nod = 0.055 - 0.075 * inhale
	p.na, p.fa = -0.28 + 0.16 * inhale, -0.28 + 0.16 * inhale
	p.ne, p.fe, p.tail, p.lids = -0.12, -0.12, -0.3 + 0.08 * inhale, 0.8
	return p
end

function POSES.deep(self: Oyen): Pose
	local p, full = rest(), ease(self.clock / 1.05) * (1 - ease((self.clock - 1.4) / 0.35))
	p.dip = 5 * (1 - full)
	p.nod = 0.03 - 0.07 * full
	p.na, p.fa = -0.25 + 0.67 * full, -0.25 - 0.17 * full
	p.ne, p.fe, p.tail = -0.12 - 0.38 * full, -0.12 - 0.38 * full, -0.3 + 0.46 * full
	return p
end

-- Down on his knees and up again. Every key says where things are on the ground, for facing right: x is ahead of where he stood,
-- y is up from the ground (negative). Hands and knees stay where they are put; the thighs, shins and arms bend to reach them.
type Key = {
	at: number, -- seconds
	hx: number, hy: number, turn: number, nod: number, -- hips, how far his back leans over, head
	nk: number, ns: number, nl: number, fk: number, fs: number, fl: number, -- near and far knee: ahead, turn of the shin (0 upright, 1.7 flat behind him), foot off the ground
	nax: number, nay: number, fax: number, fay: number, -- near and far hand
	tail: number, seen: number, -- how far the view has moved along with him
}
local FLAT = 1.7
local function key(at: number, hips: { number }, near: { number }, far: { number }, hands: { number }, tail: number, seen: number): Key
	return {
		at = at, hx = hips[1], hy = hips[2], turn = hips[3], nod = hips[4], nk = near[1], ns = near[2], nl = near[3], fk = far[1], fs = far[2], fl = far[3],
		nax = hands[1], nay = hands[2], fax = hands[3], fay = hands[4], tail = tail, seen = seen,
	}
end
local DROP: { Key } = { -- a stagger, one knee, the other knee, then his hands catch him
	key(0, { 0, -78, 0, 0.04 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, -58, 0, -58 }, -0.1, 0),
	key(0.18, { 5, -76, 0.06, 0.05 }, { 0, 0, 0 }, { 22, 0.35, 9 }, { 10, -60, 6, -60 }, 0, 6),
	key(0.36, { 16, -71, 0.14, 0.07 }, { 0, 0.35, 0 }, { 40, 0, 0 }, { 24, -62, 22, -62 }, 0.1, 16),
	key(0.66, { 18, -62, 0.36, 0.04 }, { 4, 1.55, 0 }, { 42, 0.05, 0 }, { 66, -56, 74, -58 }, 0.25, 30),
	key(0.9, { 14, -70, 0.78, -0.2 }, { 4, FLAT, 0 }, { 33, 1.1, 0 }, { 98, -22, 108, -26 }, 0.15, 44),
	key(1.04, { 11, -69, 1.1, -0.34 }, { 4, FLAT, 0 }, { 25, 1.6, 0 }, { 100, -3, 108, -19 }, -0.1, 50),
	key(1.2, { 10, -66, 1.22, -0.42 }, { 4, FLAT, 0 }, { 24, FLAT, 0 }, { 100, -3, 108, -19 }, -0.25, 53),
	key(1.5, { 12, -76, 1.15, -0.45 }, { 4, FLAT, 0 }, { 24, FLAT, 0 }, { 100, -3, 108, -19 }, -0.2, 54),
}
local CRAWL = DROP[#DROP]
local STAND: { Key } = { -- hips back, one foot forward, hands from the ground to that knee, weight over it, push, and the other foot comes up beside it
	key(0, { 12, -76, 1.15, -0.45 }, { 4, FLAT, 0 }, { 24, FLAT, 0 }, { 100, -3, 108, -19 }, -0.2, 54),
	key(0.3, { 4, -73, 1.08, -0.42 }, { 4, FLAT, 0 }, { 28, 1.5, 2 }, { 98, -3, 108, -19 }, -0.05, 54),
	key(0.62, { 9, -74, 0.86, -0.32 }, { 4, FLAT, 0 }, { 48, 0.6, 9 }, { 88, -12, 104, -21 }, 0.1, 54),
	key(0.88, { 15, -66, 0.66, -0.2 }, { 4, 1.65, 0 }, { 59, 0, 0 }, { 76, -42, 88, -56 }, 0.08, 54),
	key(1.22, { 28, -62, 0.6, -0.2 }, { 6, 1.45, 0 }, { 60, 0.04, 0 }, { 78, -69, 86, -70 }, -0.05, 54),
	key(1.54, { 45, -69, 0.48, -0.17 }, { 18, 0.95, 0 }, { 58, 0.03, 0 }, { 78, -68, 86, -69 }, -0.15, 54),
	key(1.84, { 54, -76, 0.24, -0.08 }, { 40, 0.7, 7 }, { 54, 0, 0 }, { 68, -63, 74, -64 }, -0.1, 54),
	key(2.1, { 55, -80, 0.03, 0.02 }, { 54, 0.1, 2 }, { 54, 0, 0 }, { 56, -59, 59, -59 }, 0.08, 54),
	key(2.36, { 54, -76, -0.02, 0.04 }, { 54, 0, 0 }, { 54, 0, 0 }, { 53, -57, 53, -57 }, 0.05, 54),
	key(2.66, { 54, -78, 0, 0 }, { 54, 0, 0 }, { 54, 0, 0 }, { 54, -58, 54, -58 }, 0, 54),
}
local UP = STAND[#STAND].at
local LATE = { nod = 0.07, tail = 0.12, nax = 0.03, nay = 0.03 } -- seconds these trail behind the hips

-- one value along the keys: smooth through each of them, never past it, so nothing sinks into the ground
local function along(keys: { Key }, name: string, t: number): number
	local n = #keys
	local function v(i: number): number
		return (keys[i] :: any)[name]
	end
	if t <= keys[1].at then
		return v(1)
	elseif t >= keys[n].at then
		return v(n)
	end
	local i = 1
	while keys[i + 1].at < t do
		i += 1
	end
	local function slope(j: number): number
		if j <= 1 or j >= n then
			return 0
		end
		local a, b = (v(j) - v(j - 1)) / (keys[j].at - keys[j - 1].at), (v(j + 1) - v(j)) / (keys[j + 1].at - keys[j].at)
		return if a * b <= 0 then 0 else 2 * a * b / (a + b)
	end
	local span = keys[i + 1].at - keys[i].at
	local u = (t - keys[i].at) / span
	local u2, u3 = u * u, u * u * u
	return (2 * u3 - 3 * u2 + 1) * v(i) + (u3 - 2 * u2 + u) * span * slope(i) + (3 * u2 - 2 * u3) * v(i + 1) + (u3 - u2) * span * slope(i + 1)
end

local function spin(x: number, y: number, a: number): (number, number)
	return x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
end

local THIGH, SHIN, KNEE, TOE = 39, 43, 25, 26 -- of his legs: lengths, half the width of a knee, how far the toes stick out
local HIP, SHOULDER, NECK = 78, 90, 115 -- hips over the ground when he stands; shoulder and neck over the hips
local UPPER, FORE = 46, 64

-- a gasp: in quickly, out in a rush, a short rest at the bottom. u: 0 .. 1
local function gasp(u: number): number
	u %= 1
	return if u < 0.42 then ease(u / 0.42) else 1 - ease((u - 0.42) / 0.46)
end
local function sigh(t: number): number
	return ease(t / 1.1) * (1 - ease((t - 1.45) / 0.55))
end

function POSES.kneel(self: Oyen): Pose
	local p = rest()
	local keys = if self.mode == "rise" then STAND else DROP
	local k = {}
	for name in CRAWL :: any do
		k[name] = along(keys, name, (if self.mode == "kneelDeep" then CRAWL.at + 1 else self.clock) - ((LATE :: any)[name] or 0))
	end
	if self.mode == "kneel" then -- back and head heave, the head a little after the back; slower and shallower as he recovers
		local on = ease((self.clock - 1.1) / 0.4) * (1 - 0.35 * self.breath / KNEEL_BREATHS)
		local air, after = on * gasp(self.breath), on * gasp(math.max(self.breath - 0.14, 0))
		k.turn -= 0.1 * air
		k.hy += 6 * air
		k.hx += 1.6 * on * math.sin(self.clock * 1.7)
		k.nod += 0.09 - 0.16 * after
		k.tail += 0.1 * after
	elseif self.mode == "kneelDeep" then -- chest and head come right up over his straight arms, then sink with the long breath out
		local full, after = sigh(self.clock % DEEP_BREATH), sigh(math.max(self.clock - 0.1, 0) % DEEP_BREATH)
		k.turn -= 0.27 * full
		k.hy += 19 * full
		k.nod += 0.09 * (1 - ease(self.clock / (self.deeps * DEEP_BREATH))) - 0.12 * after
		k.tail += 0.25 * after
	end
	self.seen = k.seen

	local hx, hy, turn = k.hx - k.seen, k.hy, k.turn
	local bx, by = spin(hx, hy, -turn) -- the whole body turns about the ground under him; this slides it so his hips land where they should
	p.lean, p.side, p.dip, p.nod, p.tail = turn, bx, by + HIP, k.nod, k.tail
	local function leg(ahead: number, shin: number, lift: number, off: number): (number, number, number, number)
		local kx = ahead - k.seen
		local ky = -math.max(KNEE, SHIN * math.cos(shin) + TOE * math.sin(math.max(shin, 0))) - lift -- as low as the knee or the toes allow
		local thigh = math.atan2(hx - kx, ky - hy)
		local x, y = spin(0, THIGH, thigh)
		x, y = spin(kx - x, ky - y, -turn)
		local ox, oy = spin(off, 0, -turn) -- the leg is drawn a little beside his middle, and that swings round with his back
		return x - bx + ox - off, y + oy + SHIN + THIGH, thigh - turn, shin - thigh
	end
	p.nx, p.ny, p.nh, p.nb = leg(k.nk, k.ns, k.nl, -10)
	p.fx, p.fy, p.fh, p.fb = leg(k.fk, k.fs, k.fl, 17)
	local sx, sy = spin(0, -SHOULDER, turn)
	local function arm(x: number, y: number): (number, number)
		local dx, dy = x - k.seen - hx - sx, y - hy - sy
		local d = clamp(math.sqrt(dx * dx + dy * dy), 30, UPPER + FORE)
		local bend = math.acos(clamp((d * d - UPPER * UPPER - FORE * FORE) / (2 * UPPER * FORE), -1, 1))
		return math.atan2(-dx, dy) + math.atan2(FORE * math.sin(bend), UPPER + FORE * math.cos(bend)) - turn, -bend
	end
	p.na, p.ne = arm(k.nax, k.nay)
	p.fa, p.fe = arm(k.fax, k.fay)
	local nx, ny = spin(0, -NECK, turn) -- where his mouth and brow are, for breath and sweat
	local mx, my = spin(72, -23, turn + 1.2 * k.nod)
	self.mouthX, self.mouthY, self.browX, self.browY = hx + nx + mx, hy + ny + my, hx + nx, hy + ny
	return p
end

-- ---------------------------------------------------------------- smoke, breath, sweat

local function puff(self: Oyen, kind: string, x: number, y: number, dx: number, dy: number, size: number, life: number)
	if #self.puffs < 90 then
		table.insert(self.puffs, { kind = kind, x = x, y = y, dx = dx, dy = dy, size = size, age = 0, life = life, spin = if math.random() < 0.5 then 0.5 else -0.45 })
	end
end

local function dust(self: Oyen, x: number, size: number, rise: number)
	puff(self, "dust", CENTRE + self.cam + x, FEET - 8, -26 * self.dir, -rise, size, 0.7)
end

local function blow(self: Oyen, size: number, rise: number)
	local low = (self.weight.kneel or 0) > 0.5
	puff(self, "air", CENTRE + (if low then self.mouthX else 72) * self.dir, if low then FEET + self.mouthY else 384, 80 * self.dir, rise, size, 0.5)
end

local function sweat(self: Oyen, side: number)
	local low = (self.weight.kneel or 0) > 0.5
	puff(self, "sweat", CENTRE + (if side < 0 then -84 else 100) + (if low then self.browX * self.dir else 0), 214 + (if low then self.browY + 193 else 0) + 20 * math.random(), 62 * side, 0, 1.7, 0.6)
end

-- ---------------------------------------------------------------- input

local function press(self: Oyen, name: string)
	if name == "swap" then -- he hops out at the top, the next one drops in
		if not self.leaving and self.mode ~= "held" then
			self.leaving, self.mode, self.clock, self.act, self.actOn = true, "free", 0, "", 0
			if self.airborne then
				self.rise = LEAVE
			else
				self.squat = 0.12
			end
		end
	elseif name == "pace" then
		self.runMode = not (self.runMode or self.sprint) -- what the button shows, he does
		self.sprint, self.tap = false, {}
	elseif name == "goLeft" or name == "goRight" then
		local gap, way = self.now - self.lastAt, if name == "goLeft" then -1 else 1
		if name ~= self.lastTap and gap < ALTERNATE then
			self.chain += 1
			self.gap += (gap - self.gap) * 0.5
		else
			self.chain, self.gap, self.dashDir = 1, ALTERNATE, if math.abs(self.vel) > 60 then self.dir else way
		end
		self.twice = name == self.lastTap and gap < DOUBLE_TAP
		self.lastTap, self.lastAt = name, self.now
		self.dir = if self.chain > 1 and self.mode == "free" then self.dashDir elseif self.mode == "free" and math.abs(self.vel) < 60 then (if name == "goLeft" then -1 else 1) else self.dir
	elseif name == "hop" and self.mode == "free" and not self.airborne and self.squat <= 0 then
		self.squat = 0.08
	elseif name == "slide" and self.mode == "free" and not self.airborne then
		if math.abs(self.vel) > 90 then
			self.mode, self.clock = "crouch", 0
			self.vel = self.dir * math.max(math.abs(self.vel), RUN * 0.8)
		end
	end
end

local function down(self: Oyen, name: string): boolean
	if self.held[name] then
		return true
	end
	for _, held in self.touch do
		if held == name then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------- behaviour

local function rate(self: Oyen, want: number, dt: number, accel: number)
	self.vel = approach(self.vel, want, accel * dt)
end

local function think(self: Oyen, dt: number)
	self.now += dt
	local left, right = down(self, "goLeft"), down(self, "goRight")
	local want = if left == right then 0 elseif left then -1 else 1
	local speed = math.abs(self.vel)
	self.clock += dt
	-- one tap is a step, a held arrow keeps him going, two taps with the second one held make him run
	if want == 0 then
		self.sprint = false
	elseif self.twice and self.now - self.lastAt > HOLD then
		self.sprint, self.twice = true, false
	end
	local tapping = self.chain > 1 and self.now - self.lastAt < math.min(ALTERNATE, 1.5 * self.gap) + 0.05

	if self.mode == "free" and self.racing then
		local fast = speed > RUN * 1.08
		if not self.done then
			self.energy += dt * (if fast then -clamp((speed - RUN) / (DASH - RUN), 0.3, 1) / ENERGY elseif speed > WALK * 1.7 then 1 / REFILL_RUN else 1 / REFILL_WALK)
			self.energy = clamp(self.energy, 0, 1)
		end
		rate(self, self.goal, dt, if self.done then 520 elseif self.goal > speed then 1100 else 800)
		if self.energy <= 0 and not self.done then -- all used up: he slows, drops to his knees and has to rest
			self.spent, self.mode, self.clock = true, "tiring", 0
		end
	elseif self.mode == "free" then
		local top = if self.runMode or self.sprint then RUN else WALK
		if tapping then -- left, right, left, right: he keeps his way, and from the fourth tap on the taps set his speed
			want = self.dashDir
			top = if self.chain > 3 then RUN * 0.8 + (DASH - RUN * 0.8) * clamp((ALTERNATE - self.gap) / 0.18, 0, 1) else top
		end
		if self.brake > 0 then -- skidding: until he stops, or is told to go on the same way
			rate(self, 0, dt, STOP)
			if speed < 12 or (want == self.dir and not self.airborne) then
				self.brake = 0
			end
		elseif self.airborne then
			rate(self, if want == self.dir then want * top else self.vel, dt, 500)
		elseif want ~= 0 and want ~= self.dir and speed > 40 then
			if speed > WALK * 1.4 then
				self.brake = 1
			else
				rate(self, 0, dt, 1400)
			end
		elseif want ~= 0 then
			self.dir = want
			rate(self, want * top, dt, if speed > top then 500 else 1300)
		elseif speed > WALK * 1.4 then
			self.brake = 1
		else
			rate(self, 0, dt, 700)
		end
		self.ran = if speed > WALK * 1.6 then self.ran + dt else math.max(self.ran - 1.5 * dt, 0)
		self.burn = if speed > RUN * 1.08 then self.burn + dt * clamp((speed - RUN) / (DASH - RUN), 0.4, 1) else math.max(self.burn - 0.7 * dt, 0)
		if (self.ran > RUN_LIMIT or self.burn > DASH_LIMIT) and not self.airborne then
			self.spent = self.burn > 1.2
			self.mode, self.clock, self.brake, self.squat = "tiring", 0, 0, 0
		end
	elseif self.mode == "crouch" then
		rate(self, 0, dt, 430)
		if speed < 14 or (speed < WALK and want == self.dir) then
			self.mode, self.clock = "free", 0
		end
	elseif self.mode == "tiring" then
		local resting = not self.racing and want == 0 and not tapping -- nobody asks him to go on: he stops at once
		if resting then
			self.clock += 2.5 * dt
		end
		self.tired = ease(self.clock / self.tire)
		local cap = RUN + (WALK * 0.75 - RUN) * ease(self.clock / (self.tire * 0.65))
		rate(self, if self.clock < self.tire and not resting then self.dir * cap else 0, dt, if resting then STOP else 900)
		self.drip -= dt
		if self.drip <= 0 then
			self.drip = 0.34
			sweat(self, if math.random() < 0.6 then -self.dir else self.dir)
		end
		if self.clock > self.tire and speed < 5 then
			self.mode, self.clock, self.breath, self.vel, self.spit = if self.spent then "kneel" else "pant", 0, 0, 0, 0
			self.ran, self.burn = 0, 0 -- paid for: being picked up while he rests does not tire him again
		end
	elseif self.mode == "pant" then
		local before = self.breath
		self.breath = self.clock / BREATH
		if before % 1 < 0.5 and self.breath % 1 >= 0.5 then
			blow(self, 0.55, -16)
			blow(self, 0.36, -30)
			sweat(self, -self.dir)
		end
		if self.breath >= BREATHS then
			self.mode, self.clock, self.spit = "deep", 0, 0
		end
	elseif self.mode == "kneel" then
		self.energy = math.min(self.energy + dt / 12, 1)
		local before = self.breath
		if self.clock > 1.15 then -- first he drops
			self.breath += dt / (KNEEL_BREATH * (1 + 0.6 * self.breath / KNEEL_BREATHS))
		end
		for at, d in { [0.62] = -6, [1] = 88 } do -- a knee, then his hands
			if self.clock >= at and self.clock - dt < at then
				dust(self, (d - 12) * self.dir, 0.6 + 0.2 * math.random(), 12)
				dust(self, (d + 14) * self.dir, 0.5 + 0.2 * math.random(), 16)
			end
		end
		if before % 1 < 0.48 and self.breath % 1 >= 0.48 then
			blow(self, 0.75, -10)
			blow(self, 0.5, -30)
			sweat(self, -self.dir)
			sweat(self, self.dir)
		end
		if self.breath >= self.breaths then
			self.mode, self.clock, self.spit = "kneelDeep", 0, 0
		end
	elseif self.mode == "kneelDeep" then
		local t = self.clock
		self.energy = math.min(self.energy + dt / 7, 1)
		self.tired = 1 - ease(t / (self.deeps * DEEP_BREATH))
		local n = math.floor(t / DEEP_BREATH)
		if t > 0 and self.spit < 5 * (n + 1) and t % DEEP_BREATH > 1.5 + (self.spit - 5 * n) * 0.06 then
			self.spit += 1
			blow(self, 0.45 + 0.3 * math.random(), 8 - 36 * math.random())
		end
		if t >= self.deeps * DEEP_BREATH then
			self.mode, self.clock = "rise", 0
		end
	elseif self.mode == "rise" then
		self.tired = 0
		self.energy = math.min(self.energy + dt / 9, 1)
		if self.clock > UP then
			self.mode, self.clock, self.ran, self.burn, self.spent = "free", 0, 0, 0, false
		end
	elseif self.mode == "deep" then
		self.tired = 1 - ease(self.clock / 1.2)
		if self.clock > 1.42 and self.spit < 5 and self.clock > 1.42 + self.spit * 0.06 then
			self.spit += 1
			blow(self, 0.45 + 0.3 * math.random(), 8 - 36 * math.random())
		end
		if self.clock > 1.95 then
			self.mode, self.clock, self.ran, self.tired = "free", 0, 0, 0
		end
	elseif self.mode == "held" then
		rate(self, 0, dt, 2600)
		self.brake = 0
		self.yawVel += ((self.yaw - self.was) / dt - self.yawVel) * (1 - math.exp(-16 * dt))
	elseif self.mode == "spin" then -- let go in full swing: he turns on by himself, slower and slower, and comes to rest facing us
		rate(self, 0, dt, 2600)
		self.yawVel -= self.yawVel * SPIN_DRAG * dt
		self.yaw += self.yawVel * dt
		if math.abs(self.yawVel) < 1.7 then
			self.yaw = wrap(self.yaw)
			self.turnTo = if self.yawVel * self.yaw > 0 then 2 * math.sign(self.yaw) else 0
			self.mode, self.clock, self.soft = "back", 0, true
		end
	elseif self.mode == "back" then -- he swings back to face us
		local pull, drag = if self.soft then 16 else 150, if self.soft then 7 else 17
		self.yawVel += ((self.turnTo - self.yaw) * pull - self.yawVel * drag) * dt
		self.yaw += self.yawVel * dt
		if math.abs(self.yaw - self.turnTo) < 0.01 and math.abs(self.yawVel) < 0.05 then
			local spent = self.tired > 0.4
			self.yaw, self.turnTo, self.soft = 0, 0, false
			self.mode, self.clock, self.breath = if spent then (if self.spent then "kneel" else "pant") elseif self.dizzy then "dizzy" else "free", 0, 0
			self.tired = if spent then 1 else 0
			self.dizzy, self.whirl = false, 0
		end
	elseif self.mode == "dizzy" then -- the world still turns: he staggers from foot to foot, then shakes it off
		self.x = CENTRE + 24 * math.sin(self.clock * 2.9) * ease(self.clock / 0.5) * (1 - ease((self.clock - DIZZY_TIME + 1.5) / 0.6))
		if self.clock > DIZZY_TIME then
			self.mode, self.clock, self.x, self.wait = "free", 0, CENTRE, 1.5
		end
	end
	if self.mode == "held" or self.mode == "spin" then
		local fast = math.abs(self.yawVel)
		self.whirl = if fast > 2.4 then self.whirl + math.abs(self.yaw - self.was) else math.max(self.whirl - 2 * dt, 0)
		self.dizzy = self.dizzy or self.whirl > DIZZY_TURNS or self.mode == "spin" and fast > DIZZY_SPEED
	end
	self.was = self.yaw

	if self.mode == "joy" then -- the winner hops about, and every third hop is a twirl
		if not self.airborne and self.squat <= 0 and self.landing <= 0 then
			self.squat, self.hops, self.hopTime = 0.1, self.hops + 1, 0
			self.hopFrom, self.hopTo = self.hopX, if self.hops % 3 == 0 then 0 elseif self.hopX >= 0 and self.hops % 2 == 0 then -62 else 62
		elseif self.airborne then
			self.hopTime += dt
			local u = clamp(self.hopTime / JUMP_TIME, 0, 1)
			self.hopX = self.hopFrom + (self.hopTo - self.hopFrom) * u
			self.yaw, self.yawVel = if self.hops % 3 == 0 then 2 * ease(u) else 0, 0
		else
			self.yaw = 0
		end
	end

	-- jump
	if self.squat > 0 then
		self.squat -= dt
		if self.squat <= 0 then
			self.airborne, self.rise, self.brake = true, if self.leaving then LEAVE else 4 * JUMP_HEIGHT / JUMP_TIME, 0
		end
	end
	if self.airborne then
		self.height += self.rise * dt
		if not self.leaving then
			self.rise -= 8 * JUMP_HEIGHT / JUMP_TIME ^ 2 * dt
		elseif self.height > FEET + 60 then
			self.pet, self.leaving, self.rise = self.pet % #PETS + 1, false, 0
			self.ran, self.tired, self.burn, self.spent, self.chain, self.greet = 0, 0, 0, false, 0, true
		end
		if self.height <= 0 then
			self.height, self.airborne, self.landing = 0, false, 0.16
			if self.greet then
				self.greet, self.wait, self.bag = false, 0.3, table.clone(BAG)
				table.insert(self.bag, "smile") -- drawn from the end
			end
			for _, d in { -46, -16, 34, 60 } do
				dust(self, d, 0.6 + 0.3 * math.random(), 18)
			end
		end
	end
	self.landing = math.max(self.landing - dt, 0)

	-- which way he faces
	if self.mode ~= "held" and self.mode ~= "back" and self.mode ~= "spin" and self.mode ~= "joy" then
		local moving = math.abs(self.vel) > 8 or self.racing and not self.done or want ~= 0 and self.mode == "free"
		local aim = if self.mode == "pant" or self.mode == "deep" then 0.31 * self.dir elseif string.sub(self.mode, 1, 5) == "kneel" or self.mode == "rise" and self.clock < UP - 0.25 then KNEEL_TURN * self.dir elseif moving then SIDE * self.dir else 0
		self.yawVel += ((aim - self.yaw) * 196 - self.yawVel * 28) * dt -- a spring, so the turn starts softly and his arm comes round with it
		self.yaw += self.yawVel * dt
	end

	-- the ground, his steps and his dust
	if self.mode == "kneel" and self.clock <= dt then
		self.seen, self.seenBefore = 0, 0
	end
	self.cam += (self.seen - self.seenBefore) * self.dir
	self.seenBefore = self.seen
	self.cam += self.vel * dt
	local v, before = math.abs(self.vel), self.phase
	self.phase += v * dt / (44 + 41 * clamp((v - WALK) / (RUN - WALK), 0, 1))
	if v < 5 then
		self.phase = 0.5
	end
	local sliding = self.brake > 0 or self.mode == "crouch"
	self.drip = if sliding then self.drip - dt else self.drip
	if sliding and not self.airborne and self.drip <= 0 and v > 60 then
		self.drip = 0.075
		dust(self, -14 * self.dir, 0.8 + 0.7 * math.random(), 24 + 34 * math.random())
	elseif not sliding and not self.airborne and v > RUN * 0.6 and math.floor(before / 2) ~= math.floor(self.phase / 2) then
		dust(self, -30 * self.dir, if v > RUN * 1.08 then 0.75 else 0.4, 16)
	end
end

-- the idle actions: something from the bag whenever he has stood still for a moment
local function idle(self: Oyen, dt: number)
	local calm = self.mode == "free" and not (self.racing and not self.done) and math.abs(self.vel) < 12 and not self.airborne and self.squat <= 0 and not down(self, "slide")
	self.pointAge += dt
	self.still = if calm then self.still + dt else 0
	if self.act ~= "" then
		self.actClock += dt
		local running = calm and self.actClock < ACTS[self.act].time - 0.35
		self.actOn = approach(self.actOn, if running then 1 else 0, dt / 0.35)
		if not running and self.actOn <= 0 then
			self.act, self.wait = "", 1.3 + 1.2 * math.random()
		end
	elseif self.still > 0.6 and self.pointAge > 1.2 and self.wait < 50 then -- 50 and up: he waits for someone else to choose
		self.wait -= dt
		if self.wait <= 0 then
			if #self.bag == 0 then
				self.bag = table.clone(BAG)
			end
			play(self, table.remove(self.bag, if #self.bag == #BAG then 1 else math.random(#self.bag)) :: string)
		end
	end
end

local function weights(self: Oyen): { [string]: number }
	local v = math.abs(self.vel)
	local w: { [string]: number } = { idle = 0, run = 0, walk = 0, skid = 0, crouch = 0, duck = 0, squat = 0, air = 0, pant = 0, deep = 0, kneel = 0, ready = 0, dizzy = 0 }
	if self.airborne then
		w.air = 1
	elseif self.squat > 0 or self.landing > 0.05 then
		w.squat = 1
	elseif self.mode == "pant" or self.mode == "deep" or self.mode == "crouch" then
		w[self.mode] = 1
	elseif self.mode == "kneel" or self.mode == "kneelDeep" or self.mode == "rise" then
		w.kneel = 1
	elseif self.mode == "held" or self.mode == "back" or self.mode == "spin" then
		w.idle = 1
	elseif self.mode == "dizzy" then
		w.dizzy = 1
	elseif self.brake > 0 then
		w.skid = 1
	elseif v < 12 then
		w.duck = ease(self.sink)
		w.ready = if self.ready then 1 else 0
		w.idle = 1 - w.duck - w.ready
	else
		w.run = clamp((v - WALK) / (RUN * 0.8 - WALK), 0, 1)
		w.walk = 1 - w.run
	end
	return w
end

local function set(self: Oyen, name: string, value: number)
	local p = self.out[name]
	if p and p.value ~= value then
		p.value = value
	end
end

local function show(self: Oyen, dt: number)
	-- blend the poses
	local sum, total = rest() :: any, 0
	self.sink = approach(self.sink, if down(self, "slide") and math.abs(self.vel) < 12 and not self.airborne then 1 else 0, dt / 0.34)
	local aims = weights(self)
	local rising = aims.crouch == 0 and (self.weight.crouch or 0) > 0.02 and not self.airborne -- up from the slide without a jerk
	for name, target in aims do
		local w = self.weight[name] or 0
		w += (target - w) * (1 - math.exp(-(if name == "air" or name == "squat" then 26 elseif rising then 8 else 15) * dt))
		self.weight[name] = w
		if w > 0.002 then
			total += w
			for k, v in POSES[name](self) :: any do
				sum[k] += v * w
			end
		end
	end
	for k, v in sum do
		sum[k] = v / total
	end
	local p: Pose = sum

	local turned = wrap(self.yaw)
	local f = clamp(turned / SIDE, -1, 1)
	-- he always breathes: chest and head rise and sink over his planted feet, arms go with it
	local heavy = clamp(self.ran / RUN_LIMIT + 0.5 * self.tired, 0, 1)
	self.air += dt * (0.36 + 0.7 * heavy)
	local own = (self.weight.pant or 0) + (self.weight.deep or 0) + (self.weight.kneel or 0) -- these poses breathe by themselves
	local breath = (0.5 + 0.5 * math.cos(math.tau * self.air)) * (1 - math.min(own, 1))
	p.dip += (3.2 + 2 * heavy) * breath
	p.na += 0.045 * (1 - breath) * (1 - math.min(own, 1))
	p.fa -= 0.045 * (1 - breath) * (1 - math.min(own, 1))
	local t = (1 + f) / 2
	local function mirror(near: number, far: number): (number, number)
		return t * near - (1 - t) * far, t * far - (1 - t) * near
	end
	local rx, lx = mirror(p.nx, p.fx)
	local rh, lh = mirror(p.nh, p.fh)
	local rb, lb = mirror(p.nb, p.fb)
	local ra, la = mirror(p.na, p.fa)
	local re, le = mirror(p.ne, p.fe)
	set(self, "legRx", rx)
	set(self, "legLx", lx)
	set(self, "legRy", t * p.ny + (1 - t) * p.fy - p.dip)
	set(self, "legLy", t * p.fy + (1 - t) * p.ny - p.dip)
	set(self, "hipR", rh)
	set(self, "hipL", lh)
	set(self, "kneeR", rb)
	set(self, "kneeL", lb)
	set(self, "bobX", 218.59 + p.side * f)
	-- from the front his arms turn at the shoulder, from the side at the middle of his body
	local side = math.abs(f)
	set(self, "legLine", 3 * side * clamp(math.max(math.abs(rb), math.abs(lb)) / 0.6, 0, 1))
	local loose = math.max(math.abs(ra), math.abs(la), p.wave) * (1 - side)
	set(self, "swingR", ra * side)
	set(self, "swingL", la * side)
	set(self, "starR", ra * (1 - side) + p.wave)
	set(self, "starL", la * (1 - side))
	set(self, "looseR", clamp((loose - 0.15) / 0.2, 0, 1))
	set(self, "looseL", clamp((loose - 0.15) / 0.2, 0, 1))
	-- a hand that folds in over his body waits beside it until the arm has come round to the front, and goes back only once it is out again
	local ball = math.min((self.weight.duck or 0) + (self.weight.crouch or 0), 1)
	local function fold(name: string, inward: number, faces: boolean): number
		local want = faces and inward > FOLD * 0.98 and (side < 0.5 or ball > 0.1)
		self.tuck[name] = approach(self.tuck[name], if want then 1 else 0, dt / TUCK)
		set(self, name, self.tuck[name])
		return math.min(inward, FOLD + 2.2 * ease((self.tuck[name] - 0.45) / 0.55) + 3 * side)
	end
	set(self, "bendR", -fold("tuckR", -re, f > -0.5) + p.waveBend)
	set(self, "bendL", fold("tuckL", le, f < 0.5))
	set(self, "tuckLegs", ball) -- his knees grow up in front of him as he sinks
	set(self, "tail", p.tail * f)
	set(self, "lean", p.lean * f)
	set(self, "bob", RIG + p.dip - p.up)
	set(self, "jump", RIG - self.height)
	set(self, "size", self.size)
	set(self, "atX", self.x - RIG_X * self.size)
	set(self, "atY", self.y - RIG * self.size)
	-- the shadow spreads as he comes down and shrinks as he leaves the ground, in every stride as in a jump
	local stride = (self.weight.run or 0) + 0.5 * (self.weight.walk or 0)
	set(self, "shadow", math.max((1 + 0.16 * stride) * (1 - 0.5 * math.min(p.up / 16, 1)) * (1 - 0.55 * self.height / JUMP_HEIGHT), 0.1))

	-- face: what he is doing, then an idle action, then the cursor
	local spinning = self.mode == "held" or self.mode == "back" or self.mode == "spin"
	local m: Mood = { mouth = "smile", look = 0, pitch = 0, eyesX = 0, eyesY = 0, roll = 0, wink = 0, cross = 0, shut = 0, happy = 0 }
	local fast = math.abs(self.vel) > WALK * 1.6
	if not spinning then
		m.eyesX, m.eyesY = 0.7 * f * (1 - 0.6 * self.tired), 0.7 * self.tired
	end
	if self.mode == "pant" then
		m.mouth, m.shut = if self.breath % 1 < 0.5 then "o_small" else "o", 1
	elseif self.mode == "deep" then
		m.mouth = if self.clock < 1.05 then "o_small" elseif self.clock < 1.4 then "flat" elseif self.clock < 1.8 then "kiss" else "smile"
		m.shut = if self.clock < 1.75 then 1 else 0
	elseif self.mode == "kneel" then
		m.mouth, m.shut = if self.breath % 1 < 0.5 then "o" else "o_big", 1
	elseif self.mode == "kneelDeep" then
		local at = self.clock % DEEP_BREATH
		m.mouth, m.shut = if at < 1.1 then "o_small" elseif at < 1.45 then "flat" elseif at < 1.95 then "kiss" else "smile_small", 1
	elseif self.mode == "rise" then
		m.mouth = if self.clock < 0.8 then "smile_small" elseif self.clock < 1.8 then "flat" else "smile"
	elseif self.mode == "tiring" and self.spent then
		m.mouth = if self.clock % 0.7 < 0.35 then "o" else "worried"
	elseif self.mode == "tiring" then
		m.mouth = if self.tired < 0.3 then "flat" elseif self.clock % 1 < 0.5 then "worried" else "frown"
	elseif self.mode == "joy" then
		m.mouth, m.shut, m.happy = "laugh", if self.hops % 2 == 0 and self.airborne then 1 else 0, 1
	elseif self.ready and self.racing then
		m.mouth = "smile"
	elseif self.mode == "dizzy" then
		local t = self.clock
		if t < DIZZY_TIME - 1.5 then -- his head goes round, and his eyes with it
			m.mouth, m.cross = if t % 1.1 < 0.6 then "chew_open" else "o_small", if t < 1.6 then 1 else 0
			m.roll, m.look, m.pitch = 0.2 * math.sin(t * 5), 0.9 * math.sin(t * 5), 0.8 * math.cos(t * 5)
			m.eyesX, m.eyesY = math.cos(t * 8), math.sin(t * 8)
		elseif t < DIZZY_TIME - 0.7 then -- a quick shake
			m.mouth, m.shut, m.look = "flat", 1, 1.6 * math.sin(t * 24)
		else
			m.mouth = "open"
		end
	elseif self.mode == "spin" then
		m.mouth = if math.abs(self.yawVel) > DIZZY_SPEED then "o_big" else "laugh"
	elseif self.brake > 0 then
		m.mouth = "worried"
	elseif self.airborne then
		m.mouth = "laugh"
	elseif math.abs(self.vel) > RUN * 1.08 and self.mode == "free" then
		m.mouth = "laugh"
	elseif (fast and self.mode ~= "crouch") or spinning then
		m.mouth = "open"
	elseif self.act ~= "" and self.actOn > 0 and self.actClock < ACTS[self.act].time - 0.35 then
		ACTS[self.act].face(m, self.actClock)
	end
	if not spinning and self.mode ~= "dizzy" and m.shut == 0 and self.pointAge < 3 then
		local x, y = clamp((self.pointX - self.x) / 380, -1, 1), clamp((self.pointY - self.y + (350 + self.height) * self.size) / 260, -1, 1)
		if side < 0.3 then
			m.look, m.pitch = x, y
		end
		m.eyesX, m.eyesY = x, y
	end
	local now = self.face
	for k, v in m :: any do
		if type(v) == "number" then
			local rate = if k == "shut" or k == "happy" then 1e9 elseif k == "wink" or k == "cross" then 22 elseif k == "eyesX" or k == "eyesY" then 16 else 9
			(now :: any)[k] += (v - (now :: any)[k]) * (1 - math.exp(-rate * dt))
		end
	end
	set(self, "yaw", turned)
	local headYaw = if spinning then 0 else HEAD * f + LOOK * now.look * (1 - side)
	set(self, "headYaw", headYaw)
	local tip = (p.nod + 0.05 * self.tired * (if self.mode == "tiring" then 1 else 0)) * f + now.roll
	set(self, "nod", 0.5 + (if wrap(turned + headYaw) < 0 then -tip else tip)) -- the rig mirrors a nod while his face points left
	set(self, "pitch", 0.5 + 0.5 * now.pitch)
	set(self, "eyesX", 0.5 + 0.5 * now.eyesX)
	set(self, "eyesY", 0.5 + 0.5 * now.eyesY)
	set(self, "cross", now.cross)
	set(self, "wink", now.wink)
	set(self, "winkOn", if now.wink > 0.02 then 1 else 0)

	-- eyelids close first, then the closed eye takes over, and the other way round
	self.lid = approach(self.lid, if m.shut > 0 then 1 else (if spinning then 0 else 0.8 * self.tired), dt / 0.09)
	set(self, "lids", self.lid)
	set(self, "blink", 1 - math.max(self.lid, now.wink))
	local shut = m.shut > 0 and self.lid > 0.95
	set(self, "shut", if shut then 1 else 0)
	if shut and m.shut > 0 then
		set(self, "sleep", if m.happy > 0 then 0 else 1)
	end

	-- one mouth morphs into the next; a new wish waits until the last morph is done
	if self.mouthMix < 1 then
		self.mouthMix = math.min(self.mouthMix + dt / MORPH, 1)
	end
	if self.mouthMix >= 1 and self.mouthTo ~= m.mouth then
		self.mouthNow, self.mouthTo, self.mouthMix = self.mouthTo, m.mouth, 0
	end
	set(self, "mouth", MOUTH[self.mouthNow])
	set(self, "mouthTo", MOUTH[self.mouthTo])
	set(self, "mouthMix", ease(self.mouthMix))

end

-- ---------------------------------------------------------------- the race

type Bit = { x: number, y: number, vx: number, vy: number, turn: number, spin: number, colour: number, size: number, age: number }
type Game = {
	vm: { [string]: Num }, says: { [string]: Property<string> }, outs: { { [string]: Num } },
	held: { [string]: boolean }, touch: { [number]: string }, pressed: { [string]: number },
	stage: string, nextStage: string, wipe: number, clock: number, now: number, -- field, pick, line, count, race, end
	me: Oyen, racers: { Oyen }, chosen: number, mark: number, markX: number, picked: boolean,
	lastTap: string, lastAt: number, tempo: number,
	winner: number, over: number, view: number, lead: number, order: { number }, cheer: number, beat: number, popAt: number,
	level: number, muted: boolean, tune: string, nextAt: number, playing: { AudioSound }, sources: { [string]: AudioSource }, modeWas: string, breathWas: number,
	photo: number, cast: { Oyen }, pan: number, firsts: { number }, rowAt: { number }, places: { number }, rim: { number }, -- photo: seconds since the first one crossed, or -1
	heard: string, stepAt: number, wasUp: boolean, tape: Path, tapeEdge: Paint, tapeFill: Paint,
	hud: number, low: number, shown: { [string]: number }, bits: { Bit },
	ball: Path, drop: Path, shine: Path, dot: Path, star: Path, starEdge: Path, paper: Path, paint: { [string]: Paint }, colours: { Paint },
}

local newPet: (pet: number, held: { [string]: boolean }, touch: { [number]: string }) -> Oyen

local function put(g: Game, name: string, value: number)
	local p = g.vm[name]
	if p and p.value ~= value then
		p.value = value
	end
end

local function say(g: Game, name: string, words: string)
	local p = g.says[name]
	if p and p.value ~= words then
		p.value = words
	end
end

local function sound(g: Game, name: string, volume: number)
	local source = g.sources[name]
	if source and not g.muted then
		local s = Audio.play(source)
		if s then
			s.volume = volume
		end
	end
end

-- keeps the right tune going. Each round starts exactly when the one before is over, while its last notes still ring
local function music(g: Game)
	local on = if g.nextStage ~= "" and g.nextStage ~= "line" and not (g.stage == "end" and g.nextStage == "end") then "" else g.stage -- it stops when the curtain comes
	local want = if g.muted or on == "" then ""
		elseif on == "field" then "home"
		elseif on == "race" then "race"
		elseif on == "pick" or on == "line" then "menu"
		elseif on == "end" and g.clock > 2.9 then (if g.winner == g.chosen then "won" else "lost") -- after the fanfare
		else ""
	if want ~= g.tune then
		for _, s in g.playing do
			s:stop(math.floor(Audio.sampleRate() * 0.3))
		end
		g.tune, g.playing, g.nextAt = want, {}, Audio.time() + 0.08
	end
	local source = g.sources[want]
	if source and Audio.time() > g.nextAt - 1 then
		if Audio.time() > g.nextAt then
			g.nextAt = Audio.time() + 0.05
		end
		local s = Audio.playAtTime(source, g.nextAt)
		g.nextAt += TUNES[want]
		if s then
			s.volume = if want == "home" then MUSIC * 0.8 else MUSIC
			table.insert(g.playing, s)
			if #g.playing > 2 then
				table.remove(g.playing, 1)
			end
		end
	end
end

-- grows with a little bounce, shrinks quickly; for signs and buttons only
local function popUp(g: Game, name: string, on: boolean, dt: number)
	local t = approach(g.shown[name] or 0, if on then 1 else 0, dt / (if on then 0.38 else 0.16))
	g.shown[name] = t
	local u = t - 1
	put(g, name, if t <= 0 then 0 elseif on then 1 + 2.7 * u * u * u + 1.7 * u * u else t)
end

local function pop(g: Game, x: number, y: number, count: number, wide: number, up: number)
	for _ = 1, count do
		if #g.bits < 260 then
			local a = (math.random() - 0.5) * wide
			local v = up * (0.45 + 0.75 * math.random())
			table.insert(g.bits, {
				x = x, y = y, vx = v * math.sin(a), vy = -v * math.cos(a), turn = math.random() * 6, spin = (math.random() - 0.5) * 14,
				colour = math.random(#g.colours), size = 0.7 + 0.6 * math.random(), age = 0,
			})
		end
	end
end

local function go(g: Game, stage: string)
	if g.nextStage == "" then
		g.nextStage, g.wipe = stage, 0
		sound(g, "whoosh", 0.5)
	end
end

local function enter(g: Game, stage: string)
	g.stage, g.clock, g.bits, g.picked = stage, 0, {}, false
	if stage == "field" then
		local pet = if g.chosen > 0 then g.chosen else g.me.pet
		g.me = newPet(pet, g.held, g.touch)
		return
	end
	local order = { math.max(g.chosen, 1) } -- lane 1 is the player
	for i = 1, #PETS do
		if i ~= order[1] then
			table.insert(order, i)
		end
	end
	g.photo, g.pan = -1, 0
	if stage ~= "end" then
		g.firsts, g.rowAt = {}, { 0, 1, 2 }
		g.order, g.winner, g.over, g.lead, g.tempo, g.lastTap, g.lastAt = order, 0, 0, 0, 0, "", -9
		for i = 1, #PETS do
			g.racers[i] = newPet(i, {}, {})
			g.racers[i].wait = 0.6 + 1.1 * i
			g.racers[i].now = 0.7 * i -- so they do not breathe and bounce in step
			g.racers[i].air = 0.31 * i
		end
	end
	if stage == "pick" then
		g.view = 700
		for i, r in g.racers do
			r.x, r.y, r.size = SPOTS[i], 598, 0.62
		end
	elseif stage == "line" then
		g.view = 0
		for lane, i in order do
			local r = g.racers[i]
			r.racing, r.yaw, r.breaths, r.deeps, r.tire = true, SIDE, RACE_BREATHS, RACE_DEEP, RACE_TIRE
			if lane > 1 then
				local level, skill = LEVELS[g.level], math.random()
				r.cruise = level.cruise[1] + (level.cruise[2] - level.cruise[1]) * skill
				r.burst = level.burst[1] + (level.burst[2] - level.burst[1]) * skill
				r.low, r.lateBy = if math.random() < level.stumble then -1 else 0.12 + 0.25 * math.random() * (4 - g.level) / 3, (0.05 + 0.4 * math.random()) * (5 - g.level) / 4
			end
		end
	elseif stage == "end" then
		g.view += 900
		local spots = { { 640, 624, 0.74 }, { 262, 588, 0.6 }, { 1000, 588, 0.6 } } -- first, second, third
		for place, i in g.places do
			local r, at, time = newPet(i, {}, {}), spots[place], g.racers[i].finish
			g.racers[i] = r
			r.wait, r.finish, r.home, r.x, r.y, r.size = 99, time, at[1], at[1], at[2], at[3]
			if place == 1 then
				r.mode = "joy"
			else
				r.actClock, r.drip = 0, 0.3 * place
			end
		end
		sound(g, if g.winner == g.chosen then "win" else "lose", 0.7)
		sound(g, "pop", 0.6)
		pop(g, 330, 330, 45, 1.5, 620)
		pop(g, 950, 330, 45, 1.5, 620)
		g.popAt = 0.9
	end
end

-- the player's speed: how quickly left and right are tapped in turn. The same side twice counts for half
local function tapped(g: Game, name: string)
	local gap = math.clamp(g.now - g.lastAt, 0.06, 1)
	local quick = (if name == g.lastTap then 0.5 else 1) / gap
	g.tempo = if g.lastTap == "" then 2 else g.tempo + (quick - g.tempo) * 0.4
	g.lastTap, g.lastAt = name, g.now
end

local function speedFor(tempo: number): number
	for i = 2, #TEMPO do
		if tempo <= TEMPO[i][1] then
			local a, b = TEMPO[i - 1], TEMPO[i]
			return a[2] + (b[2] - a[2]) * (tempo - a[1]) / (b[1] - a[1])
		end
	end
	return DASH
end

local function choosePet(g: Game, i: number)
	if not g.picked then
		math.randomseed(math.floor(g.now * 100000) % 1000000007) -- the numbers start the same at every launch; the moment of the tap does not
		g.chosen, g.mark, g.picked, g.clock = i, i, true, 0
		local r = g.racers[i]
		r.squat, r.act, r.actClock, r.actOn = 0.08, "pick", 0, 1
		sound(g, "boing", 0.7)
	end
end

local function arenaPress(g: Game, name: string)
	if g.nextStage ~= "" then
		return
	end
	if g.photo >= 0 then -- everyone looks at the photo
		return
	end
	g.pressed[name] = 0.12
	if g.stage ~= "race" or name == "home" or name == "sound" then
		sound(g, "click", 0.6)
	end
	local level = tonumber(string.match(name, "^level(%d)$")) or if name == "harder" then g.level + 1 elseif name == "easier" then g.level - 1 else nil
	if name == "sound" then
		g.muted = not g.muted
	elseif level then
		if g.stage == "pick" and not g.picked then
			g.level = math.clamp(level, 1, #LEVELS)
		end
	elseif name == "home" then
		go(g, "field")
	elseif g.stage == "pick" and not g.picked then
		if name == "tapL" then
			g.mark = math.max(g.mark - 1, 1)
		elseif name == "tapR" then
			g.mark = math.min(g.mark + 1, #PETS)
		elseif name == "ok" then
			choosePet(g, g.mark)
		end
	elseif g.stage == "line" and (name == "play" or name == "ok") then
		g.stage, g.clock = "count", 0
		for _, r in g.racers do
			r.ready = true
		end
	elseif g.stage == "race" and (name == "tapL" or name == "tapR") then
		tapped(g, name)
		sound(g, if name == "tapL" then "stepL" else "stepR", 0.35)
	elseif g.stage == "end" and g.clock > 1 and (name == "again" or name == "ok") then
		go(g, "pick")
	end
end

-- one of the others: cruises, bursts ahead while he has energy, now and then forgets to save it
local function rival(g: Game, r: Oyen, player: Oyen, dt: number)
	r.change -= dt
	if g.clock < r.lateBy then
		r.goal = 0
	elseif r.fast then
		if r.energy < r.low or r.change <= 0 and r.low > 0 then
			r.fast, r.change = false, 1.6 + 2.4 * math.random()
		end
		r.goal = r.burst
	else
		if r.change <= 0 and r.energy > 0.45 then
			r.fast, r.change = true, 1.8 + 2.2 * math.random()
		end
		r.goal = r.cruise
	end
	local ahead = r.cam - player.cam -- far in front he takes it a bit easier, far behind he tries a bit harder
	r.goal *= if ahead > 450 then LEVELS[g.level].wait elseif ahead < -900 then 1.06 else 1
end

-- what you hear of your own pet
local function hear(g: Game, me: Oyen)
	if me.mode ~= g.modeWas then
		local name = ({ tiring = "tired", rise = "fresh", deep = "fresh", spin = "spin", dizzy = "dizzy", crouch = "skid" } :: { [string]: string })[me.mode]
		if name then
			sound(g, name, 0.55)
		end
		g.modeWas = me.mode
	end
	local huffing = me.mode == "kneel" or me.mode == "pant"
	if huffing and me.breath % 1 >= 0.48 and g.breathWas % 1 < 0.48 then
		sound(g, "huff", if me.mode == "kneel" then 0.5 else 0.35)
	end
	g.breathWas = me.breath
	if me.airborne ~= g.wasUp then
		sound(g, if me.airborne then "hop" else "land", 0.5)
		g.wasUp = me.airborne
	end
	if g.stage ~= "field" then -- in the race the taps are the steps
		return
	end
	if me.act == "giggle" and me.act ~= g.heard then
		sound(g, "giggle", 0.55)
	elseif me.brake > 0 and g.heard ~= "brake" then
		sound(g, "skid", 0.35)
	end
	g.heard = if me.brake > 0 then "brake" else me.act
	local foot = math.floor(me.phase)
	if foot ~= g.stepAt and math.abs(me.vel) > 30 and not me.airborne and me.mode ~= "crouch" then
		sound(g, "pat", if math.abs(me.vel) > WALK * 1.5 then 0.4 else 0.25)
	end
	g.stepAt = foot
end

local function clockText(t: number, digits: number): string
	return string.format(if digits == 1 then "%.1f" else "%.2f", t)
end

-- the last ones do not have to be waited for: the others run on out of sight, the player's time comes from his pace so far
local function settle(g: Game)
	local player = g.racers[g.order[1]]
	if not player.done then
		player.finish = g.clock + (LENGTH - player.cam) / math.clamp(player.cam / math.max(g.clock, 1), 60, DASH)
	end
	for lane = 2, #g.order do
		local r, clock = g.racers[g.order[lane]], g.clock
		while not r.done and clock < 600 do
			clock += 1 / 30
			rival(g, r, player, 1 / 30)
			think(r, 1 / 30)
			if r.cam >= LENGTH then
				r.done, r.finish = true, clock
			end
		end
	end
	local places = { 1, 2, 3 }
	table.sort(places, function(a: number, b: number): boolean
		return g.racers[a].finish < g.racers[b].finish
	end)
	g.places, g.winner = places, places[1]
end

-- the two pictures that are not the race itself get pets of their own, in poses of their own
local function castFor(g: Game, picture: number)
	g.cast = {}
	local place = 0
	for i = 1, #PETS do
		local r = newPet(i, {}, {})
		local first = i == g.winner
		if not first then
			place += 1
		end
		r.now, r.phase, r.vel, r.weight = 0.9 * i, 0.2 + 0.7 * i, RUN * 1.2, { run = 1 }
		if picture == 2 then
			r.yaw, r.x, r.y, r.size = 0.24, 650, 628, 0.94
			if not first then
				r.x, r.y, r.size = if place == 1 then 408 else 300, if place == 1 then 566 else 616, if place == 1 then 0.46 else 0.56
			end
		else
			r.yaw, r.x, r.y, r.size = 0, 640, 634, 0.66
			if first then
				r.airborne, r.weight = true, { air = 1 }
			else
				r.x, r.y, r.size, r.yaw = if place == 1 then 446 else 834, 556, 0.42, if place == 1 then 0.05 else -0.05
			end
		end
		g.cast[i] = r
	end
end

-- the moment of the finish: a frame closes in on the race in slow motion, then two more pictures, each behind a blink of the shutter
local function photo(g: Game, dt: number)
	local before, at = g.photo, g.photo + dt
	g.photo = at
	local function passed(t: number): boolean
		return before < t and at >= t
	end
	if passed(PHOTO.close * 0.6) then
		sound(g, "shutter", 0.9)
	end
	for i, t in { PHOTO.front, PHOTO.face, PHOTO.open } do
		if passed(t - BLINK) then
			sound(g, "shutter", 0.9)
		end
		if passed(t) and i < 3 then
			castFor(g, i + 1)
			pop(g, 640, 420, 26, 6.3, 420)
			sound(g, if i == 1 then "pop" else "cheer", 0.6)
		end
	end
	if at >= PHOTO.finish then
		g.photo = -1
		return
	end
	for i, r in g.cast do
		local first = i == g.winner
		r.now += dt * 0.35
		r.phase += dt * (if first then 0.62 else 0.8)
		if at >= PHOTO.face and first then -- one long leap towards us
			local u = clamp((at - PHOTO.face) / (PHOTO.open - PHOTO.face), 0, 1)
			r.height, r.rise = 58 * math.sin(math.pi * (0.12 + 0.76 * u)), 500 * math.cos(math.pi * u)
			r.size = 0.66 + 0.09 * u
		elseif at < PHOTO.face then
			r.x += dt * (if first then 34 else 22)
		end
	end
end

local function race(g: Game, real: number)
	local player, dt = g.racers[g.order[1]], real
	if g.photo >= 0 then -- the race itself all but stands still
		dt = if g.photo < PHOTO.front then real * SLOW else 0
		g.clock -= real - dt
		g.lastAt += real - dt
		photo(g, real)
	end
	local want_ = 0
	if g.photo >= 0 and g.photo < PHOTO.open then
		local lane = table.find(g.order, g.winner) or 1
		want_ = 300 + g.lead + LANES[lane][1] + (g.racers[g.winner].cam - player.cam) * GROUND - 660
	end
	g.pan += (want_ - g.pan) * (1 - math.exp(-9 * real))
	if g.stage == "count" then
		for _, at in { 0.05, 0.9, 1.75 } do
			if g.clock >= at and g.clock - dt < at then
				sound(g, "beep", 0.7)
			end
		end
		if g.clock >= 2.7 then
			sound(g, "go", 0.8)
			sound(g, "cheer", 0.55)
			g.stage, g.clock, g.tempo, g.lastTap, g.lastAt, g.cheer = "race", 0, 0, "", g.now, 2
			for _, r in g.racers do
				r.ready = false
			end
			pop(g, 60, 420, 26, 1.2, 640)
			pop(g, 1220, 420, 26, 1.2, 640)
		end
	elseif g.stage == "race" then
		local quiet = g.now - g.lastAt
		local tempo = if quiet > 0.3 then math.min(g.tempo, 1.2 / quiet) else g.tempo
		g.tempo = if quiet > 1.4 then 0 else tempo
		player.goal = speedFor(g.tempo)
		for lane, i in g.order do
			local r = g.racers[i]
			if lane > 1 then
				rival(g, r, player, dt)
			end
			local far = r.cam / LENGTH * QUARTERS
			if not r.done and far >= r.mark + 1 then -- a mark: his time there, worked out to the moment he passed it
				r.mark += 1
				local time = g.clock - (r.cam - r.mark * LENGTH / QUARTERS) / math.max(math.abs(r.vel), 1)
				r.splits[r.mark] = time
				g.firsts[r.mark] = math.min(g.firsts[r.mark] or time, time)
				if r.mark == QUARTERS then
					r.done, r.tired, r.finish = true, 0, time
				elseif lane == 1 then
					sound(g, "pop", 0.3)
				end
			end
			if r.done then
				r.goal = 0
			end
		end
		if g.winner == 0 then
			for i, r in g.racers do
				if r.done and (g.winner == 0 or r.finish < g.racers[g.winner].finish) then
					g.winner = i
				end
			end
			if g.winner > 0 then
				local r = g.racers[g.winner]
				g.cheer, g.photo, g.cast = 3, 0, {}
				sound(g, "bell", 0.6)
				sound(g, "cheer", 0.8)
				pop(g, r.x + 40, r.y - 60, 40, 1.8, 660)
			end
		end
		local others = g.racers[g.order[2]].done and g.racers[g.order[3]].done
		if player.done or others then -- nobody has to wait long for the last one
			g.over += dt
		end
		if g.over > (if player.done then 1.9 else 4) and g.nextStage == "" then
			go(g, "end")
		end
	end
	for _, r in g.racers do
		think(r, dt)
		idle(r, dt)
	end
	hear(g, player)
	-- the view keeps the player in sight, and gives him room when the others are ahead
	local best = math.max(g.racers[1].cam, g.racers[2].cam, g.racers[3].cam) - player.cam
	local back = math.min(g.racers[1].cam, g.racers[2].cam, g.racers[3].cam) - player.cam
	local want = clamp(120 - 0.3 * best - 0.3 * (if best > 60 then 0 else back), -40, 260) * ease(g.clock / 2) * (if g.stage == "race" then 1 else 0)
	g.lead += (want - g.lead) * (1 - math.exp(-2.2 * dt))
	g.view = player.cam + g.pan / GROUND
	for lane, i in g.order do
		local r, at = g.racers[i], LANES[lane]
		r.x, r.y, r.size = 300 + g.lead + at[1] + (r.cam - g.view) * GROUND, at[2], at[3]
	end
end

local function finale(g: Game, dt: number)
	g.popAt -= dt
	if g.popAt <= 0 then
		g.popAt = 1.5
		local x = 640 + 360 * (math.random() - 0.5)
		pop(g, x, 210, 22, 6.3, 260)
		sound(g, "pop", 0.25)
	end
	for i, r in g.racers do
		if i ~= g.winner then
			if r.act == "" and g.clock > 0.35 * r.home / 1000 then
				play(r, "next")
			end
			r.drip -= dt
			if r.drip <= 0 then
				r.drip = 0.36
				sweat(r, if math.random() < 0.5 then -1 else 1)
				r.puffs[#r.puffs].size *= 2
			end
		end
		think(r, dt)
		idle(r, dt)
		r.x = r.home + r.hopX
	end
end

local function step(g: Game, dt: number)
	g.now += dt
	g.clock += dt
	if g.nextStage ~= "" then
		local before = g.wipe
		g.wipe += dt / 1.25
		if before < 0.5 and g.wipe >= 0.5 then
			if g.nextStage == "end" then
				settle(g)
			end
			enter(g, g.nextStage)
		end
		if g.wipe >= 1 then
			g.nextStage, g.wipe = "", 0
		end
	end
	if g.stage == "field" then
		think(g.me, dt)
		idle(g.me, dt)
		hear(g, g.me)
	elseif g.stage == "pick" then
		for _, r in g.racers do
			think(r, dt)
			idle(r, dt)
		end
		if g.picked and g.clock > 1.15 then
			go(g, "line")
		end
	elseif g.stage == "end" then
		finale(g, dt)
	else
		race(g, dt)
	end
	for i = #g.bits, 1, -1 do -- confetti: shot up, then it flutters down
		local b = g.bits[i]
		b.age += dt
		b.vx -= b.vx * 1.6 * dt
		b.vy += (620 - b.vy * 2.9) * dt
		b.x += (b.vx + 26 * math.sin(b.age * 5 + b.turn)) * dt
		b.y += b.vy * dt
		b.turn += b.spin * dt * 0.5
		if b.y > 760 then
			table.remove(g.bits, i)
		end
	end
	-- the crowd: always moving, wild at the start and at the finish
	g.cheer = math.max(g.cheer - 0.7 * dt, 0)
	g.beat += dt * (3.1 + 1.6 * math.min(g.cheer, 1.5) + (if g.stage == "race" or g.stage == "end" then 1.6 else 0))
	for name, t in g.pressed do
		g.pressed[name] = math.max(t - dt, 0)
	end
end

local function isDown(g: Game, name: string): boolean
	if g.held[name] or (g.pressed[name] or 0) > 0 then
		return true
	end
	for _, held in g.touch do
		if held == name then
			return true
		end
	end
	return false
end

local function showGame(g: Game, dt: number)
	local arena = g.stage ~= "field"
	put(g, "place", if arena then 1 else 0)
	put(g, "curtain", if g.nextStage == "" then -3000 else 640 + 3400 * (if g.wipe < 0.5 then -((1 - g.wipe * 2) ^ 1.6) else (g.wipe * 2 - 1) ^ 1.6))
	for i, name in PETS do
		put(g, "shown_" .. name, if arena or i == g.me.pet then 1 else 0)
		put(g, "lead_" .. name, if g.stage == "end" and i == g.winner or arena and g.stage ~= "end" and i == g.order[1] then 1 else 0)
	end
	put(g, "soundOn", if g.muted then 0 else 1)
	put(g, "soundOff", if g.muted then 1 else 0)
	if not arena then
		local me = g.me
		for _, name in PETS do
			put(g, "rimOn_" .. name, 0)
		end
		me.out = g.outs[me.pet]
		show(me, dt)
		for name, strip in STRIP :: { [string]: number } do
			put(g, name, -((me.cam * (PACE :: { [string]: number })[name]) % strip))
		end
		for name in BUTTONS do
			put(g, name, if isDown(g, name) then 8 else 0)
		end
		local running = me.runMode or me.sprint
		put(g, "isRun", if running then 1 else 0)
		put(g, "isWalk", if running then 0 else 1)
		for i, name in PETS do
			put(g, "next" .. name, if i == me.pet % #PETS + 1 then 1 else 0)
		end
		return
	end

	local pets = if g.photo >= PHOTO.front and g.photo < PHOTO.open and #g.cast > 0 then g.cast else g.racers
	for i, r in pets do
		r.out = g.outs[i]
		show(r, if g.photo >= 0 and pets == g.racers then dt * SLOW else dt)
	end
	local far = g.view * GROUND
	for name, strip in ARENA_STRIP :: { [string]: number } do
		put(g, name, -((far * (ARENA_PACE :: { [string]: number })[name]) % strip))
	end
	put(g, "ridge", -((far * 0.05) % STRIP.ridge))
	local stage = g.stage
	local running = stage == "race" or stage == "count"
	local lines = stage ~= "pick" and stage ~= "end"
	put(g, "startX", if lines and far < 2500 then 300 + g.lead + 62 - far else -3000)
	put(g, "finishX", if lines and LENGTH * GROUND - far < 2500 then 300 + g.lead + LENGTH * GROUND - far else 3000)

	for k = 0, 3 do
		local t = g.beat + k * 1.7
		local wild = 0.55 + 0.45 * math.min(g.cheer, 1.5)
		put(g, "cheer" .. k, -math.abs(math.sin(t)) * 22 * wild)
		put(g, "wave" .. k, 0.5 * math.sin(t * 2 + k) * wild)
	end

	-- the photo
	local at = g.photo
	local open = if at < 0 then 0 elseif at < PHOTO.close then ease(at / PHOTO.close) else 1 - ease((at - PHOTO.open - 0.17) / (PHOTO.finish - PHOTO.open - 0.17)) -- once the shutter is open again
	local bump = if at > PHOTO.close and at < PHOTO.open then 0.05 * math.exp(-7 * (at - PHOTO.close)) * math.sin(22 * (at - PHOTO.close)) else 0
	put(g, "frame", if at < 0 or open <= 0 then 0 else 1 + 1.75 * (1 - open) + bump)
	local shut, away = 0, if at < PHOTO.close or at > PHOTO.open + 0.16 then 900 else 0
	for _, t in { PHOTO.front, PHOTO.face, PHOTO.open } do
		if at >= 0 then
			shut = math.max(shut, 1 - clamp((math.abs(at - t) - 0.03) / BLINK, 0, 1))
		end
	end
	put(g, "bladeT", HOLE[2] - HOLE[3] / 4 - (HOLE[3] / 2 + 16) * (1 - ease(shut)) - away)
	put(g, "bladeB", HOLE[2] + HOLE[3] / 4 + (HOLE[3] / 2 + 16) * (1 - ease(shut)) + away)
	put(g, "view2", if at >= PHOTO.front and at < PHOTO.face then 1 else 0)
	put(g, "view3", if at >= PHOTO.face and at < PHOTO.open then 1 else 0)
	popUp(g, "photoUi", at > PHOTO.close and at < PHOTO.open, dt)
	popUp(g, "photoTime", at > PHOTO.close + 0.35 and at < PHOTO.open, dt)

	-- the times
	put(g, "boardX", 300 * (1 - ease(g.hud)))
	local ranks = { 1, 2, 3 }
	local function far_(i: number): number
		local r = g.racers[i]
		return if r.done then 1e6 - r.finish else r.cam - 0.001 * (table.find(g.order, i) or 0)
	end
	table.sort(ranks, function(a: number, b: number): boolean
		return far_(a) > far_(b)
	end)
	for row, i in ranks do
		local r, name = g.racers[i], PETS[i]
		if running then
			g.rowAt[i] += (row - 1 - g.rowAt[i]) * (1 - math.exp(-9 * dt))
			put(g, "row" .. name, 48 * (g.rowAt[i] - 1))
			if i == g.order[1] then
				put(g, "rowMe", 48 * (g.rowAt[i] - 1))
			end
			say(g, "time" .. name, if r.done then clockText(r.finish, 2) else clockText(if stage == "race" then g.clock else 0, 1))
			local behind = if r.mark > 0 then r.splits[r.mark] - g.firsts[r.mark] else -1
			say(g, "gap" .. name, if behind < 0 then "" elseif behind < 0.005 then "1st" else "+" .. clockText(behind, if behind < 9.95 then 2 else 1))
		end
		put(g, "won" .. name, if i == g.winner then 1 else 0)
	end
	if g.winner > 0 and stage == "race" then
		say(g, "finish1", clockText(g.racers[g.winner].finish, 2))
	end
	for place = 1, 3 do
		if stage == "end" then
			say(g, "finish" .. place, clockText(g.racers[g.places[place]].finish, 2))
		end
		popUp(g, "slot" .. place, stage == "end" and g.clock > 0.5 + 0.3 * place, dt)
	end

	-- the one that is marked: a white rim, and light that climbs out of his disc
	for i, name in PETS do
		local on = stage == "pick" and i == g.mark
		g.rim[i] = approach(g.rim[i], if on then 1 else 0, dt / (if on then 0.22 else 0.12))
		local wide = ease(g.rim[i]) * (1 + (if on then 0.1 * math.sin(g.now * 6) else 0))
		put(g, "rimOn_" .. name, if g.rim[i] > 0 then 1 else 0)
		put(g, "rim_" .. name, RIM * wide)
		put(g, "rimTail_" .. name, RIM * wide + TAIL_LINE[i])
	end
	popUp(g, "glow", stage == "pick", dt)
	for k = 0, 2 do
		put(g, "glow" .. k, 0.8 + 0.24 * math.sin(g.now * 3.4 + 2.1 * k))
		local u = (g.now * 0.55 + k / 3) % 1
		put(g, "hoopY" .. k, -330 * u)
		put(g, "hoop" .. k, math.min(u / 0.12, 1) * (1 - u) ^ 0.8)
	end

	popUp(g, "pickUi", stage == "pick", dt)
	popUp(g, "pickFloor", stage == "pick", dt)
	popUp(g, "playUi", stage == "line" and g.nextStage == "", dt)
	if stage == "line" and g.shown.playUi == 1 then
		put(g, "playUi", 1 + 0.045 * math.sin(g.now * 5) + (if isDown(g, "play") then -0.06 else 0))
	end
	for n, at in { count3 = 0.05, count2 = 0.9, count1 = 1.75 } :: { [string]: number } do
		popUp(g, n, stage == "count" and g.clock >= at and g.clock < at + 0.7, dt)
	end
	popUp(g, "countGo", stage == "race" and g.clock < 0.95, dt)
	popUp(g, "endUi", stage == "end" and g.clock > 1, dt)
	popUp(g, "titleYou", stage == "end" and g.winner == g.chosen and g.clock > 0.45, dt)
	for i, name in TITLES do
		popUp(g, name, stage == "end" and g.winner == i and i ~= g.chosen and g.clock > 0.45, dt)
	end
	local step_ = clamp((SPOTS[g.mark] - g.markX) * (1 - math.exp(-14 * dt)), -900, 900)
	g.markX += step_
	put(g, "markX", g.markX)
	put(g, "markY", 262 + 8 * math.sin(g.now * 6))
	popUp(g, "mark", stage == "pick" and not g.picked, dt)

	-- where everyone is, and the energy left
	g.hud = approach(g.hud, if running and g.photo < 0 then 1 else 0, dt / 0.4)
	g.low = approach(g.low, if (running or stage == "line") and g.photo < 0 then 1 else 0, dt / 0.4)
	put(g, "hudY", -140 * (1 - ease(g.hud)))
	put(g, "lowY", 190 * (1 - ease(g.low)))
	for i, name in PETS do
		put(g, "me" .. name, if i == g.order[1] then 1 else 0)
		put(g, "head" .. name, 330 + 620 * clamp(g.racers[i].cam / LENGTH, 0, 1))
	end
	local player = g.racers[g.order[1]]
	put(g, "headMe", 330 + 620 * clamp(player.cam / LENGTH, 0, 1))
	local gap = -500 * (1 - player.energy)
	local e = player.energy
	put(g, "energy", if e > 0.5 then gap else -520)
	put(g, "energyMid", if e > 0.22 then gap else -520)
	put(g, "energyLow", gap)
	for name in ARENA :: { [string]: { number } } do
		put(g, name, if isDown(g, name) and not (name == "again" and stage ~= "end") then 8 else 0)
	end
	for i = 1, #LEVELS do
		popUp(g, "ring" .. i, i == g.level, dt)
		put(g, "level" .. i, if isDown(g, "level" .. i) then 5 else 0)
	end
	local beat = g.now * 2.6 % 2
	put(g, "tipL", if beat < 0.5 then 5 else 0)
	put(g, "tipR", if beat >= 1 and beat < 1.5 then 5 else 0)
end
-- ---------------------------------------------------------------- hooks

local SHARED = {
	"place", "curtain", "front", "middle", "back", "ridge", "goLeft", "goRight", "pace", "slide", "hop", "swap", "toRace", "isRun", "isWalk", "nextOyen", "nextMomo", "nextTobi",
	"shown_Oyen", "shown_Momo", "shown_Tobi", "lead_Oyen", "lead_Momo", "lead_Tobi",
	"track", "crowd", "tents", "verge", "startX", "finishX", "cheer0", "cheer1", "cheer2", "cheer3", "wave0", "wave1", "wave2", "wave3",
	"pickUi", "pickFloor", "playUi", "count3", "count2", "count1", "countGo", "endUi", "titleYou", "titleOyen", "titleMomo", "titleTobi", "markX", "markY", "mark",
	"hudY", "lowY", "headOyen", "headMomo", "headTobi", "headMe", "meOyen", "meMomo", "meTobi", "energy", "energyMid", "energyLow", "home", "tapL", "tapR", "again", "tipL", "tipR",
	"sound", "soundOn", "soundOff", "level1", "level2", "level3", "level4", "ring1", "ring2", "ring3", "ring4",
	"frame", "bladeT", "bladeB", "view2", "view3", "photoUi", "photoTime", "wonOyen", "wonMomo", "wonTobi", "boardX", "rowOyen", "rowMomo", "rowTobi", "rowMe", "slot1", "slot2", "slot3",
	"glow", "glow0", "glow1", "glow2", "hoop0", "hoop1", "hoop2", "hoopY0", "hoopY1", "hoopY2", "rimOn_Oyen", "rimOn_Momo", "rimOn_Tobi", "rim_Oyen", "rim_Momo", "rim_Tobi", "rimTail_Oyen", "rimTail_Momo",
}
local WORDS = { "timeOyen", "timeMomo", "timeTobi", "gapOyen", "gapMomo", "gapTobi", "finish1", "finish2", "finish3" }
local SOUNDS = { "menu", "race", "click", "whoosh", "boing", "beep", "go", "cheer", "stepL", "stepR", "tired", "huff", "fresh", "bell", "win", "lose", "pop",
	"home", "won", "lost", "hop", "land", "skid", "spin", "dizzy", "giggle", "pat", "shutter" } -- same names as in sounds.py
local OWN = { -- every pet has these for himself
	"yaw", "headYaw", "legRx", "legRy", "hipR", "legLx", "legLy", "hipL", "kneeR", "kneeL", "bobX", "legLine", "swingR", "swingL", "bendR", "bendL", "tail", "bob", "jump", "lean",
	"shadow", "mouth", "mouthTo", "mouthMix", "starR", "starL", "looseR", "looseL", "tuckLegs", "tuckR", "tuckL", "pitch", "cross", "wink", "winkOn", "sleep", "nod", "eyesX", "eyesY", "lids", "shut",
	"atX", "atY", "size",
}

function init(self: Game, context: Context): boolean
	local vm = context:viewModel()
	if vm == nil then
		return true
	end
	for _, name in SOUNDS do
		local source = context:audio(name)
		if source then
			self.sources[name] = source
		else
			print("missing sound: " .. name)
		end
	end
	local function fetch(name: string, into: { [string]: Num }, as: string)
		local p = vm:getNumber(name)
		if p then
			into[as] = p
		else
			print("missing value: " .. name)
		end
	end
	for _, name in SHARED do
		fetch(name, self.vm, name)
	end
	for _, name in WORDS do
		local p = vm:getString(name)
		if p then
			self.says[name] = p
		else
			print("missing words: " .. name)
		end
	end
	for i, pet in PETS do
		local out: { [string]: Num } = {}
		for _, name in OWN do
			fetch(name .. "_" .. pet, out, name)
		end
		if i > 1 then -- Oyen has goggles instead of eyelids that blink
			fetch("blink_" .. pet, out, "blink")
		end
		self.outs[i] = out
	end
	return true
end

local function fadeless(pet: Oyen, seconds: number) -- smoke and drops grow and shrink, then they are gone
	for i = #pet.puffs, 1, -1 do
		local q = pet.puffs[i]
		q.age += seconds
		if q.age >= q.life then
			table.remove(pet.puffs, i)
		end
	end
end

function advance(self: Game, seconds: number): boolean
	local left = math.min(seconds, 0.1)
	while left > 0 do -- small steps, so a slow frame cannot throw him about
		local dt = math.min(left, 1 / 60)
		step(self, dt)
		left -= dt
	end
	music(self)
	if seconds > 0 then
		showGame(self, seconds)
		if self.stage == "field" then
			fadeless(self.me, seconds)
		else
			for _, r in self.racers do
				fadeless(r, seconds)
			end
		end
	end
	return true
end

local function drawPuffs(g: Game, pet: Oyen, renderer: Renderer)
	renderer:save()
	renderer:transform(Mat2D.withTranslation(pet.x - CENTRE * pet.size, pet.y - FEET * pet.size))
	renderer:transform(Mat2D.withScale(pet.size, pet.size))
	for _, q in pet.puffs do
		local t = q.age / q.life
		local out = 1 - (1 - t) ^ 3
		local size = q.size * (if t < 0.45 then 1 - (1 - t / 0.45) ^ 2 else 1 - ease((t - 0.45) / 0.55)) -- grows from nothing, shrinks to nothing
		local x, y = q.x + q.dx * out, q.y + q.dy * out
		if q.kind == "dust" then
			x -= pet.cam
		elseif q.kind == "sweat" then
			x, y = q.x + q.dx * t, q.y - 150 * t + 250 * t * t
		end
		renderer:save()
		renderer:transform(Mat2D.withTranslation(x, y))
		renderer:transform(Mat2D.withRotation(if q.kind == "sweat" then (if q.dx > 0 then -0.5 else 0.5) else q.spin * out))
		renderer:transform(Mat2D.withScale(size, size))
		if q.kind == "sweat" then
			renderer:drawPath(g.drop, g.paint.sweat)
			renderer:drawPath(g.shine, g.paint.shine)
		else
			renderer:transform(Mat2D.withTranslation(-3, 6))
			renderer:drawPath(g.ball, g.paint[q.kind .. "Shade"])
			renderer:transform(Mat2D.withTranslation(3, -6))
			renderer:drawPath(g.ball, g.paint[q.kind])
		end
		renderer:restore()
	end
	renderer:restore()
end

local function drawBits(self: Game, renderer: Renderer)
	for _, b in self.bits do
		renderer:save()
		renderer:transform(Mat2D.withTranslation(b.x, b.y))
		renderer:transform(Mat2D.withRotation(b.turn))
		renderer:transform(Mat2D.withScale(b.size, b.size * math.cos(b.age * 7 + b.turn)))
		renderer:drawPath(if b.colour % 3 == 0 then self.dot else self.paper, self.colours[b.colour])
		renderer:restore()
	end
end

local function oneStar(g: Game, renderer: Renderer, x: number, y: number, size: number, turn: number)
	renderer:save()
	renderer:transform(Mat2D.withTranslation(x, y))
	renderer:transform(Mat2D.withRotation(turn))
	renderer:transform(Mat2D.withScale(size, size))
	renderer:drawPath(g.starEdge, g.paint.starEdge)
	renderer:drawPath(g.star, g.paint.star)
	renderer:restore()
end

-- little stars: up through the light round the pet that is marked, or bursting out from behind the winner
local function sparkle(g: Game, renderer: Renderer)
	if g.stage == "pick" then
		for k = 0, 6 do
			local u = (g.now * (0.42 + 0.05 * (k % 3)) + k * 0.37) % 1
			local side = if k % 2 == 0 then -1 else 1
			local size = 0.5 * math.sin(math.pi * u) * (0.7 + 0.2 * (k % 3)) * math.min(g.shown.glow or 0, 1)
			oneStar(g, renderer, g.markX + side * (70 + 16 * (k % 3) + 10 * math.sin(g.now * 2 + k)), 585 - 330 * u, size, 0.4 * math.sin(g.now * 3 + k))
		end
		return
	end
	local t = g.photo - (if g.photo >= PHOTO.face then PHOTO.face else PHOTO.front)
	local r = g.cast[g.winner]
	for k = 0, 9 do
		local a = k * math.tau / 10 + 0.3
		local out = 1 - math.exp(-3.2 * t)
		local size = 0.95 * ease(t / 0.25) * (0.75 + 0.25 * (k % 2)) * (1 + 0.14 * math.sin(t * 7 + k))
		oneStar(g, renderer, r.x + (190 + 95 * out) * math.cos(a), r.y - 235 * r.size - 20 + (130 + 60 * out) * math.sin(a), size, 0.5 * math.sin(t * 3 + k))
	end
end

-- the ribbon at the finish: across the winner's chest, both ends flying
local function drawTape(g: Game, r: Oyen, renderer: Renderer)
	local front = clamp(1 - math.abs(r.yaw) / SIDE, 0, 1)
	local t, s = g.photo, r.size
	local grow = ease((t + 0.1) / 0.25)
	local x, y = r.x + 26 * (1 - front) * s, r.y - (150 - 32 * front + r.height) * s
	g.tape:reset()
	for i = -14, 14 do
		local u = i / 14
		local w = math.abs(u)
		local flutter = 15 * w * math.sin(9 * w - t * 5 + (if u < 0 then 0.8 else 0))
		-- seen from the front the ends fly out to both sides, from the side they both trail behind him
		local px = x + s * grow * (front * 205 * u + (1 - front) * (52 * math.cos(u * 1.2) - 40 - 230 * math.max(w - 0.25, 0)))
		local py = y + s * (front * -46 * w * w + (1 - front) * (34 * u - 20 * w) + flutter + 9 * (1 - w) * front)
		if i == -14 then
			g.tape:moveTo(Vector.xy(px, py))
		else
			g.tape:lineTo(Vector.xy(px, py))
		end
	end
	g.tapeEdge.thickness, g.tapeFill.thickness = 27 * s, 17 * s
	renderer:drawPath(g.tape, g.tapeEdge)
	renderer:drawPath(g.tape, g.tapeFill)
end

function draw(self: Game, renderer: Renderer)
	if self.stage == "field" then
		local me = self.me
		drawPuffs(self, me, renderer)
		if me.mode == "dizzy" then -- stars go round his head; those at the back are smaller
			local grow = ease(me.clock / 0.35) * (1 - ease((me.clock - DIZZY_TIME + 1.3) / 0.4))
			local x, y = me.x + 16 * math.sin(me.clock * 5), FEET - 432
			for pass = 0, 1 do
				for i = 0, 5 do
					local a = me.clock * 4.2 + i * math.tau / 6
					if (math.sin(a) > 0) == (pass == 1) then
						local s = grow * (0.82 + 0.3 * math.sin(a))
						renderer:save()
						renderer:transform(Mat2D.withTranslation(x + 142 * math.cos(a), y + 27 * math.sin(a)))
						renderer:transform(Mat2D.withRotation(a * 0.7))
						renderer:transform(Mat2D.withScale(s, s))
						renderer:drawPath(self.starEdge, self.paint.starEdge)
						renderer:drawPath(self.star, self.paint.star)
						renderer:restore()
					end
				end
			end
		end
		return
	end
	local at = self.photo
	if at >= PHOTO.front and at < PHOTO.open then
		if #self.cast > 0 then
			drawTape(self, self.cast[self.winner], renderer)
			sparkle(self, renderer)
		end
		drawBits(self, renderer)
		return
	end
	if at >= 0 and at < PHOTO.front then
		drawTape(self, self.racers[self.winner], renderer)
	elseif self.stage == "pick" then
		sparkle(self, renderer)
	end
	for lane = #self.order, 1, -1 do
		drawPuffs(self, self.racers[self.order[lane]], renderer)
	end
	if self.stage == "end" and self.winner > 0 then -- champion stars, dancing round him in a ring
		local r = self.racers[self.winner]
		local grow = ease((self.clock - 0.3) / 0.6)
		for i = 0, 8 do
			local a = self.clock * 0.9 + i * math.tau / 9
			local s = grow * (if i % 3 == 0 then 1.25 else 0.85) * (1 + 0.16 * math.sin(self.clock * 6 + i * 2))
			renderer:save()
			renderer:transform(Mat2D.withTranslation(r.x + 208 * math.cos(a), r.y - 178 - 0.45 * r.height * r.size + 178 * math.sin(a)))
			renderer:transform(Mat2D.withRotation(0.35 * math.sin(self.clock * 4 + i)))
			renderer:transform(Mat2D.withScale(s, s))
			renderer:drawPath(self.starEdge, self.paint.starEdge)
			renderer:drawPath(self.star, self.paint.star)
			renderer:restore()
		end
	end
	drawBits(self, renderer)
end

-- ---------------------------------------------------------------- input

local function hit(list: { [string]: { number } }, p: Vector, g: Game?): string?
	for name, at in list do
		local wide = if name == "play" then 150 else 58
		if ((p.x - at[1]) * 58 / wide) ^ 2 + (p.y - at[2]) ^ 2 < 58 * 58 then
			if g == nil or name == "home" or name == "sound" or name == "play" and g.stage == "line" or name == "again" and g.stage == "end" or (name == "tapL" or name == "tapR") and (g.stage == "race" or g.stage == "count") then
				return name
			end
		end
	end
	return nil
end

local function fieldPress(g: Game, name: string)
	if name == "sound" then
		g.muted = not g.muted
	end
	sound(g, "click", if name == "goLeft" or name == "goRight" then 0.3 else 0.5)
	if name == "toRace" then
		go(g, "pick")
	elseif name ~= "sound" then
		if name == "swap" and not g.me.leaving and g.me.mode ~= "held" then
			sound(g, "boing", 0.6)
		end
		press(g.me, name)
	end
end

function pointerDown(self: Game, event: PointerEvent)
	local p, me = event.position, self.me
	if self.nextStage ~= "" or self.photo >= 0 then
		event:hit()
		return
	end
	if self.stage ~= "field" then
		local name = hit(ARENA, p, self)
		if name then
			self.touch[event.id] = name
			arenaPress(self, name)
		elseif self.stage == "pick" then
			for i, at in LEVEL_AT do
				if math.abs(p.x - at[1]) < at[2] + 6 and math.abs(p.y - LEVEL_Y) < 34 then
					self.touch[event.id] = "level" .. i
					arenaPress(self, "level" .. i)
				end
			end
			for i, x in SPOTS do
				if math.abs(p.x - x) < 115 and p.y > 250 and p.y < 700 then
					choosePet(self, i)
				end
			end
		end
		event:hit()
		return
	end
	local name = hit(BUTTONS, p)
	if name == "toRace" or name == "sound" then
		self.touch[event.id] = name
		fieldPress(self, name)
		event:hit()
	elseif name then
		self.touch[event.id] = name
		fieldPress(self, name)
		event:hit()
	elseif me.finger < 0 and math.abs(p.x - CENTRE) < 135 and p.y > 130 - me.height and p.y < FEET + 15 then
		me.finger, me.grabX, me.grabYaw, me.was, me.x = event.id, p.x, me.yaw, me.yaw, CENTRE
		me.mode, me.yawVel, me.squat, me.landing, me.grabAge, me.grabFar = "held", 0, 0, 0, me.now, 0
		event:hit()
	end
end

function pointerMove(self: Game, event: PointerEvent)
	local p, me = event.position, self.me
	if self.stage ~= "field" then
		for i, r in self.racers do
			if self.stage == "pick" then
				r.pointX, r.pointY, r.pointAge = p.x, p.y, 0
				if not self.picked and math.abs(p.x - SPOTS[i]) < 115 and p.y > 250 and self.mark ~= i then
					self.mark = i
					sound(self, "stepR", 0.4)
				end
			end
		end
		return
	end
	me.pointX, me.pointY, me.pointAge = p.x, p.y, 0
	if event.id == me.finger then
		me.grabFar = math.max(me.grabFar, math.abs(p.x - me.grabX))
		me.yaw = me.grabYaw + (p.x - me.grabX) * 2 / TURN_PIXELS
		event:hit()
	end
end

function pointerUp(self: Game, event: PointerEvent)
	self.touch[event.id] = nil
	local me = self.me
	if event.id == me.finger then
		me.finger, me.mode, me.clock, me.turnTo, me.soft = -1, "back", 0, 0, false
		me.yaw = wrap(me.yaw)
		me.was = me.yaw
		if math.abs(me.yawVel) > FLICK and me.grabFar > 30 then
			me.mode, me.yawVel = "spin", math.sign(me.yawVel) * math.clamp(math.abs(me.yawVel), SPIN_MIN, SPIN_MAX)
		end
		if me.grabFar < 8 and me.now - me.grabAge < 0.35 and me.tired < 0.4 then -- a tap tickles him, unless he is worn out
			me.mode, me.actOn = "free", 0
			play(me, "giggle")
		end
		event:hit()
	end
end

function keyboardEvent(self: Game, event: KeyboardEvent): boolean
	local name = if self.stage == "field" then KEYS[event.key] else ARENA_KEYS[event.key]
	if event.phase == "up" then -- the place may have changed while the key was down
		for _, keys in { KEYS, ARENA_KEYS } do
			if keys[event.key] then
				self.held[keys[event.key]] = false
			end
		end
	end
	if name == nil then
		return false
	end
	if event.phase == "down" and not self.held[name] and self.nextStage == "" then
		self.held[name] = true
		if self.stage == "field" then
			fieldPress(self, name)
		else
			arenaPress(self, name)
		end
	end
	return true
end
local function circle(path: Path, x: number, y: number, r: number)
	local k = r * 0.5523
	path:moveTo(Vector.xy(x + r, y))
	path:cubicTo(Vector.xy(x + r, y + k), Vector.xy(x + k, y + r), Vector.xy(x, y + r))
	path:cubicTo(Vector.xy(x - k, y + r), Vector.xy(x - r, y + k), Vector.xy(x - r, y))
	path:cubicTo(Vector.xy(x - r, y - k), Vector.xy(x - k, y - r), Vector.xy(x, y - r))
	path:cubicTo(Vector.xy(x + k, y - r), Vector.xy(x + r, y - k), Vector.xy(x + r, y))
	path:close()
end

local function solid(r: number, g: number, b: number): Paint
	return Paint.with({ style = "fill", color = Color.rgb(r, g, b) })
end

newPet = function(pet: number, held: { [string]: boolean }, touch: { [number]: string }): Oyen
	return {
		out = {}, held = held, touch = touch, tap = {}, runMode = false, sprint = false, twice = false, mode = "free", clock = 0, now = 0,
		vel = 0, dir = 1, cam = 0, phase = 0.5, yaw = 0, yawVel = 0, grabX = 0, grabYaw = 0, finger = -1,
		height = 0, rise = 0, airborne = false, squat = 0, landing = 0, ran = 0, tired = 0, brake = 0, spit = 0, drip = 0, breath = 0,
		weight = { idle = 1 }, puffs = {},
		act = "", actClock = 0, actOn = 0, wait = 1.2, bag = {}, still = 0,
		pointX = CENTRE, pointY = 250, pointAge = 99, grabAge = 0, grabFar = 0,
		face = { mouth = "smile", look = 0, pitch = 0, eyesX = 0, eyesY = 0, roll = 0, wink = 0, cross = 0, shut = 0, happy = 0 },
		mouthNow = "smile", mouthTo = "smile", mouthMix = 1, chain = 0, lastTap = "", lastAt = -9, gap = 1, dashDir = 1, burn = 0, spent = false, seen = 0, seenBefore = 0,
		mouthX = 72, mouthY = -216, browX = 0, browY = -193, pet = pet, leaving = false, greet = false, sink = 0, tuck = { tuckR = 0, tuckL = 0 }, lid = 0, air = 0,
		x = CENTRE, y = FEET, size = 1, racing = false, ready = false, done = false, goal = 0, energy = 1, breaths = KNEEL_BREATHS, deeps = KNEEL_DEEP, tire = TIRE_TIME,
		whirl = 0, dizzy = false, was = 0, turnTo = 0, soft = false,
		cruise = 0, burst = 0, low = 0, fast = true, change = 2.5, mark = 0, splits = {}, finish = 0, lateBy = 0, hopX = 0, hopFrom = 0, hopTo = 0, hops = 0, hopTime = 0, home = 0,
	}
end

local function starPath(r: number): Path
	local path = Path.new()
	for i = 0, 9 do
		local a, d = i * math.pi / 5, if i % 2 == 0 then r else r * 0.52
		local at = Vector.xy(d * math.sin(a), -d * math.cos(a))
		if i == 0 then
			path:moveTo(at)
		else
			path:lineTo(at)
		end
	end
	path:close()
	return path
end

return function(): Node<Game>
	local ball, drop, shine, paper, dot = Path.new(), Path.new(), Path.new(), Path.new(), Path.new()
	circle(dot, 0, 0, 6.5)
	circle(ball, -22, 2, 19)
	circle(ball, 0, -14, 23)
	circle(ball, 23, -1, 18)
	circle(ball, 2, 8, 20)
	drop:moveTo(Vector.xy(0, -16))
	drop:cubicTo(Vector.xy(3, -9), Vector.xy(8.5, -3), Vector.xy(8.5, 3))
	drop:cubicTo(Vector.xy(8.5, 8), Vector.xy(5, 11.5), Vector.xy(0, 11.5))
	drop:cubicTo(Vector.xy(-5, 11.5), Vector.xy(-8.5, 8), Vector.xy(-8.5, 3))
	drop:cubicTo(Vector.xy(-8.5, -3), Vector.xy(-3, -9), Vector.xy(0, -16))
	drop:close()
	circle(shine, -3, 3, 2.6)
	paper:moveTo(Vector.xy(-9, -5))
	paper:lineTo(Vector.xy(9, -5))
	paper:lineTo(Vector.xy(9, 5))
	paper:lineTo(Vector.xy(-9, 5))
	paper:close()
	local held: { [string]: boolean }, touch: { [number]: string } = {}, {}
	return {
		photo = -1, cast = {}, pan = 0, firsts = {}, rowAt = { 0, 1, 2 }, places = { 1, 2, 3 }, rim = { 0, 0, 0 },
		heard = "", stepAt = 0, wasUp = false, tape = Path.new(),
		tapeEdge = Paint.with({ style = "stroke", color = Color.rgb(255, 255, 255), thickness = 26, cap = "round", join = "round" }),
		tapeFill = Paint.with({ style = "stroke", color = Color.rgb(242, 84, 125), thickness = 16, cap = "round", join = "round" }),
		vm = {}, says = {}, outs = {}, held = held, touch = touch, pressed = {}, stage = "field", nextStage = "", wipe = 0, clock = 0, now = 0,
		me = newPet(1, held, touch), racers = {}, chosen = 0, mark = 1, markX = SPOTS[1], picked = false, lastTap = "", lastAt = -9, tempo = 0,
		winner = 0, over = 0, view = 0, lead = 0, order = { 1, 2, 3 }, cheer = 0, beat = 0, popAt = 0, level = 1, muted = false, tune = "", nextAt = 0, playing = {}, sources = {}, modeWas = "", breathWas = 0, hud = 0, low = 0, shown = {}, bits = {},
		ball = ball, drop = drop, shine = shine, dot = dot, star = starPath(21), starEdge = starPath(31), paper = paper,
		paint = {
			dust = solid(255, 252, 245), dustShade = solid(221, 227, 210), air = solid(221, 242, 252), airShade = solid(169, 216, 240),
			sweat = solid(124, 203, 242), shine = solid(255, 255, 255), star = solid(255, 214, 77), starEdge = solid(255, 255, 255),
		},
		colours = { solid(242, 112, 107), solid(255, 203, 77), solid(124, 201, 79), solid(93, 183, 238), solid(169, 139, 232), solid(245, 139, 180) },
		init = init, advance = advance, draw = draw, pointerDown = pointerDown, pointerMove = pointerMove, pointerUp = pointerUp, pointerExit = pointerUp,
		keyboardEvent = keyboardEvent,
	}
end
