-- YaHT proc alerts: a small spell icon pops in next to the Auto Shot bar
-- (above, left or right) with a thin gold timer under it that drains while the
-- chance lasts. It can glow and pulse in several styles. Two alerts use it:
--   Mongoose Bite: usable for 5s after you dodge (read from spell usability)
--   Quick Shots:   +30% ranged attack speed for 12s from the Deadly Aspects
--                  talent (read from your buffs)
-- No combat log needed. Each alert's settings start with its key
-- ("mongoose", "quickshots"): pos, size, alpha, sound, glow, glowcolor, pulse.
if select(2,UnitClass("player")) ~= "HUNTER" then return end

local YaHT = YaHT

local function IsSecret(v)
	return issecretvalue and issecretvalue(v) or false
end

local WHITE = "Interface\\Buttons\\WHITE8X8"
local GLOW_TEX = "Interface\\AddOns\\YaHT\\media\\Glow"
local SHINE_TEX = "Interface\\AddOns\\YaHT\\media\\Shine"
local SPARK_TEX = "Interface\\AddOns\\YaHT\\media\\Spark"
local HURRY = 1.5         -- the pulse speeds up in the last seconds of the window
local POP_TIME = 0.18     -- the icon pops in slightly big, then settles
local POP_SCALE = 1.35
local FADE_IN, FADE_OUT = 0.1, 0.25
local GAP = 6
local NUM_SPARKS = 4
local GOLD = {0.85, 0.70, 0.42}
local NO_MANA = {0.45, 0.55, 1.0}
local TWO_PI = 2 * math.pi
local MEDIA = "Interface\\AddOns\\YaHT\\media\\"
local ROUND_TRACK = {0.34, 0.27, 0.13} -- a round icon's ring where it has run down

---------------------------------------------------------------------------
-- Pulse styles: how the icon itself moves. Each returns scale, alpha, flash.
---------------------------------------------------------------------------
local function Thump(x, at, width)
	if x < at or x >= at + width then return 0 end
	return math.sin(math.pi * (x - at) / width)
end

local PULSES = {
	BREATHE = function(ph) return 1, 0.6 + 0.4 * (0.5 + 0.5 * math.cos(TWO_PI * ph / 1.2)), 0 end,
	GROW = function(ph) return 1 + 0.09 * (0.5 - 0.5 * math.cos(TWO_PI * ph / 0.9)), 1, 0 end,
	HEARTBEAT = function(ph)
		local x = ph % 1.0
		return 1 + 0.13 * (Thump(x, 0, 0.13) + 0.6 * Thump(x, 0.2, 0.13)), 1, 0
	end,
	FLASH = function(ph) return 1, 1, 0.6 * math.max(0, 1 - (ph % 0.8) / 0.35) end,
}

-- Icons that sit around the bar, in this order. When several share a spot
-- (above, left or right), each later one moves over past the earlier ones.
local SLOT_ORDER = {"bestial", "mongoose", "quickshots", "quickstrikes", "rapidfire", "racial", "aspect", "raptor", "sniper", "trueshot", "recup"}

-- Bestial Wrath has the prime spot (first in the row), but only for a hunter who has it: for
-- everyone else its place is not kept free. Known = in your spellbook, or cast once on this character.
local BESTIAL_WRATH_ID = 19574
local function BestialKnown()
	if YaHT.LoneWolfMode and YaHT:LoneWolfMode() then return false end -- no pet: nothing to enrage
	local char = YaHT.db and YaHT.db.char
	if char and char.bestialSeen then return true end
	for _, fn in ipairs({IsPlayerSpell, IsSpellKnown}) do
		if type(fn) == "function" then
			local ok, known = pcall(fn, BESTIAL_WRATH_ID)
			if ok and not IsSecret(known) and known then return true end
		end
	end
	return false
end
YaHT.BestialKnown = BestialKnown
-- Quick Strikes too keeps a place in the row only for a hunter who gets it: once it has been seen
-- on this character. (Most hunters never melee under Aspect of the Beast: no gap for them.)
local function StrikesKnown()
	local char = YaHT.db and YaHT.db.char
	return (char and char.strikesSeen) and true or false
end
YaHT.StrikesKnown = StrikesKnown

-- Sniper Shot and Trueshot Aura (Marksmanship): their icons, and their places in the row, are only
-- for a hunter who has them: in the spellbook now (asked again when your spells change), or seen
-- cast this session.
local TRUESHOT_IDS = {19506, 20905, 20906} -- the Classic ranks (Forever added lower ones: found by name)
local SNIPER_NAME = "Sniper Shot"          -- (new in Forever: no Classic number to ask its name by)
local bookKnown = {} -- spell name -> true / false; emptied when your spells change
local castSeen = {}  -- sniper / trueshot: you were seen casting it this session
local function InBook(name)
	if not name then return false end
	local known = bookKnown[name]
	if known ~= nil then return known end
	known = false
	local get = C_Spell and C_Spell.GetSpellInfo
	local ok, info = false, nil
	if get then ok, info = pcall(get, name) end
	if ok and type(info) == "table" and not IsSecret(info) then
		known = true -- (the game finds a spell by its name only when it is yours)
		local id = info.spellID
		if not IsSecret(id) and type(id) == "number" then
			local ask = (type(IsPlayerSpell) == "function" and IsPlayerSpell) or (type(IsSpellKnown) == "function" and IsSpellKnown) or nil
			if ask then
				local ok2, has = pcall(ask, id)
				if ok2 and not IsSecret(has) then known = has and true or false end
			end
		end
	end
	bookKnown[name] = known
	return known
end
local function TrueshotName()
	return YaHT.GetSpellName(TRUESHOT_IDS[1]) or "Trueshot Aura"
end
local function SniperKnown()
	return (castSeen.sniper or InBook(SNIPER_NAME)) and true or false
end
local function TrueshotKnown()
	return (castSeen.trueshot or InBook(TrueshotName()) or InBook("Trueshot Aura")) and true or false
end
YaHT.SniperKnown, YaHT.TrueshotKnown = SniperKnown, TrueshotKnown
-- the size an icon around the bar takes up (the aspect badge has its own)
local function IconSize(p, key)
	if key == "aspect" then return p.aspectsize end
	if p[key .. "own"] then return p[key .. "iconsize"] end
	return p.procsize
end

local function SlotShift(p, key)
	local pos, shift = p[key .. "pos"], 0
	if pos == "FREE" then return 0 end -- placed by hand: not in the row
	for _, other in ipairs(SLOT_ORDER) do
		if other == key then break end
		if p[other] and p[other .. "pos"] == pos and (other ~= "bestial" or BestialKnown()) and (other ~= "quickstrikes" or StrikesKnown())
			and (other ~= "sniper" or SniperKnown()) and (other ~= "trueshot" or TrueshotKnown())
			and (other ~= "recup" or (YaHT.RecupKnown and YaHT.RecupKnown())) then
			shift = shift + IconSize(p, other) + 2 + GAP
		end
	end
	return shift
end

-- Put an icon frame at its spot around the bar.
local function PlaceAroundBar(f, p, key)
	local main = YaHT.mainFrame
	local pos, shift = p[key .. "pos"], SlotShift(p, key)
	f:ClearAllPoints()
	-- "Anywhere": dragged by hand while unlocked; clicks pass through when locked
	local free = pos == "FREE"
	f:EnableMouse(free and not p.lock)
	if free then
		if p[key .. "point"] then
			f:SetPoint(p[key .. "point"], UIParent, p[key .. "relpoint"], p[key .. "x"], p[key .. "y"])
		else
			-- not placed yet: start above the bar, each in its own spot, ready to drag
			local slot = 0
			for i, k in ipairs(SLOT_ORDER) do if k == key then slot = i end end
			f:SetPoint("BOTTOM", main, "TOP", (slot - 3) * 44, 60)
		end
		return
	end
	if pos == "LEFT" then
		f:SetPoint("RIGHT", main, "LEFT", -GAP - shift, 0)
	elseif pos == "RIGHT" then
		f:SetPoint("LEFT", main, "RIGHT", GAP + shift, 0)
	elseif pos == "TOPLEFT" then
		-- above the bar at its left end (where the hawks stand), each next one further right
		f:SetPoint("BOTTOMLEFT", main, "TOPLEFT", shift, GAP + (p.enableborder and 3 or 0))
	elseif pos == "TOPRIGHT" then
		f:SetPoint("BOTTOMRIGHT", main, "TOPRIGHT", -shift, GAP + (p.enableborder and 3 or 0))
	else
		f:SetPoint("BOTTOM", main, "TOP", shift, GAP + (p.enableborder and 3 or 0))
	end
end

-- (the hawks stand in the same rows, after every icon here: hawks.lua asks how far along that is)
YaHT.ProcSlotShift = SlotShift

---------------------------------------------------------------------------
-- The polished look of a square icon: a bevelled frame with fine dark edges in
-- place of the flat rim, a soft light on the icon and a shadow under it.
-- (The proc icons, the aspect badge and the hawks in their square shape.)
---------------------------------------------------------------------------
local POLISH_PARTS = {"shadow", "gloss", "frame", "line"}
local function AddPolish(owner, icon)
	local P = {}
	P.shadow = owner:CreateTexture(nil, "BACKGROUND", nil, -3)
	P.shadow:SetTexture(MEDIA .. "SquareHalo")
	P.shadow:SetVertexColor(0, 0, 0)
	P.shadow:SetAlpha(0.7)
	P.gloss = owner:CreateTexture(nil, "ARTWORK", nil, 1)
	P.gloss:SetTexture(MEDIA .. "SquareGloss")
	P.gloss:SetBlendMode("ADD")
	P.gloss:SetAllPoints(icon)
	P.frame = owner:CreateTexture(nil, "ARTWORK", nil, 2)
	P.frame:SetTexture(MEDIA .. "SquareRing")
	P.frame:SetPoint("CENTER", owner, "CENTER", 0, 0)
	P.line = owner:CreateTexture(nil, "ARTWORK", nil, 3)
	P.line:SetTexture(MEDIA .. "SquareLine")
	P.line:SetVertexColor(0, 0, 0)
	P.line:SetAllPoints(P.frame)
	for _, part in ipairs(POLISH_PARTS) do P[part]:Hide() end
	return P
end

-- size: the icon's (the frame stands where the flat rim does, one pixel out)
local function SizePolish(P, owner, size)
	P.frame:SetSize(size + 2, size + 2)
	P.shadow:SetSize((size + 2) * 1.5, (size + 2) * 1.5)
	P.shadow:ClearAllPoints()
	P.shadow:SetPoint("CENTER", owner, "CENTER", 0, -size * 0.06)
end

local function ShowPolish(P, on)
	for _, part in ipairs(POLISH_PARTS) do P[part]:SetShown(on) end
end

---------------------------------------------------------------------------
-- The round shape (a setting): the picture cut round. A proc icon then sits in a
-- ring that is its timer; the aspect badge gets a round rim or a round frame.
---------------------------------------------------------------------------
local function TryCall(obj, method, ...)
	local fn = obj and obj[method]
	if type(fn) ~= "function" then return false end
	return pcall(fn, obj, ...)
end

-- a round mask for this picture (nil when the game has none: the picture then stays square)
local function AddMask(owner, icon)
	if type(owner.CreateMaskTexture) ~= "function" then return nil end
	local ok, mask = pcall(owner.CreateMaskTexture, owner)
	if not ok or not mask then return nil end
	TryCall(mask, "SetTexture", MEDIA .. "Disc", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	TryCall(mask, "SetAllPoints", icon)
	return mask
end

local function SetMasked(tex, mask, on)
	if not mask or not tex then return end
	if on and not tex.yahtMasked then
		if TryCall(tex, "AddMaskTexture", mask) then tex.yahtMasked = true end
	elseif not on and tex.yahtMasked then
		TryCall(tex, "RemoveMaskTexture", mask)
		tex.yahtMasked = nil
	end
end

-- the polished look of a round icon that has no timer ring (the aspect badge)
local ROUND_POLISH = {"shadow", "gloss", "frame", "line"}
local function AddRoundPolish(owner, icon)
	local P = {}
	P.shadow = owner:CreateTexture(nil, "BACKGROUND", nil, -3)
	P.shadow:SetTexture(MEDIA .. "Halo")
	P.shadow:SetVertexColor(0, 0, 0)
	P.shadow:SetAlpha(0.75)
	P.gloss = owner:CreateTexture(nil, "ARTWORK", nil, 1)
	P.gloss:SetTexture(MEDIA .. "Gloss")
	P.gloss:SetBlendMode("ADD")
	P.gloss:SetAllPoints(icon)
	P.frame = owner:CreateTexture(nil, "ARTWORK", nil, 2)
	P.frame:SetTexture(MEDIA .. "Ring")
	P.frame:SetPoint("CENTER", owner, "CENTER", 0, 0)
	P.line = owner:CreateTexture(nil, "ARTWORK", nil, 3)
	P.line:SetTexture(MEDIA .. "RingLine")
	P.line:SetVertexColor(0, 0, 0)
	P.line:SetAllPoints(P.frame)
	for _, part in ipairs(ROUND_POLISH) do P[part]:Hide() end
	return P
end

-- Icons set to "Anywhere" can be dragged while the bar is unlocked; the
-- spot is saved per icon (like the ammo counter).
local function MakeDraggable(f, key)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self)
		local p = YaHT.db.profile
		if not p.lock and p[key .. "pos"] == "FREE" then self:StartMoving() end
	end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p = YaHT.db.profile
		if p[key .. "pos"] ~= "FREE" then return end
		local _
		p[key .. "point"], _, p[key .. "relpoint"], p[key .. "x"], p[key .. "y"] = self:GetPoint()
	end)
	f:EnableMouse(false)
end

local function GetLCG()
	return LibStub and LibStub("LibCustomGlow-1.0", true)
end

-- where a spark is on the square around the icon (d runs 0..4 around it)
local function Perimeter(d, half)
	local side = math.floor(d) % 4
	local f = d - math.floor(d)
	if side == 0 then return -half + 2 * half * f, half end
	if side == 1 then return half, half - 2 * half * f end
	if side == 2 then return half - 2 * half * f, -half end
	return -half, -half + 2 * half * f
end

---------------------------------------------------------------------------
-- One proc icon
---------------------------------------------------------------------------
local Icon = {}
Icon.__index = Icon

-- def: key (settings prefix), frameName, spellID (icon), fallbackIcon,
-- window (seconds shown when the game doesn't say), label (debug log).
-- The hawks in their square shape (hawks.lua) are two more of these, and add:
-- on(p) (shown at all? instead of the plain on/off setting), place(f, p) (where it
-- stands, instead of its spot around the bar), tint(secondsLeft, p) (another colour
-- for the rim, timer and glow, or nil) and ahead (seconds its placing sample runs ahead).
local function NewIcon(def)
	return setmetatable({def = def, key = def.key, lcgKey = "YaHT" .. (def.frameName or def.key)}, Icon)
end
YaHT.NewProcIcon = NewIcon

-- The look (size, opacity, glow style, pulse, sound, polished or not) is shared
-- by all proc icons ("proc" settings), unless an icon is given its own (<key>own,
-- then <key>iconsize ...); position, glow color and on/off are always per icon.
local SHARED = {size = true, alpha = true, glow = true, pulse = true, sound = true, soundkit = true, polish = true, shape = true}
function Icon:Setting(p, suffix)
	if SHARED[suffix] then
		if p[self.key .. "own"] then return p[self.key .. "icon" .. suffix] end
		return p["proc" .. suffix]
	end
	return p[self.key .. suffix]
end


function Icon:HideGlows()
	local f = self.frame
	f.halo:Hide()
	for _, t in pairs(f.ring) do t:Hide() end
	if f.round then f.round.glow:Hide() end
	f.shine:Hide()
	for i = 1, NUM_SPARKS do f.sparks[i]:Hide() end
end

function Icon:StopLibGlow()
	local f = self.frame
	if not f.libGlow then return end
	local LCG = GetLCG()
	if LCG then
		if f.libGlow == "PROC" and LCG.ProcGlow_Stop then pcall(LCG.ProcGlow_Stop, f.holder, self.lcgKey)
		elseif f.libGlow == "BUTTON" and LCG.ButtonGlow_Stop then pcall(LCG.ButtonGlow_Stop, f.holder) end
	end
	f.libGlow = nil
end

-- the two effects borrowed from LibCustomGlow (ships with WeakAuras)
function Icon:StartLibGlow(style, c)
	local f = self.frame
	if f.libGlow == style then return true end
	self:StopLibGlow()
	local LCG = GetLCG()
	if not LCG then return false end
	local color, ok = {c.r, c.g, c.b, 1}, false
	if style == "PROC" and LCG.ProcGlow_Start then
		ok = pcall(LCG.ProcGlow_Start, f.holder, {color = color, key = self.lcgKey, startAnim = true})
	elseif style == "BUTTON" and LCG.ButtonGlow_Start then
		ok = pcall(LCG.ButtonGlow_Start, f.holder, color)
	end
	if ok then f.libGlow = style end
	return ok
end

function Icon:DrawGlow(p, gp, iconSize)
	local f = self.frame
	local style = self:Setting(p, "glow")
	local c = f.tint or self:Setting(p, "glowcolor")
	-- a round icon's glow is round: the soft halo and the bright ring follow the circle, the sparks
	-- circle it; the styles that only exist with corners (shine, the borrowed ones) become the halo
	if f.isRound and style ~= "NONE" and style ~= "SPARKS" and style ~= "RING" then style = "HALO" end
	if style == "PROC" or style == "BUTTON" then
		self:HideGlows()
		if self:StartLibGlow(style, c) then return end
		style = "HALO" -- library missing: fall back to the built-in halo
	else
		self:StopLibGlow()
	end
	local r, g, b = c.r, c.g, c.b
	if style ~= "HALO" then f.halo:Hide() end
	if style ~= "RING" or f.isRound then for _, t in pairs(f.ring) do t:Hide() end end
	if style ~= "RING" or not f.isRound then f.round.glow:Hide() end
	if style ~= "SHINE" then f.shine:Hide() end
	if style ~= "SPARKS" then for i = 1, NUM_SPARKS do f.sparks[i]:Hide() end end

	if style == "HALO" then
		local h = f.halo
		local pad = math.max(8, iconSize * 0.4)
		if f.isRound then
			-- (the round glow's bright middle is hidden behind the icon; its soft edge shows around it)
			local d = (iconSize + 2) * 1.7
			h:SetSize(d, d)
		else
			h:SetSize(iconSize + 2 * pad, iconSize + 2 * pad)
		end
		h:SetVertexColor(r, g, b)
		h:SetAlpha(0.6 + 0.3 * math.sin(TWO_PI * gp / 1.6))
		h:Show()
	elseif style == "RING" then
		local a = 0.65 + 0.35 * math.sin(TWO_PI * gp / 1.2)
		if f.isRound then
			-- a bright ring just outside the icon's own ring
			local glow = f.round.glow
			local d = (iconSize + 2) * 1.2
			glow:SetSize(d, d)
			glow:SetVertexColor(r, g, b)
			glow:SetAlpha(a)
			glow:Show()
		else
			for _, t in pairs(f.ring) do
				t:SetVertexColor(r, g, b)
				t:SetAlpha(a)
				t:Show()
			end
		end
	elseif style == "SHINE" then
		local s = f.shine
		local x = (gp % 1.4) / 0.6 -- crosses in 0.6s, then rests
		if x < 1 then
			s:SetSize(iconSize * 0.6, iconSize)
			s:ClearAllPoints()
			s:SetPoint("CENTER", f.holder, "CENTER", -iconSize + 2 * iconSize * x, 0)
			s:SetVertexColor(r, g, b)
			s:SetAlpha(0.9)
			s:Show()
		else
			s:Hide()
		end
	elseif style == "SPARKS" then
		local half = iconSize / 2 + 1
		local sz = math.max(6, iconSize * 0.35)
		for i = 1, NUM_SPARKS do
			local sp = f.sparks[i]
			local x, y = Perimeter((gp / 1.6 * 4 + (i - 1)) % 4, half)
			if f.isRound then
				local a = TWO_PI * ((gp / 1.6 + (i - 1) / NUM_SPARKS) % 1)
				x, y = half * math.cos(a), half * math.sin(a)
			end
			sp:SetSize(sz, sz)
			sp:ClearAllPoints()
			sp:SetPoint("CENTER", f.holder, "CENTER", x, y)
			sp:SetVertexColor(r, g, b)
			sp:Show()
		end
	end
end

function Icon:SetIconSize(size)
	local f = self.frame
	f.border:SetSize(size + 2, size + 2)
	local inner = f.isRound and (size + 2) * 0.8 or size -- (a round icon sits inside its ring)
	f.icon:SetSize(inner, inner)
	f.flash:SetSize(inner, inner)
	if f.isRound then
		local R, d = f.round, size + 2
		R.back:SetSize(d, d)
		R.track:SetSize(d, d)
		R.line:SetSize(d, d)
		R.ring:SetSize(d, d)
		R.shadow:SetSize(d * 1.62, d * 1.62)
		R.shadow:ClearAllPoints()
		R.shadow:SetPoint("CENTER", f.holder, "CENTER", 0, -d * 0.06)
	end
	local th = 2
	local out = size / 2 + 1 + th -- ring sits just outside the rim
	local R = f.ring
	R.T:SetSize(size + 2 + 2 * th, th) R.T:ClearAllPoints() R.T:SetPoint("CENTER", f.holder, "CENTER", 0, out - th / 2)
	R.B:SetSize(size + 2 + 2 * th, th) R.B:ClearAllPoints() R.B:SetPoint("CENTER", f.holder, "CENTER", 0, -out + th / 2)
	R.L:SetSize(th, size + 2) R.L:ClearAllPoints() R.L:SetPoint("CENTER", f.holder, "CENTER", -out + th / 2, 0)
	R.R:SetSize(th, size + 2) R.R:ClearAllPoints() R.R:SetPoint("CENTER", f.holder, "CENTER", out - th / 2, 0)
	if f.polished then SizePolish(f.polish, f.holder, size) end
end

-- The sound for "its time is running low" (not the pop-up chime, so the two can be told apart)
-- which: the sound chosen for that icon ("<key>soundatkit")
local function LowSound(which)
	YaHT:PlayChoice(which, "ALARM")
end
YaHT.LowSound = LowSound

function Icon:OnUpdate(elapsed)
	local f = self.frame
	local p = YaHT.db.profile
	local now = GetTime()
	local preview = not p.lock
	local start, window = f.procStart, f.window or self.def.window
	if preview then
		-- placing the bar: loop a pretend proc so you can see where it sits
		window = self.def.window
		local cycle = window + 1
		start = now - ((now + (self.def.ahead or 0)) % cycle)
	end
	-- a preview from "Preview all alerts" ends by itself
	if f.previewUntil and now > f.previewUntil then
		f.previewUntil = nil
		f.proc = false
	end
	local want = (preview or f.proc) and 1 or 0

	local a = f.fade or 0
	if a < want then
		a = math.min(want, a + elapsed / FADE_IN)
	elseif a > want then
		a = math.max(want, a - elapsed / FADE_OUT)
	end
	f.fade = a
	f:SetAlpha(a * (self:Setting(p, "alpha") or 1))
	if a <= 0 and want <= 0 then
		self:StopLibGlow()
		self:HideGlows()
		f:Hide()
		return
	end
	if not start then return end

	local t = now - start
	local left = math.max(0, 1 - t / window)
	local size = self:Setting(p, "size")
	f.secondsLeft = math.max(0, window - t)
	-- "Sound at seconds left": once per run, as the time left passes that mark (never for a run that
	-- is shorter than the mark, never while placing things; the hawks ring for themselves)
	local at = (not preview and not self.def.ownNumbers and p[self.key .. "soundat"]) or 0
	if at > 0 and window > at and f.proc and not f.afterUse and f.secondsLeft > 0 and f.secondsLeft <= at and f.soundFor ~= start then
		f.soundFor = start
		LowSound(p[self.key .. "soundatkit"])
	end
	-- an icon can ask for another colour (the hawks turn red when their time runs low)
	local tint = self.def.tint and self.def.tint(f.secondsLeft, p) or nil
	if tint ~= f.tint then
		f.tint = tint
		self:StopLibGlow() -- (a borrowed glow takes its colour when it starts)
	end

	-- pop in, then the chosen pulse (a bit faster near the end of the window)
	local k, iconAlpha, flash = 1, 1, 0
	if t < POP_TIME then
		local g = t / POP_TIME
		k = POP_SCALE - (POP_SCALE - 1) * (1 - (1 - g) * (1 - g))
		f.pulsePhase, f.glowPhase = 0, 0
	else
		local hurry = (window - t) < HURRY and 1.8 or 1
		f.pulsePhase = (f.pulsePhase or 0) + elapsed * hurry
		local pulse = want > 0 and PULSES[self:Setting(p, "pulse")]
		if pulse then k, iconAlpha, flash = pulse(f.pulsePhase) end
	end
	f.glowPhase = (f.glowPhase or 0) + elapsed

	-- still on cooldown: grey icon, clock sweep and seconds; when it comes
	-- off cooldown during the chance, the icon pops again: press it now
	local cdLeft = (not preview and f.cdEnd) and (f.cdEnd - now) or 0
	local onCD = cdLeft > 0
	-- (an icon that shows its cooldown AFTER its time, like Bestial Wrath: not grey while it lasts)
	if self.def.cdAfter and t < window then onCD = false end
	if onCD ~= f.drawnCD then
		f.drawnCD = onCD
		if f.icon.SetDesaturated then f.icon:SetDesaturated(onCD) end
		f.cdShade:SetShown(onCD)
		f.cdText:SetShown(onCD)
		if f.cd then
			if onCD and f.cd.SetCooldown and not f.isRound then
				f.cd:SetCooldown(f.cdStart, f.cdDur)
				f.cd:Show()
			else
				f.cd:Hide()
			end
		end
		if not onCD and f.wasOnCD then f.readyAt = now end
		f.wasOnCD = onCD
		f.cdShown = nil
	end
	if onCD then
		-- whole seconds above 3, tenths below; text only changes when the number does
		local shown = cdLeft >= 3 and math.ceil(cdLeft) or math.floor(cdLeft * 10 + 0.999) / 10
		if shown ~= f.cdShown then
			f.cdShown = shown
			f.cdText:SetText(cdLeft >= 3 and string.format("%d", shown) or string.format("%.1f", shown))
		end
		if t >= POP_TIME then k, iconAlpha, flash = 1, 1, 0 end -- no pulsing while you can't press it yet
	elseif f.readyAt and now - f.readyAt < POP_TIME * 2 then
		local g = (now - f.readyAt) / (POP_TIME * 2)
		k = POP_SCALE - (POP_SCALE - 1) * (1 - (1 - g) * (1 - g))
		flash = 0.6 * (1 - g)
	end
	if f.drawnK ~= k then
		f.drawnK = k
		self:SetIconSize(size * k)
	end
	f.icon:SetAlpha(iconAlpha)
	f.flash:SetAlpha(flash)
	-- the seconds left as a number on the icon, for an icon that has that option
	-- (not for what has no time of its own: Plainsrunning showed "10000000" there, reported on CurseForge)
	local number = not onCD and want > 0 and f.secondsLeft > 0 and not f.timeless and not self.def.ownNumbers and p[self.key .. "numbers"] or false
	if number then
		local n = math.ceil(f.secondsLeft)
		if f.numShown ~= n then
			f.numShown = n
			f.cdText:SetText(string.format("%d", n))
		end
		f.cdText:Show()
	elseif f.numShown then
		f.numShown = nil
		if not onCD then f.cdText:Hide() end
	end

	if want > 0 and not onCD and self:Setting(p, "glow") ~= "NONE" then
		self:DrawGlow(p, f.glowPhase, size * k)
	else
		self:HideGlows()
		self:StopLibGlow()
	end

	f.timer:SetWidth(math.max(size * left, 0.01))
	local c = f.tint or ((f.noMana and not preview) and NO_MANA or GOLD)
	f.timer:SetVertexColor(c[1], c[2], c[3])
	f.border:SetVertexColor(c[1], c[2], c[3])
	f.polish.frame:SetVertexColor(c[1], c[2], c[3])
	-- round: the ring is the timer. The game's cooldown sweep draws it, so it runs down by itself;
	-- it only needs to be told when the time (or the colour) changes
	if f.isRound then
		local R = f.round
		if f.ringColor ~= c then
			f.ringColor = c
			TryCall(R.ring, "SetSwipeColor", c[1], c[2], c[3], 1)
		end
		if f.ringStart ~= start or f.ringDur ~= window then
			f.ringStart, f.ringDur = start, window
			TryCall(R.ring, "SetCooldown", start, window)
			R.ring:Show()
		end
	end
end

-- The short sound an icon makes when it pops up (when its look says so). A clear ping: the
-- first choice used to be a soft click that is lost in a fight (reported for Quick Shots: "the
-- sound at the start doesn't play, the one at the end does").
function Icon:Chime()
	local p = YaHT.db.profile
	local on, choice = self:Setting(p, "sound"), self:Setting(p, "soundkit")
	local how = "sound off"
	if on then
		local _, said = YaHT:PlayChoice(choice, "PING")
		how = said or "?"
	end
	-- (kept in the record: "the icon came up but I heard nothing" needs to be answerable afterwards)
	if YaHT.Record then
		YaHT:Record("sound", string.format("%s popped up: %s; its own look %s, choice %s",
			tostring(self.def.label), how, p[self.key .. "own"] and "on" or "off", tostring(choice)))
	end
end

-- The proc just started. startedAt/window come from the game when it says
-- (a buff's real start and length), otherwise "now" and the default length.
-- quiet: no sound (the hawks ring once per cast themselves).
function Icon:Start(noMana, startedAt, window, texture, quiet)
	local f = self.frame
	f.proc, f.noMana = true, noMana
	f.drawnCD, f.wasOnCD, f.readyAt, f.cdEnd = nil, false, nil, nil
	f.afterUse, f.endedAt = nil, nil
	f.procStart = startedAt or GetTime()
	f.window = window or self.def.window
	f.timeless = nil -- (set by what has no time of its own: Plainsrunning)
	f.drawnK = nil
	if texture then f.icon:SetTexture(texture) end
	f:Show()
	if not quiet then self:Chime() end
end

function Icon:End()
	local f = self.frame
	if not f.proc then return false end
	f.proc = false
	f.afterUse = nil
	return true
end

function Icon:Apply()
	local f = self.frame
	if not f then return end
	local p = YaHT.db.profile
	f:SetScale(p.scale)
	local size = self:Setting(p, "size")
	f:SetSize(size + 2, size + 6)
	if self.def.place then
		self.def.place(f, p)
	else
		PlaceAroundBar(f, p, self.key) -- icons on the same spot sit side by side
	end
	-- the polished look, or the standard one with its flat rim
	local polished = self:Setting(p, "polish") and true or false
	-- square, or round: the picture cut round inside a ring that is its timer
	local R = f.round
	local round = (self.def.shape or self:Setting(p, "shape")) == "CIRCLE" and R.ring ~= nil
	f.isRound = round
	f.halo:SetTexture(round and (MEDIA .. "Halo") or GLOW_TEX) -- (a round glow behind a round icon)
	f.polished = polished and not round
	ShowPolish(f.polish, f.polished)
	f.border:SetShown(not polished and not round)
	SetMasked(f.icon, R.mask, round)
	SetMasked(f.flash, R.mask, round)
	SetMasked(f.cdShade, R.mask, round)
	R.back:SetShown(round)
	R.track:SetShown(round)
	R.shadow:SetShown(round and polished)
	R.gloss:SetShown(round and polished)
	R.line:SetShown(round and polished)
	if round then
		local ringTex = MEDIA .. (polished and "Ring" or "RingFlat")
		R.track:SetTexture(ringTex)
		R.track:SetVertexColor(ROUND_TRACK[1], ROUND_TRACK[2], ROUND_TRACK[3])
		TryCall(R.ring, "SetSwipeTexture", ringTex)
	elseif R.ring then
		R.ring:Hide()
	end
	f.ringStart, f.ringDur, f.ringColor = nil, nil, nil
	f.timer:SetShown(not round) -- (a round icon's ring is its timer: no line under it)
	f.track:SetShown(not round)
	f.holder:SetSize(size + 2, size + 2)
	f.cdSize = math.max(9, math.floor(size * 0.45))
	f.cdText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", f.cdSize, "OUTLINE")
	f.drawnK = nil
	self:SetIconSize(size)
	f.timer:SetHeight(2)
	f.timer:SetWidth(size)
	f.track:SetSize(size, 2)
	self:StopLibGlow() -- restarts with the new color/style on the next frame
	local on = p[self.key]
	if self.def.on then on = self.def.on(p) end
	if not on then
		f.proc = false
		self:HideGlows()
		f.fade = 0 f:SetAlpha(0) f:Hide()
	elseif not p.lock then
		f:Show()
	end
end

function Icon:Create()
	local def = self.def
	local f = CreateFrame("Frame", def.frameName, UIParent)
	f:SetFrameStrata("MEDIUM")
	MakeDraggable(f, def.key)
	self.frame = f

	-- the icon square (glows attach to this)
	local holder = CreateFrame("Frame", nil, f)
	holder:SetPoint("TOP", f, "TOP", 0, 0)
	f.holder = holder

	f.halo = holder:CreateTexture(nil, "BACKGROUND", nil, -1)
	f.halo:SetTexture(GLOW_TEX)
	f.halo:SetBlendMode("ADD")
	f.halo:SetPoint("CENTER", holder, "CENTER", 0, 0)
	f.halo:Hide()

	f.ring = {}
	for _, side in ipairs({"T", "B", "L", "R"}) do
		local t = holder:CreateTexture(nil, "BACKGROUND")
		t:SetTexture(WHITE)
		t:SetBlendMode("ADD")
		t:Hide()
		f.ring[side] = t
	end

	f.border = holder:CreateTexture(nil, "BORDER")
	f.border:SetTexture(WHITE)
	f.border:SetPoint("CENTER", holder, "CENTER", 0, 0)

	f.icon = holder:CreateTexture(nil, "ARTWORK")
	local tex = def.spellID and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(def.spellID)
	if IsSecret(tex) or not tex then tex = def.fallbackIcon end
	f.icon:SetTexture(tex)
	f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- trim the default icon edge
	f.icon:SetPoint("CENTER", holder, "CENTER", 0, 0)

	f.flash = holder:CreateTexture(nil, "OVERLAY")
	f.flash:SetTexture(WHITE)
	f.flash:SetBlendMode("ADD")
	f.flash:SetPoint("CENTER", holder, "CENTER", 0, 0)
	f.flash:SetAlpha(0)
	f.polish = AddPolish(holder, f.icon)
	-- the round shape: a dark disc, the ring's dim track, the ring itself, and for the polished
	-- look a shadow, a soft light and fine lines on the ring's edges
	local R = {}
	R.mask = AddMask(holder, f.icon)
	R.shadow = holder:CreateTexture(nil, "BACKGROUND", nil, -3)
	R.shadow:SetTexture(MEDIA .. "Halo")
	R.shadow:SetVertexColor(0, 0, 0)
	R.shadow:SetAlpha(0.75)
	R.back = holder:CreateTexture(nil, "BACKGROUND")
	R.back:SetTexture(MEDIA .. "Disc")
	R.back:SetVertexColor(0.05, 0.045, 0.04)
	R.back:SetPoint("CENTER", holder, "CENTER", 0, 0)
	R.track = holder:CreateTexture(nil, "BORDER", nil, 1)
	R.track:SetPoint("CENTER", holder, "CENTER", 0, 0)
	R.gloss = holder:CreateTexture(nil, "ARTWORK", nil, 1)
	R.gloss:SetTexture(MEDIA .. "Gloss")
	R.gloss:SetBlendMode("ADD")
	R.gloss:SetAllPoints(f.icon)
	local okRing, ring = pcall(CreateFrame, "Cooldown", nil, holder, "CooldownFrameTemplate")
	if okRing and ring then
		ring:SetPoint("CENTER", holder, "CENTER", 0, 0)
		TryCall(ring, "SetDrawEdge", false)
		TryCall(ring, "SetDrawBling", false)
		TryCall(ring, "SetHideCountdownNumbers", true)
		TryCall(ring, "SetReverse", false)
		ring.noCooldownCount = true -- (other addons' cooldown numbers stay off it)
		ring:Hide()
		R.ring = ring
	end
	R.top = CreateFrame("Frame", nil, holder)
	R.top:SetAllPoints(holder)
	TryCall(R.top, "SetFrameLevel", (holder:GetFrameLevel() or 1) + 4)
	R.line = R.top:CreateTexture(nil, "ARTWORK")
	R.line:SetTexture(MEDIA .. "RingLine")
	R.line:SetVertexColor(0, 0, 0)
	R.line:SetPoint("CENTER", holder, "CENTER", 0, 0)
	-- the "bright ring" glow of a round icon (behind it: only what reaches past the icon shows)
	R.glow = holder:CreateTexture(nil, "BACKGROUND", nil, -1)
	R.glow:SetTexture(MEDIA .. "RingFlat")
	R.glow:SetBlendMode("ADD")
	R.glow:SetPoint("CENTER", holder, "CENTER", 0, 0)
	R.shadow:Hide() R.back:Hide() R.track:Hide() R.gloss:Hide() R.line:Hide() R.glow:Hide()
	f.round = R

	-- cooldown look: dark shade, the game's clock sweep, and our own seconds
	f.cdShade = holder:CreateTexture(nil, "OVERLAY", nil, 2)
	f.cdShade:SetTexture(WHITE)
	f.cdShade:SetVertexColor(0, 0, 0, 0.45)
	f.cdShade:SetPoint("TOPLEFT", f.icon, "TOPLEFT")
	f.cdShade:SetPoint("BOTTOMRIGHT", f.icon, "BOTTOMRIGHT")
	f.cdShade:Hide()
	local okCD, cd = pcall(CreateFrame, "Cooldown", nil, holder, "CooldownFrameTemplate")
	if okCD and cd then
		cd:SetPoint("TOPLEFT", f.icon, "TOPLEFT")
		cd:SetPoint("BOTTOMRIGHT", f.icon, "BOTTOMRIGHT")
		if cd.SetDrawEdge then cd:SetDrawEdge(false) end
		if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end -- YaHT draws its own
		cd:Hide()
		f.cd = cd
	end
	local textHolder = CreateFrame("Frame", nil, holder)
	textHolder:SetAllPoints(holder)
	textHolder:SetFrameLevel(holder:GetFrameLevel() + 6)
	f.textHolder = textHolder
	f.cdText = textHolder:CreateFontString(nil, "OVERLAY")
	f.cdText:SetPoint("CENTER", holder, "CENTER", 0, 0)
	f.cdText:SetTextColor(1, 1, 1)
	f.cdText:Hide()

	-- shine runs across the icon, clipped to it
	local clip = CreateFrame("Frame", nil, holder)
	clip:SetAllPoints(holder)
	if clip.SetClipsChildren then clip:SetClipsChildren(true) end
	f.shine = clip:CreateTexture(nil, "OVERLAY")
	f.shine:SetTexture(SHINE_TEX)
	f.shine:SetBlendMode("ADD")
	f.shine:Hide()

	f.sparks = {}
	for i = 1, NUM_SPARKS do
		local sp = holder:CreateTexture(nil, "OVERLAY", nil, 1)
		sp:SetTexture(SPARK_TEX)
		sp:SetBlendMode("ADD")
		sp:Hide()
		f.sparks[i] = sp
	end

	-- the gold timer under the icon
	f.track = f:CreateTexture(nil, "BACKGROUND")
	f.track:SetTexture(WHITE)
	f.track:SetVertexColor(0, 0, 0, 0.45)
	f.track:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
	f.timer = f:CreateTexture(nil, "ARTWORK")
	f.timer:SetTexture(WHITE)
	f.timer:SetPoint("LEFT", f.track, "LEFT", 0, 0)

	f.fade = 0
	f:SetAlpha(0)
	f:Hide()
	local icon = self
	f:SetScript("OnUpdate", function(_, elapsed)
		local ok, err = pcall(icon.OnUpdate, icon, elapsed)
		if not ok and YaHT.ReportError then YaHT.ReportError(def.label .. "Update", err) end
	end)
	return f
end

-- A small watcher: wakes up for events, checks at most once per frame (bursts
-- of events become one check), keeps polling every `every` seconds only while
-- `awake()` says so, and otherwise sleeps (no OnUpdate at all).
-- checkOnEvent: an event alone is reason to look (else only while awake).
local function NewWatcher(name, every, events, check, awake, onEvent, checkOnEvent)
	local w = CreateFrame("Frame")
	local sum, pending = 0, false
	for _, e in ipairs(events) do
		if type(e) == "table" then
			pcall(w.RegisterUnitEvent, w, e[1], e[2])
		else
			pcall(w.RegisterEvent, w, e)
		end
	end
	local function Step(elapsed)
		sum = sum + elapsed
		if not pending and sum < every then return end
		local woken = pending
		sum, pending = 0, false
		if awake() or (woken and checkOnEvent) then check() end
		if not awake() then w:Hide() end -- nothing to follow: sleep until the next event
	end
	local function Event(event, ...)
		if onEvent then onEvent(event, ...) end
		pending = true -- something changed: look on the next frame
		w:Show()
	end
	w:SetScript("OnUpdate", function(_, elapsed)
		local ok, err = pcall(Step, elapsed)
		if not ok and YaHT.ReportError then YaHT.ReportError(name .. "Poll", err) end
	end)
	w:SetScript("OnEvent", function(_, event, ...)
		if not YaHT.db then return end
		local ok, err = pcall(Event, event, ...)
		if not ok and YaHT.ReportError then YaHT.ReportError(name .. "Event", err) end
	end)
	return w
end

local function Fighting(w)
	return w.inCombat or (InCombatLockdown and InCombatLockdown())
end

---------------------------------------------------------------------------
-- Mongoose Bite: usable for a few seconds after you dodge
---------------------------------------------------------------------------
local MONGOOSE_IDS = {1495, 14269, 14270, 14271} -- all Classic ranks
local mongoose = NewIcon({
	key = "mongoose", frameName = "YaHTMongooseFrame", label = "Mongoose",
	spellID = MONGOOSE_IDS[1], fallbackIcon = "Interface\\Icons\\Ability_Hunter_SwiftStrike", window = 5,
})

-- true / false, plus "no mana", or nil when the game hides the answer.
local function TryUsable(fn, spell)
	local ok, usable, noMana = pcall(fn, spell)
	if not ok or IsSecret(usable) or IsSecret(noMana) then return nil end
	if usable then return true, false end
	if noMana then return true, true end
	return false
end

local mongooseName -- looked up once
local function ReadMongoose()
	local fn = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
	if not fn then return nil end
	mongooseName = mongooseName or YaHT.GetSpellName(MONGOOSE_IDS[1])
	if mongooseName then
		-- the name stands for your highest rank: one question is enough
		local u, m = TryUsable(fn, mongooseName)
		if u ~= nil then return u, m end
	end
	-- name unknown or its answer hidden: ask rank by rank
	local answered = false
	for i = 1, #MONGOOSE_IDS do
		local u, m = TryUsable(fn, MONGOOSE_IDS[i])
		if u then return true, m end
		if u ~= nil then answered = true end
	end
	if answered then return false end
	return nil
end

-- Seconds of real cooldown: start and length, 0 when ready (the global
-- cooldown doesn't count), or nil when the game hides it.
local function ReadCooldown(spell)
	local s, d
	if C_Spell and C_Spell.GetSpellCooldown then
		local ok, info = pcall(C_Spell.GetSpellCooldown, spell)
		if not ok or IsSecret(info) or type(info) ~= "table" then return nil end
		s, d = info.startTime, info.duration
	elseif GetSpellCooldown then
		local ok
		ok, s, d = pcall(GetSpellCooldown, spell)
		if not ok then return nil end
	else
		return nil
	end
	if IsSecret(s) or IsSecret(d) or type(s) ~= "number" or type(d) ~= "number" then return nil end
	if s <= 0 or d <= 1.6 or s + d <= GetTime() then return 0 end
	return s, d
end

-- AFTER YOU USED IT (asked for: "after it's queued and successfully went off I want to see its
-- cooldown and when it expires it goes away. same with mongoose"). The icon's chance is over because
-- you pressed it: it stays, grey, with the clock sweep and the countdown, for its cooldown, then goes.
-- That it was USED (and did not just run out, or get cancelled) is told two ways: its cooldown began
-- during the chance, or the game said the spell was cast (f.usedAt, see OnCast). When the game hides
-- the cooldown, the cast and the spell's usual cooldown (fallback) stand in.
-- since: when the chance began. Says whether the cooldown is showing now.
local AFTER_LATE = 0.5 -- (the cooldown or the cast may come a moment after the chance ends)
local function ShowAfterUse(icon, spell, fallback, since)
	local f = icon.frame
	local now = GetTime()
	local s, d = ReadCooldown(spell)
	if s and s > 0 and s >= since - AFTER_LATE then
		-- (its own cooldown, begun in this chance)
	elseif f.usedAt and now - f.usedAt < 1 and f.usedAt >= since - AFTER_LATE and (s == nil or (s and s > 0)) then
		if s == nil then s, d = f.usedAt, fallback end
	else
		return false
	end
	if s + d <= now then return false end
	f.proc, f.afterUse, f.noMana = true, true, false
	f.cdStart, f.cdDur, f.cdEnd = s, d, s + d
	f.procStart, f.window = s, d
	f.drawnCD, f.drawnK, f.endedAt, f.usedAt = nil, nil, nil, nil
	f:Show()
	return true
end
-- an icon showing its cooldown after use: gone when the cooldown is. Says whether it is in that state.
local function AfterUseRuns(icon)
	local f = icon.frame
	if not (f.proc and f.afterUse) then return false end
	if not f.cdEnd or GetTime() >= f.cdEnd then icon:End() end
	return true
end

local mongooseWatch
local function CheckMongoose()
	local p = YaHT.db.profile
	local f = mongoose.frame
	if not p.mongoose or not p.lock then mongoose:End() return end
	if f.previewUntil and GetTime() < f.previewUntil then return end -- "Preview all alerts" is showing it
	local usable, noMana = ReadMongoose()
	if usable ~= true and AfterUseRuns(mongoose) then return end -- (its cooldown after use: runs out by itself)
	if usable == nil then return end -- hidden: keep what we have
	if usable then
		if f.afterUse then f.proc = false end -- (a new dodge while its cooldown shows: a new chance)
		if not f.proc then
			mongoose:Start(noMana)
			if YaHT.debug then YaHT:Print("Mongoose Bite ready") end
		else
			f.noMana = noMana
		end
		-- on cooldown? (shown as a grey icon with a countdown)
		local s, d
		if p.mongoosecooldown then s, d = ReadCooldown(mongooseName or MONGOOSE_IDS[1]) end
		if s and s > 0 then
			if f.cdStart ~= s or not f.cdEnd then
				if YaHT.debug and not f.cdEnd then YaHT:Print(string.format("Mongoose Bite on cooldown: %.1fs left", s + d - GetTime())) end
				f.cdStart, f.cdDur, f.cdEnd = s, d, s + d
				f.drawnCD = nil
			end
		elseif f.cdEnd and s ~= nil then
			f.cdEnd = nil -- ready now
		end
	elseif f.proc and p.mongooseafter and ShowAfterUse(mongoose, mongooseName or MONGOOSE_IDS[1], 5, f.procStart) then
		if YaHT.debug then YaHT:Print(string.format("Mongoose Bite used: cooldown %.1fs", f.cdEnd - GetTime())) end
	elseif f.proc then
		local since = f.procStart
		mongoose:End()
		f.endedAt, f.endedSince = GetTime(), since
		if YaHT.debug then YaHT:Print(string.format("Mongoose Bite gone after %.1fs", GetTime() - since)) end
	elseif f.endedAt and p.mongooseafter then
		-- (the word that it was used came a moment after the chance ended)
		if GetTime() - f.endedAt > AFTER_LATE then f.endedAt = nil
		else ShowAfterUse(mongoose, mongooseName or MONGOOSE_IDS[1], 5, f.endedSince or f.endedAt) end
	end
end

---------------------------------------------------------------------------
-- Raptor Strike: queued, waiting for your next melee swing
---------------------------------------------------------------------------
local RAPTOR_WINDOW = 3 -- (the pretend length while placing things)
local raptor = NewIcon({
	key = "raptor", frameName = "YaHTRaptorFrame", label = "Raptor",
	spellID = 2973, fallbackIcon = "Interface\\Icons\\Ability_MeleeDamage", window = RAPTOR_WINDOW,
})
local raptorWatch
local function CheckRaptor()
	local p = YaHT.db.profile
	local f = raptor.frame
	if not p.raptor or not p.lock then raptor:End() return end
	if f.previewUntil and GetTime() < f.previewUntil then return end -- "Preview all alerts" is showing it
	local queued = YaHT.RaptorQueued and YaHT.RaptorQueued() or false
	if not queued and AfterUseRuns(raptor) then return end -- (its cooldown after the strike: runs out by itself)
	if queued then
		if f.afterUse then f.proc = false end
		if not f.proc then
			-- its timer: the time left until your next swing, when the melee line knows it
			local now = GetTime()
			local m = YaHT.meleeFrame
			local s, d = m and m.swingStart, m and m.swingDur
			local left = (type(s) == "number" and type(d) == "number") and (s + d - now) or 0
			if left < 0.1 then left = (type(d) == "number" and d > 0) and d or RAPTOR_WINDOW end
			raptor:Start(false, now, left)
			if YaHT.debug then YaHT:Print(string.format("Raptor Strike queued (swing in %.1fs)", left)) end
		end
	elseif f.proc and p.raptorafter and ShowAfterUse(raptor, YaHT.GetSpellName(2973) or 2973, 6, f.procStart) then
		-- the strike landed: its cooldown shows now
		if YaHT.debug then YaHT:Print(string.format("Raptor Strike landed: cooldown %.1fs", f.cdEnd - GetTime())) end
	elseif f.proc then
		local since = f.procStart
		raptor:End()
		f.endedAt, f.endedSince = GetTime(), since
		if YaHT.debug then YaHT:Print("Raptor Strike no longer queued") end
	elseif f.endedAt and p.raptorafter then
		if GetTime() - f.endedAt > AFTER_LATE then f.endedAt = nil
		else ShowAfterUse(raptor, YaHT.GetSpellName(2973) or 2973, 6, f.endedSince or f.endedAt) end
	end
end

---------------------------------------------------------------------------
-- Quick Shots: +30% ranged attack speed for 12s (Deadly Aspects talent)
---------------------------------------------------------------------------
local QUICK_SHOTS_IDS = {6150} -- the Quick Shots buff (Classic's Improved Aspect of the Hawk)
local quick = NewIcon({
	key = "quickshots", frameName = "YaHTQuickShotsFrame", label = "QuickShots",
	spellID = QUICK_SHOTS_IDS[1], fallbackIcon = "Interface\\Icons\\Ability_Warrior_InnerRage", window = 12,
})

local function Readable(v)
	if IsSecret(v) or type(v) ~= "number" then return nil end
	return v
end

-- true + start, length, icon (each nil if hidden) / false / nil when the game
-- hides your buffs from addons.
local quickName -- looked up once
-- Is this buff Quick Shots? By its Classic spell number, its name, or (for a
-- new Forever version) "quick shot" anywhere in the name.
local function IsQuickShots(d)
	local id, name = d.spellId, d.name
	if not IsSecret(id) and id then
		for i = 1, #QUICK_SHOTS_IDS do if id == QUICK_SHOTS_IDS[i] then return true end end
	end
	if not IsSecret(name) and type(name) == "string" then
		quickName = quickName or YaHT.GetSpellName(QUICK_SHOTS_IDS[1]) or "Quick Shots"
		if name == quickName then return true end
		if name:lower():find("quick shot", 1, true) then return true end
	end
	return false
end

local quickFoundAs -- what the buff looked like when found (for the debug log)
local function ReadQuickShots()
	if not C_UnitAuras then return nil end
	local data, hidden = nil, false
	local function take(ok, d)
		if not ok or IsSecret(d) then hidden = true return false end
		if d then data = d return true end
		return false
	end
	-- 1. look through every buff you have
	if C_UnitAuras.GetAuraDataByIndex then
		for i = 1, 40 do
			local ok, d = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
			if not ok or IsSecret(d) then hidden = true break end
			if not d then break end
			if IsQuickShots(d) then data = d break end
			if IsSecret(d.spellId) and IsSecret(d.name) then hidden = true end
		end
	end
	-- 2. ask for it directly, by spell number, then by name
	if not data and C_UnitAuras.GetPlayerAuraBySpellID then
		for i = 1, #QUICK_SHOTS_IDS do
			if take(pcall(C_UnitAuras.GetPlayerAuraBySpellID, QUICK_SHOTS_IDS[i])) then break end
		end
	end
	if not data and C_UnitAuras.GetAuraDataBySpellName then
		-- in case Forever's buff has a new spell ID: look it up by name
		quickName = quickName or YaHT.GetSpellName(QUICK_SHOTS_IDS[1]) or "Quick Shots"
		take(pcall(C_UnitAuras.GetAuraDataBySpellName, "player", quickName, "HELPFUL"))
	end
	if data then
		quickFoundAs = string.format("%s, spell %s", tostring(not IsSecret(data.name) and data.name or "?"),
			tostring(not IsSecret(data.spellId) and data.spellId or "?"))
		local expires, length = Readable(data.expirationTime), Readable(data.duration)
		local icon = data.icon
		if IsSecret(icon) then icon = nil end
		local startedAt = (expires and length and length > 0) and (expires - length) or nil
		return true, startedAt, (length and length > 0) and length or nil, icon
	end
	if hidden then return nil end
	return false
end

local quickWatch
local quickHiddenSaid = false

-- Quick Shots from your shot speed. In combat the game hides your own buffs
-- from addons (Midnight rules), but not the time between Auto Shots, and
-- Quick Shots makes it 30% faster: a swing at ~77% of your normal time.
-- Rapid Fire (40%) and Berserking are cast spells, so they're recognised
-- and not mistaken for it.
local QS_LENGTH = 12
local QS_LATE = 4   -- found more than this long after it started: shown without its sound
local QS_SAME = 3   -- buff and shot speed can disagree by this much about when one proc started
local QS_RATIO = 1 / 1.3 -- swing time with Quick Shots, relative to normal
local RF_RATIO = 1 / 1.4 -- ... with Rapid Fire
local HASTE_SPELLS = {[3045] = "RAPID", [20554] = "OTHER", [26296] = "OTHER", [26297] = "OTHER"} -- Rapid Fire, Berserking
local HASTE_LENGTH = {RAPID = 15, OTHER = 15} -- Berserking lasts 15s in Forever
local speed = {base = nil, lastShot = nil, fast = false, fastStart = nil, rapidUntil = 0, otherUntil = 0}
YaHT.quickSpeed = speed

local QUICK_MIN, QUICK_MAX = 0.60, 0.86 -- a speed-up this big (and not Rapid Fire) counts as Quick Shots

-- Your normal shot speed has to be known BEFORE the first shot, or a Quick Shots that comes on
-- the very first shot after logging in (or a reload) is taken for your normal speed and never
-- shows. So it is read from the game while nothing is speeding you up (it can be read out of a
-- fight), and the last one learned is kept with the character.
local HASTED = {QS_RATIO, RF_RATIO, QS_RATIO * RF_RATIO}
local function SeedSpeed()
	if speed.fast or (quick and quick.frame and quick.frame.proc) then return end
	local now = GetTime()
	if now < speed.rapidUntil or now < speed.otherUntil then return end
	if UnitAffectingCombat then
		local ok, fighting = pcall(UnitAffectingCombat, "player")
		if not ok or IsSecret(fighting) or fighting then return end
	end
	if not UnitRangedDamage then return end
	local ok, s = pcall(UnitRangedDamage, "player")
	if ok and not IsSecret(s) and type(s) == "number" and s > 0.5 then speed.seed = s end
end

-- the first shot: is it your normal speed, or already a faster one?
local function FirstBase(duration)
	local char = YaHT.db and YaHT.db.char
	for _, known in ipairs({speed.seed or false, char and char.quickBase or false}) do
		if known then
			local r = duration / known
			if math.abs(r - 1) < 0.03 then return known end
			for _, h in ipairs(HASTED) do
				if math.abs(r - h) < 0.012 then return known end -- (this shot is already a fast one)
			end
		end
	end
	return duration
end

local function OnRangedSwing(duration)
	local now = GetTime()
	local previous = speed.lastShot
	speed.lastShot = now
	if type(duration) ~= "number" or duration <= 0 then return end
	local base = speed.base
	if not base then
		base = FirstBase(duration)
		speed.base = base
		if base == duration then return end
	end
	-- A shot slower than "normal" by exactly a speed-up's share: "normal" was learned while that
	-- speed-up was on. Take this one as the normal speed.
	for _, h in ipairs(HASTED) do
		if math.abs(duration / base - 1 / h) < 0.03 then
			base = duration
			speed.base = duration
			break
		end
	end
	-- Two measurements: the time the game gives for the next shot, and the
	-- real time since the last one. Only a speed-up can make shots come early
	-- (moving and casting only make them late), so long gaps are ignored.
	local r = duration / base
	local gap = previous and (now - previous) or nil
	local rGap = (gap and gap < base * 1.5) and gap / base or nil
	-- Once the game's number has shown a speed-up, it's trusted on its own
	-- (exact, no lag); until then the real gap between shots is used too.
	if r >= QUICK_MIN and r <= QUICK_MAX then speed.durationWorks = true end
	local fastest = r
	if not speed.durationWorks and rGap and rGap < r then fastest = rGap end
	if now < speed.otherUntil then return end -- an unknown speed-up (Berserking): don't guess
	local rapid = now < speed.rapidUntil
	local rel = rapid and fastest / RF_RATIO or fastest -- take Rapid Fire's part out
	local quickNow = rel >= QUICK_MIN and rel <= QUICK_MAX
	-- a Rapid Fire YaHT didn't see cast (exactly 40%) isn't Quick Shots
	if not rapid and math.abs(fastest - RF_RATIO) < 0.02 then quickNow = false end
	if r >= 0.95 and r <= 1.08 and (not rGap or rGap > 0.92) then
		speed.base = base * 0.7 + duration * 0.3 -- normal speed: keep learning it (gear changes)
		local char = YaHT.db and YaHT.db.char
		if char then char.quickBase = speed.base end
	end
	if quickNow then
		-- a fast shot after the 12 seconds ran out means it procced again
		if not speed.fast or (speed.fastStart and now - speed.fastStart > QS_LENGTH) then
			speed.fast = true
			speed.fromBuff = false
			speed.fastStart = previous or now -- it procced on the shot before this one
			-- (kept for the record: what made it count as Quick Shots)
			speed.why = string.format("next shot %.3fs = %.0f%% of normal %.3fs, real gap %s, by %s", duration, r * 100, base,
				gap and string.format("%.3fs", gap) or "-", fastest == r and "the game's number" or "the gap")
				if speed.eventHidden and now - speed.eventHidden < base * 2.5 then
					speed.why = speed.why .. string.format("; a hidden speed change came %.2fs before this shot", now - speed.eventHidden)
				else
					speed.why = speed.why .. "; no speed change was told before this shot"
				end
		end
		speed.lastQuick = now
	elseif rel >= 0.9 then
		speed.fast = false
	end
	if YaHT.debug and fastest < 0.95 then
		YaHT:Print(string.format("Quick Shots check: next shot %.3fs (%.0f%%), real gap %s, normal %.3fs%s -> %s",
			duration, r * 100, rGap and string.format("%.3fs (%.0f%%)", gap, rGap * 100) or "-", base,
			rapid and ", Rapid Fire up" or "", quickNow and "Quick Shots" or "not Quick Shots"))
	end
end

-- Sooner than the next shot: the game says when your ranged speed changes (UNIT_RANGEDDAMAGE).
-- In a fight, where the buff is hidden, the new speed is read a moment after that (so a Rapid
-- Fire or Berserking cast is known first). Readable: Quick Shots shows at once. Hidden: only
-- noted, to see whether the event could be used on its own.
function speed.OnEvent()
	local fighting = true
	if UnitAffectingCombat then
		local ok, f = pcall(UnitAffectingCombat, "player")
		if ok and not IsSecret(f) then fighting = f and true or false end
	end
	if fighting then speed.eventAt = GetTime() speed.pending = speed.eventAt end -- (out of a fight the buff itself can be read)
end
function speed.Check(now)
	if not speed.pending or now - speed.pending < 0.1 then return end
	local at = speed.pending
	speed.pending = nil
	if not UnitRangedDamage then return end
	local ok, s = pcall(UnitRangedDamage, "player")
	if not ok or IsSecret(s) or type(s) ~= "number" or s <= 0.5 then
		speed.eventHidden = at
		if not speed.hiddenSaid and YaHT.Record then
			speed.hiddenSaid = true
			YaHT:Record("proc", "your ranged speed changed in a fight, but the game hides the new speed")
		end
		return
	end
	speed.eventHidden = nil
	local char = YaHT.db and YaHT.db.char
	local base = speed.base or speed.seed or (char and char.quickBase)
	if not base or now < speed.otherUntil then return end
	local r = s / base
	local rapid = now < speed.rapidUntil
	local rel = rapid and r / RF_RATIO or r
	local quickNow = rel >= QUICK_MIN and rel <= QUICK_MAX
	if not rapid and math.abs(r - RF_RATIO) < 0.02 then quickNow = false end
	if quickNow and (not speed.fast or (speed.fastStart and now - speed.fastStart > QS_LENGTH)) then
		speed.fast, speed.fromBuff, speed.fastStart, speed.lastQuick = true, false, at, now
		speed.why = string.format("your ranged speed changed to %.3fs = %.0f%% of normal %.3fs, seen at once (before the next shot)", s, r * 100, base)
	end
end

local function OnHasteCast(spellID)
	local kind = HASTE_SPELLS[spellID]
	if not kind then return end
	local untilT = GetTime() + HASTE_LENGTH[kind]
	if kind == "RAPID" then speed.rapidUntil = untilT else speed.otherUntil = untilT end
end

local function CheckQuickShots()
	local p = YaHT.db.profile
	local f = quick.frame
	if not p.quickshots or not p.lock then quick:End() return end
	local now = GetTime()
	speed.Check(now)
	local active, startedAt, length, icon = ReadQuickShots()
	local source = "buff"
	if active == nil and YaHT.debug and not quickHiddenSaid then
		quickHiddenSaid = true
		YaHT:Print("Quick Shots: the game hides your buffs right now, following your shot speed instead")
	end
	if active and startedAt then
		-- Seen as a buff: the shot-speed side follows it, so the icon carries on (and stays quiet)
		-- when a fight starts and hides the buff again.
		speed.fast, speed.fastStart, speed.fromBuff = true, startedAt, true
	elseif active == false and speed.fromBuff then
		-- (your buffs can be read and it is not there: what was taken from the buff ends with it)
		speed.fast, speed.fromBuff = false, false
	end
	if not active then
		-- the buff can't be seen: go by shot speed
		if speed.fast and speed.fastStart and now - speed.fastStart < QS_LENGTH then
			active, startedAt, length, icon, source = true, speed.fastStart, QS_LENGTH, nil, "shot speed"
		elseif speed.fast then
			speed.fast = false -- its 12 seconds are over (and no new fast shot since)
		end
	end
	if active then
		if not f.proc then
			-- Found late (a fight hid it and no shot gave it away, then the fight ended): the icon
			-- shows what is left, but the sound would only say "it procced now", which is not true.
			local late = source == "buff" and startedAt and now - startedAt > QS_LATE
			quick:Start(false, startedAt, length, icon, late)
			f.procSource = source
			if YaHT.Record then
				YaHT:Record("proc", "Quick Shots on, from " .. source .. (source == "shot speed" and speed.why and (": " .. speed.why) or "")
					.. (late and string.format(" (found %.1fs late, no sound)", now - startedAt) or ""))
			end
			if YaHT.debug then
				YaHT:Print(string.format("Quick Shots on, from %s [%s] (%s)", source, source == "buff" and (quickFoundAs or "?") or "",
					length and string.format("%.1fs of %.0fs left", f.procStart + length - now, length) or "time hidden, assuming 12s"))
			end
		elseif startedAt and math.abs(startedAt - f.procStart) > 0.2 then
			-- A later start is a new proc: it sounds again, not only the first of a chain. But the
			-- same proc read the other way (by shot speed in a fight, as a buff out of one) starts
			-- at a slightly different moment: that only corrects the time, without a sound.
			local newer = startedAt - f.procStart
			local again = newer > 0.2 and (source == f.procSource or newer > QS_SAME)
			f.procStart, f.window = startedAt, length or QS_LENGTH
			f.procSource = source
			if again then
				quick:Chime()
				if YaHT.debug then YaHT:Print("Quick Shots refreshed") end
			end
		else
			f.procSource = source
		end
	elseif quick:End() and YaHT.debug then
		YaHT:Print(string.format("Quick Shots off after %.1fs", now - f.procStart))
	end
end

---------------------------------------------------------------------------
-- Quick Strikes: +30% melee attack speed for 12s. The same talent as Quick Shots (Deadly Aspects),
-- under Aspect of the Beast: your melee auto attacks can trigger it. Followed the same way: the
-- buff when the game shows it, and in a fight (where your buffs are hidden) your main hand's
-- swings coming 30% faster.
---------------------------------------------------------------------------
local strikes = NewIcon({
	key = "quickstrikes", frameName = "YaHTQuickStrikesFrame", label = "QuickStrikes",
	spellID = 1299446, fallbackIcon = "Interface\\Icons\\Ability_Mount_PinkTiger", window = 12, -- (Aspect of the Beast's picture until the buff's own is seen)
	on = function(p) return p.quickstrikes and StrikesKnown() end,
})
local strikeWatch
local strike = {base = nil, lastSwing = nil, fast = false, fastStart = nil}
YaHT.strikeSpeed = strike

-- true + start, length, icon / false / nil when the game hides your buffs. Found by its name (its
-- spell number on Forever is not known): "quick strike" anywhere in the name.
local function ReadStrikes()
	if not C_UnitAuras then return nil end
	local data, hidden = nil, false
	if C_UnitAuras.GetAuraDataByIndex then
		for i = 1, 40 do
			local ok, d = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
			if not ok or IsSecret(d) then hidden = true break end
			if not d then break end
			local name = d.name
			if not IsSecret(name) and type(name) == "string" and name:lower():find("quick strike", 1, true) then data = d break end
			if IsSecret(d.spellId) and IsSecret(d.name) then hidden = true end
		end
	end
	if not data and C_UnitAuras.GetAuraDataBySpellName then
		local ok, d = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", "Quick Strikes", "HELPFUL")
		if not ok or IsSecret(d) then hidden = true elseif d then data = d end
	end
	if data then
		local expires, length = Readable(data.expirationTime), Readable(data.duration)
		local icon = data.icon
		if IsSecret(icon) then icon = nil end
		local startedAt = (expires and length and length > 0) and (expires - length) or nil
		return true, startedAt, (length and length > 0) and length or nil, icon
	end
	if hidden then return nil end
	return false
end

-- your main hand's normal speed, read while nothing is known to speed it up (out of a fight)
local function SeedStrike()
	if strike.fast or (strikes.frame and strikes.frame.proc) then return end
	if GetTime() < speed.otherUntil then return end
	if UnitAffectingCombat then
		local ok, fighting = pcall(UnitAffectingCombat, "player")
		if not ok or IsSecret(fighting) or fighting then return end
	end
	if not UnitAttackSpeed then return end
	local ok, s = pcall(UnitAttackSpeed, "player")
	if ok and not IsSecret(s) and type(s) == "number" and s > 0.5 then strike.seed = s end
end

-- Quick Strikes needs Aspect of the Beast. When your aspect is known to be another one (or none), a
-- faster swing is some other speed-up. (Reported: "I see the aspect of the beast icon running down but
-- I don't have beast aspect on".) Not known at all: the swing is believed, as before.
local function NotBeast()
	local a = YaHT.aspectFrame and YaHT.aspectFrame.aspect
	return a ~= nil and a ~= "BEAST"
end
local function OnStrikeSwing(duration)
	local now = GetTime()
	local previous = strike.lastSwing
	strike.lastSwing = now
	if type(duration) ~= "number" or duration <= 0 then return end
	if now < speed.otherUntil then return end -- an unknown speed-up (Berserking): don't guess
	if now < speed.rapidUntil then return end -- (Forever's Rapid Fire speeds up melee too: not Quick Strikes, and not a new weapon)
	local char = YaHT.db and YaHT.db.char
	local base = strike.base
	if not base then
		-- the first swing: a speed known from before is believed only when this swing fits it
		base = duration
		for _, known in ipairs({strike.seed or false, char and char.strikeBase or false}) do
			if known then
				local r0 = duration / known
				if math.abs(r0 - 1) < 0.03 or math.abs(r0 - QS_RATIO) < 0.012 then base = known break end
			end
		end
		strike.base = base
		if base == duration then return end
	end
	local r = duration / base
	if math.abs(r - 1 / QS_RATIO) < 0.03 then
		-- slower than "normal" by exactly its share: "normal" was learned while it was on
		strike.base, strike.fast = duration, false
	elseif r >= 0.95 and r <= 1.08 then
		strike.base = base * 0.7 + duration * 0.3 -- normal speed: keep learning it
		if char then char.strikeBase = strike.base end
		strike.fast = false
	elseif math.abs(r - QS_RATIO) < 0.04 and NotBeast() then
		-- that fast, but not under Aspect of the Beast: not Quick Strikes (and not a new weapon either)
		strike.fast = false
		if not strike.saidOther then
			strike.saidOther = true
			if YaHT.Record then YaHT:Record("proc", string.format("a melee swing %.0f%% of normal without Aspect of the Beast (aspect %s): not Quick Strikes", r * 100, tostring(YaHT.aspectFrame.aspect))) end
		end
	elseif math.abs(r - QS_RATIO) < 0.04 then
		-- a fast swing after its 12 seconds ran out means it procced again
		if not strike.fast or (strike.fastStart and now - strike.fastStart > QS_LENGTH) then
			strike.fast, strike.fromBuff = true, false
			strike.fastStart = (previous and now - previous < base * 1.5) and previous or now -- (it procced on the swing before)
			strike.why = string.format("next swing %.3fs = %.0f%% of normal %.3fs", duration, r * 100, base)
		end
	else
		-- another weapon, or a speed-up that is not this one: a new normal speed
		strike.base, strike.fast = duration, false
	end
end

local function CheckStrikes()
	local p = YaHT.db.profile
	local f = strikes.frame
	if not p.quickstrikes or not p.lock then strikes:End() return end
	local now = GetTime()
	if f.previewUntil and now < f.previewUntil then return end -- "Preview all alerts" is showing it
	local active, startedAt, length, icon = ReadStrikes()
	local source = "buff"
	if active and startedAt then
		strike.fast, strike.fastStart, strike.fromBuff = true, startedAt, true
	elseif active == false and strike.fromBuff then
		strike.fast, strike.fromBuff = false, false
	end
	if not active then
		if strike.fast and strike.fastStart and now - strike.fastStart < QS_LENGTH then
			active, startedAt, length, icon, source = true, strike.fastStart, QS_LENGTH, nil, "swing speed"
		elseif strike.fast then
			strike.fast = false
		end
	end
	if active then
		if not f.proc then
			local late = source == "buff" and startedAt and now - startedAt > QS_LATE
			local char = YaHT.db.char
			if char and not char.strikesSeen then
				char.strikesSeen = true -- from now on its place in the row is kept for it
				YaHT:ApplyProcSettings()
			end
			strikes:Start(false, startedAt, length, icon, late)
			f.procSource = source
			if YaHT.Record then
				YaHT:Record("proc", "Quick Strikes on, from " .. source .. (source == "swing speed" and strike.why and (": " .. strike.why) or "")
					.. (late and string.format(" (found %.1fs late, no sound)", now - startedAt) or ""))
			end
		elseif startedAt and math.abs(startedAt - f.procStart) > 0.2 then
			local newer = startedAt - f.procStart
			local again = newer > 0.2 and (source == f.procSource or newer > QS_SAME)
			f.procStart, f.window = startedAt, length or QS_LENGTH
			f.procSource = source
			if again then strikes:Chime() end
		else
			f.procSource = source
		end
	else
		strikes:End()
	end
end

---------------------------------------------------------------------------
-- Rapid Fire and Elune's Light (the Night Elf active on Forever): buffs you
-- cast yourself. The game shows your casts even in combat, so these show the
-- moment you press them and are timed from the cast.
---------------------------------------------------------------------------
-- (small helpers of its own: the aspect section's come later in the file)
local function Open(v) if IsSecret(v) then return nil end return v end
local function SpellIcon(id)
	local get = C_Spell and C_Spell.GetSpellTexture
	if not get then return nil end
	local ok, t = pcall(get, id)
	if ok and t and not IsSecret(t) then return t end
end
local RAPID_FIRE_ID = 3045
local CAST_BUFF_LENGTH = 15
-- Racial actives of the races that can be Hunters in Forever (Human, Dwarf,
-- Night Elf, Orc, Tauren, Troll, Skyborne) that give you a buff worth timing
-- (Forever reworked several
-- and added new ones). Matched by Classic spell number or by name; seconds
-- are the known length, or nil = learned from the buff the first time it can
-- be read (out of combat), and remembered.
local RACIALS = {
	{name = "Elune's Light", length = 15},                        -- Night Elf (new in Forever)
	{name = "Blood Fury", ids = {20572, 23234}, length = 15},     -- Orc
	{name = "Berserking", ids = {20554, 26296, 26297}, length = 15}, -- Troll (15s in Forever)
	{name = "Stoneform", ids = {20594}, length = 8},             -- Dwarf
	{name = "Perception", ids = {20600}, length = 20},           -- Human
	-- (Tauren: Plainsrunning is always on, not something you press: it has its own part further down.)
	{name = "Skysight"},                                         -- Skyborne (new in Forever)
}
local RACIAL_GUESS = 10 -- seconds shown until a new racial's real length is learned
local rapid = NewIcon({
	key = "rapidfire", frameName = "YaHTRapidFireFrame", label = "RapidFire",
	spellID = RAPID_FIRE_ID, fallbackIcon = "Interface\\Icons\\Ability_Hunter_RunningShot", window = CAST_BUFF_LENGTH,
})
local BESTIAL_LENGTH = 18
local BESTIAL_COOLDOWN = 120 -- (used until the game says how long it really is)
local READY_SHOWN = 1.5      -- the icon stays this long after the cooldown ends, back in colour

-- Bestial Wrath's real cooldown, when the game will say (nil while it only shows the global cooldown)
local function BestialCooldown()
	if not (C_Spell and C_Spell.GetSpellCooldown) then return nil end
	local ok, info = pcall(C_Spell.GetSpellCooldown, BESTIAL_WRATH_ID)
	if not ok or type(info) ~= "table" or IsSecret(info) then return nil end
	local start, dur = Open(info.startTime), Open(info.duration)
	if type(start) == "number" and type(dur) == "number" and dur > 10 then return start, dur end
end
local bestial = NewIcon({
	key = "bestial", frameName = "YaHTBestialWrathFrame", label = "BestialWrath",
	spellID = BESTIAL_WRATH_ID, fallbackIcon = "Interface\\Icons\\Ability_Druid_FerociousBite", window = BESTIAL_LENGTH,
	cdAfter = true, -- its cooldown shows after its time, not during it
	on = function(p) return p.bestial and BestialKnown() end, -- (nothing to show a hunter who doesn't have it)
})
local racial = NewIcon({
	key = "racial", frameName = "YaHTRacialFrame", label = "Racial",
	spellID = nil, fallbackIcon = "Interface\\Icons\\Spell_Holy_ElunesGrace", window = CAST_BUFF_LENGTH,
})

---------------------------------------------------------------------------
-- Rapid Recuperation (Marksmanship talent, new in Forever; asked for on CurseForge). Your Serpent
-- Sting gives you 15 seconds in which your mana keeps coming back while you cast. Its icon shows for
-- those 15 seconds, from your Serpent Sting cast: the buff itself cannot be seen in a fight. Only
-- for a hunter who has the talent.
---------------------------------------------------------------------------
local RECUP_NAME = "Rapid Recuperation"
local RECUP_ID = 1223987
local RECUP_LENGTH = 15
local SERPENT_ID = 1978
local function RecupKnown()
	local char = YaHT.db and YaHT.db.char
	if char and char.recupSeen then return true end
	if InBook(RECUP_NAME) then return true end
	local ask = (type(IsPlayerSpell) == "function" and IsPlayerSpell) or nil
	if ask then
		local ok, has = pcall(ask, RECUP_ID)
		if ok and not IsSecret(has) and has then return true end
	end
	return false
end
YaHT.RecupKnown = RecupKnown
local recup = NewIcon({
	key = "recup", frameName = "YaHTRapidRecuperationFrame", label = "RapidRecuperation",
	spellID = RECUP_ID, fallbackIcon = "Interface\\Icons\\Ability_Hunter_RapidRegeneration", window = RECUP_LENGTH,
	on = function(p) return p.recup and RecupKnown() end, -- (nothing to show a hunter without the talent)
})
YaHT.recupIcon = recup
local function SerpentStung()
	local p = YaHT.db.profile
	if not p.recup or not RecupKnown() then return end
	recup:Start(false, GetTime(), RECUP_LENGTH)
	if YaHT.debug then YaHT:Print("Rapid Recuperation on (15s, from Serpent Sting)") end
end

---------------------------------------------------------------------------
-- Sniper Shot (Marksmanship, new in Forever; asked for: "something that tracks cooldown of sniper
-- shot"). When you fire it its icon shows: grey, with the clock sweep and the countdown, for its
-- cooldown (15 seconds); when it is ready again the icon is in colour for a moment, then goes.
---------------------------------------------------------------------------
local SNIPER_COOLDOWN = 15 -- (used when the game hides the real one)
local sniper = NewIcon({
	key = "sniper", frameName = "YaHTSniperShotFrame", label = "SniperShot",
	spellID = nil, fallbackIcon = "Interface\\Icons\\Ability_Hunter_SniperShot", window = SNIPER_COOLDOWN,
	on = function(p) return p.sniper and SniperKnown() end, -- (nothing to show a hunter who doesn't have it)
})
local function SniperUsed(spellID)
	local p = YaHT.db.profile
	if not castSeen.sniper then
		local had = SniperKnown()
		castSeen.sniper = true
		if not had then YaHT:ApplyProcSettings() end -- (its place in the row is kept from now on)
	end
	if not p.sniper then return end
	local now = GetTime()
	local s, d = ReadCooldown(spellID)
	local read = (s and s > 0 and d and d > 10) and true or false
	if not read then s, d = now, SNIPER_COOLDOWN end
	sniper:Start(false, s, d, SpellIcon(spellID), true)
	local f = sniper.frame
	f.afterUse, f.cdRead, f.spell, f.readySaid = true, read, spellID, nil
	f.cdStart, f.cdDur, f.cdEnd = s, d, s + d
	if YaHT.debug then YaHT:Print(string.format("Sniper Shot fired: cooldown %.1fs%s", s + d - now, read and "" or " (the usual length: the game hides the real one)")) end
end

-- which racial a cast is (its table entry), from its spell number or name
local racialByID, racialByName
local function WhichRacial(spellID, name)
	if not racialByID then
		racialByID, racialByName = {}, {}
		for _, r in ipairs(RACIALS) do
			racialByName[r.name] = r
			for _, id in ipairs(r.ids or {}) do
				racialByID[id] = r
				local localName = YaHT.GetSpellName(id) -- the name in your game's language
				if localName and not IsSecret(localName) then racialByName[localName] = r end
			end
		end
	end
	return racialByID[spellID] or (name and racialByName[name])
end

-- its length: known, learned earlier, or a guess for now
local function RacialLength(r)
	local learned = YaHT.db.global.racialLength
	return r.length or (learned and learned[r.name]) or RACIAL_GUESS
end

-- the buff can be read (out of combat): take its real length and remember it
local function LearnRacialLength(r, spellName)
	if r.length or not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return end
	local ok, d = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", spellName, "HELPFUL")
	if not ok or IsSecret(d) or type(d) ~= "table" then return end
	local length = Open(d.duration)
	if type(length) ~= "number" or length <= 0 then return end
	YaHT.db.global.racialLength = YaHT.db.global.racialLength or {}
	if YaHT.db.global.racialLength[r.name] ~= length then
		YaHT.db.global.racialLength[r.name] = length
		if YaHT.debug then YaHT:Print(string.format("%s lasts %.0fs (learned)", r.name, length)) end
	end
	return length
end

local castWatch
local function OnCast(spellID)
	spellID = Open(spellID)
	if not spellID then return end
	local p = YaHT.db.profile
	if not p.lock then return end
	local name = YaHT.GetSpellName(spellID)
	-- Raptor Strike landed / Mongoose Bite was used: their icons show the cooldown next (ShowAfterUse)
	if name then
		if name == YaHT.GetSpellName(2973) or name == "Raptor Strike" then raptor.frame.usedAt = GetTime() return end
		if name == YaHT.GetSpellName(MONGOOSE_IDS[1]) or name == "Mongoose Bite" then mongoose.frame.usedAt = GetTime() return end
		if name == SNIPER_NAME then SniperUsed(spellID) return end
		if spellID == SERPENT_ID or name == YaHT.GetSpellName(SERPENT_ID) or name == "Serpent Sting" then SerpentStung() return end
	end
	if spellID == BESTIAL_WRATH_ID or (name and (name == YaHT.GetSpellName(BESTIAL_WRATH_ID) or name == "Bestial Wrath")) then
		local char = YaHT.db.char
		if char and not char.bestialSeen then
			char.bestialSeen = true -- from now on its prime spot is kept for it
			YaHT:ApplyProcSettings()
		end
		if p.bestial then
			bestial:Start(false, GetTime(), BESTIAL_LENGTH, SpellIcon(spellID))
			local f = bestial.frame
			f.cdRead = nil
			if p.bestialcooldown then
				-- its cooldown runs from the cast; shown once the 18 seconds are over
				f.cdStart, f.cdDur = GetTime(), BESTIAL_COOLDOWN
				f.cdEnd = f.cdStart + f.cdDur
			end
			if YaHT.debug then YaHT:Print("Bestial Wrath on (18s)") end
		end
		return
	end
	if spellID == RAPID_FIRE_ID or (name and name == YaHT.GetSpellName(RAPID_FIRE_ID)) then
		if p.rapidfire then
			rapid:Start(false, GetTime(), CAST_BUFF_LENGTH)
			if YaHT.debug then YaHT:Print("Rapid Fire on (15s)") end
		end
		return
	end
	local r = WhichRacial(spellID, name)
	if r and p.racial then
		local length = RacialLength(r)
		racial:Start(false, GetTime(), length, SpellIcon(spellID))
		racial.current = {r = r, spellName = name or r.name, learning = not r.length}
		if YaHT.debug then YaHT:Print(string.format("%s on (%.0fs)", r.name, length)) end
	end
end

-- ends each one when its time is up (and learns a new racial's real length)
local function CheckCastBuffs()
	local now = GetTime()
	local cur = racial.current
	if racial.frame.proc and cur and cur.learning then
		local length = LearnRacialLength(cur.r, cur.spellName)
		if length then
			racial.frame.window = length
			cur.learning = false
		end
	end
	-- Bestial Wrath: the game's own word on its cooldown, as soon as it gives one
	local bf = bestial.frame
	if bf.proc and bf.cdEnd and not bf.cdRead then
		local start, dur = BestialCooldown()
		if start then
			bf.cdRead = true
			bf.cdStart, bf.cdDur, bf.cdEnd = start, dur, start + dur
			bf.drawnCD = nil -- (the clock sweep takes the real length)
		end
	end
	-- Sniper Shot: the game's own word on its cooldown as soon as it gives one; when the cooldown is
	-- over the icon is in colour for a moment (ready), then goes
	local sf = sniper.frame
	if sf.proc and sf.afterUse and sf.cdEnd then
		if not sf.cdRead then
			local s, d = ReadCooldown(sf.spell or SNIPER_NAME)
			if s and s > 0 and d and d > 10 then
				sf.cdRead = true
				sf.cdStart, sf.cdDur, sf.cdEnd = s, d, s + d
				sf.procStart, sf.window = s, d
				sf.drawnCD = nil
			end
		end
		if now >= sf.cdEnd then
			if not sf.readySaid then
				sf.readySaid = true
				sniper:Chime()
				if YaHT.debug then YaHT:Print("Sniper Shot ready") end
			end
			if now >= sf.cdEnd + READY_SHOWN then sniper:End() end
		end
	end
	if recup.frame and recup.frame.proc and now - recup.frame.procStart >= RECUP_LENGTH then recup:End() end
	for _, icon in ipairs({bestial, rapid, racial}) do
		local f = icon.frame
		-- (Bestial Wrath stays for its cooldown, and a moment longer to show it is ready again)
		local keep = icon == bestial and f.cdEnd and now < f.cdEnd + READY_SHOWN
		if f.proc and not keep and now - f.procStart >= (f.window or CAST_BUFF_LENGTH) then
			icon:End()
			if YaHT.debug then
				YaHT:Print((icon == racial and cur and cur.r.name or (icon == bestial and "Bestial Wrath" or "Rapid Fire")) .. " off")
			end
		end
	end
end

---------------------------------------------------------------------------
-- Trueshot Aura reminder (asked for: "trueshot aura only if its not up"). Its icon shows only while
-- you do NOT have the buff, and goes the moment it is on. The game hides your buffs in a fight, so
-- there it goes by what was seen before the fight and by your own cast.
---------------------------------------------------------------------------
local TRUESHOT_GRACE = 1.5   -- it must be missing this long before the reminder comes
local TRUESHOT_LONG = 1e7    -- (the reminder has no time of its own: its timer stays full)
local TRUESHOT_BUFFS = 40
local trueshot = NewIcon({
	key = "trueshot", frameName = "YaHTTrueshotFrame", label = "TrueshotAura",
	spellID = TRUESHOT_IDS[1], fallbackIcon = "Interface\\Icons\\Ability_TrueShot", window = 5,
	on = function(p) return p.trueshot and TrueshotKnown() end,
})
local aura = {} -- up: true / false / nil (not known yet); since: when it was first seen missing
local trueshotWatch

-- WHILE A BATTLEGROUND MATCH RUNS the game locks your buffs away from addons altogether, in and out of a
-- fight (seen in Alterac Valley: reading the list fails with "Auras cannot be accessed when secret", asking
-- by name answers "not on" whatever is on, and a buff change does not say which buff). What still shows:
-- the spells you cast, and that you died. So there the aspect and Trueshot Aura are followed by those two
-- alone, and the buffs are not asked for at all. What was last known is kept with your character, so
-- a /reload in the middle of a match does not lose it.
local saidLocked
local function AurasLocked()
	-- (the match itself running: 3. Before the gates open the buffs still read, so that does not count.
	-- Where the game has no such call, nothing is assumed: the read is tried and its failure says so.)
	local ask = C_PvP and C_PvP.GetActiveMatchState
	if type(ask) ~= "function" then return false end
	local ok, state = pcall(ask)
	local locked = ok and not IsSecret(state) and state == 3
	if locked and not saidLocked then
		saidLocked = true
		if YaHT.Record then YaHT:Record("aspect", "a match is running: the game locks your buffs away; going by your casts and deaths") end
	end
	return locked
end

-- The words above the reminder ("No Trueshot Aura", your own, or none): part of the icon, so they show and go with it
local function TrueshotWords()
	local f = trueshot.frame
	if not f or not f.CreateFontString then return end
	local words = YaHT.db.profile.trueshottext
	if words == nil or words == "No Trueshot Aura" then words = YaHT.L["No Trueshot Aura"] end
	if not f.words then
		if words == "" then return end
		f.words = f:CreateFontString(nil, "OVERLAY")
		f.words:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
		f.words:SetPoint("BOTTOM", f, "TOP", 0, 6)
		f.words:SetTextColor(1, 0.82, 0.35)
	end
	if f.wordsSaid ~= words then f.wordsSaid = words f.words:SetText(words) end
	f.words:SetShown(words ~= "")
end

-- true / false, or nil when the game will not say (a fight)
local function ReadTrueshot()
	if InCombatLockdown and InCombatLockdown() then return nil end
	if AurasLocked() then return nil end
	local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
	if not get then return nil end
	local mine = TrueshotName()
	local hidden = false
	for i = 1, TRUESHOT_BUFFS do
		local ok, d = pcall(get, "player", i, "HELPFUL")
		if not ok then hidden = true break end
		local id, name
		if IsSecret(d) then
			hidden = true -- (a hidden buff: look at the others)
		elseif type(d) ~= "table" then
			break
		else
			id, name = d.spellId, d.name
		end
		if IsSecret(d) then
			-- nothing to read
		elseif IsSecret(id) or IsSecret(name) then
			hidden = true
		else
			if type(name) == "string" and (name == mine or name == "Trueshot Aura") then return true end
			for _, rank in ipairs(TRUESHOT_IDS) do
				if id == rank then return true end
			end
		end
	end
	if not hidden then return false end
	-- some buffs are hidden and the aura was not among the rest: asked for by its name, a plain "it is on"
	-- counts; "not on" does not (in a battleground that answer came with the aura on). Otherwise not known.
	local byName = C_UnitAuras.GetAuraDataBySpellName
	if byName then
		for _, n in ipairs({mine, "Trueshot Aura"}) do
			if type(n) == "string" then
				local ok, d = pcall(byName, "player", n, "HELPFUL")
				if ok and not IsSecret(d) and d then return true end
			end
		end
	end
	return nil
end

local function PlayerIs(fn)
	if type(fn) ~= "function" then return false end
	local ok, v = pcall(fn, "player")
	return (ok and not IsSecret(v) and v) and true or false
end
-- Resting (a city, an inn) or on a flight path: only a plain yes counts. In a battleground the game can
-- hide these, and a hidden answer must never read as "yes" (it kept the no-aspect warning away in AV).
local saidRestHidden
-- (a battleground or a dungeon is never a city: whatever the game says about resting there is ignored)
local function InInstance()
	if type(IsInInstance) ~= "function" then return false end
	local ok, inside = pcall(IsInInstance)
	return ok and not IsSecret(inside) and inside == true
end
local function Resting()
	if type(IsResting) ~= "function" then return false end
	if InInstance() then return false end
	local ok, v = pcall(IsResting)
	if ok and IsSecret(v) and not saidRestHidden then
		saidRestHidden = true
		if YaHT.Record then YaHT:Record("aspect", "the game hides whether you are resting here: taken as not resting") end
	end
	return ok and not IsSecret(v) and v == true
end
local function Flying() return not InInstance() and PlayerIs(UnitOnTaxi) end
-- why a warning is being kept quiet, written to the record when it changes (to check against the real game)
local quietSaid = {}
local function SayQuiet(what, why)
	if quietSaid[what] == why then return end
	quietSaid[what] = why
	if YaHT.Record then YaHT:Record("aspect", what .. ": " .. (why or "not kept quiet")) end
end

local function CheckTrueshot()
	local p = YaHT.db.profile
	local f = trueshot.frame
	if not f then return end
	TrueshotWords()
	if not p.trueshot or not p.lock or not TrueshotKnown() then
		aura.since = nil
		trueshot:End()
		return
	end
	if f.previewUntil and GetTime() < f.previewUntil then return end -- "Preview all alerts" is showing it
	local now = GetTime()
	local up = ReadTrueshot()
	if up ~= nil and up ~= aura.up then
		aura.up = up
		if YaHT.debug then YaHT:Print("Trueshot Aura: " .. (up and "on" or "missing")) end
	end
	-- a /reload in a running match: go on with what was last known
	if aura.up == nil and AurasLocked() and YaHT.KeptSeen then
		local kept = YaHT.KeptSeen("trueshot")
		if kept ~= nil then aura.up = (kept == "on") end
	end
	if aura.up ~= nil and YaHT.KeepSeen then YaHT.KeepSeen("trueshot", aura.up and "on" or "off") end
	-- no reminder while dead or just after a loading screen (buffs come a moment late); and, each with its
	-- own switch, none on a flight path and none while resting (a city, an inn) out of a fight
	local fighting = InCombatLockdown and InCombatLockdown()
	local quiet = (p.trueshotflight ~= false and Flying())
		or (p.trueshotcity ~= false and not fighting and Resting())
	local missing = aura.up == false and not PlayerIs(UnitIsDeadOrGhost) and not quiet
		and not (aura.holdUntil and now < aura.holdUntil)
	if not missing then
		aura.since = nil
		trueshot:End()
		return
	end
	aura.since = aura.since or now
	if not f.proc and now - aura.since >= TRUESHOT_GRACE then
		trueshot:Start(false, now, TRUESHOT_LONG)
		if YaHT.Record then YaHT:Record("trueshot", "Trueshot Aura is not on: reminder shown") end
	end
end

---------------------------------------------------------------------------
-- Plainsrunning (Tauren, new in Forever; asked for on CurseForge). It is always on, not pressed: out of
-- a fight your run speed builds in stacks while you keep moving. The racial icon shows it, with its
-- stacks, for as long as you have it. Not in a fight or a running battleground: the game hides your
-- buffs there (and Plainsrunning does not work in a fight or an instance anyway).
---------------------------------------------------------------------------
local PLAINS_LONG = 1e7 -- (no time of its own: the icon's timer stays full)
local plains = {}
local function IsTauren()
	if type(UnitRace) ~= "function" then return false end
	local ok, _, race = pcall(UnitRace, "player")
	return ok and not IsSecret(race) and race == "Tauren"
end
-- on?, stacks, its picture; nil = cannot be told right now
local function ReadPlains()
	if (InCombatLockdown and InCombatLockdown()) or AurasLocked() then return nil end
	local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
	if not get then return nil end
	for i = 1, 40 do
		local ok, d = pcall(get, "player", i, "HELPFUL")
		if not ok then return nil end
		if not IsSecret(d) then
			if type(d) ~= "table" then break end
			local name = d.name
			if type(name) == "string" and not IsSecret(name) and name:lower():find("plainsrunning", 1, true) then
				local n, icon = d.applications, d.icon
				return true, (not IsSecret(n) and type(n) == "number") and n or 0, (not IsSecret(icon)) and icon or nil
			end
		end
	end
	return false
end
local function CheckPlains()
	local p = YaHT.db.profile
	local f = racial.frame
	if not f then return end
	local function gone()
		if plains.shown then plains.shown = nil f.timeless = nil racial:End() end
		if f.stacks then f.stacks:Hide() end
	end
	if plains.tauren == nil then plains.tauren = IsTauren() end
	if not plains.tauren or not p.racial or not p.lock then gone() return end
	if f.previewUntil and GetTime() < f.previewUntil then return end -- "Preview all alerts" is showing it
	local on, stacks, icon = ReadPlains()
	if not on then gone() return end
	if not plains.shown then
		plains.shown = true
		racial:Start(false, GetTime(), PLAINS_LONG, icon, true)
		if not plains.said then
			plains.said = true
			if YaHT.Record then YaHT:Record("proc", "Plainsrunning seen: shown on the racial icon, stacks " .. tostring(stacks)) end
		end
	end
	f.timeless = true
	-- its stacks: the number in the middle of the icon, where a timed icon has its seconds, and drawn
	-- above the icon's ring and shine (in a corner under them it could not be seen: CurseForge report)
	local on2 = f.textHolder or f
	if not f.stacks and on2.CreateFontString then
		f.stacks = on2:CreateFontString(nil, "OVERLAY")
		f.stacks:SetPoint("CENTER", f.holder or f, "CENTER", 0, 0)
		f.stacks:SetTextColor(1, 1, 1)
	end
	if f.stacks and f.stacksSize ~= (f.cdSize or 12) then
		f.stacksSize = f.cdSize or 12
		f.stacks:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", f.stacksSize, "OUTLINE")
	end
	if f.stacks then
		f.stacks:SetText(stacks > 0 and tostring(stacks) or "")
		f.stacks:SetShown(stacks > 0)
	end
end
YaHT.CheckPlains = CheckPlains
function YaHT.PlainsNewWorld() plains.tauren = IsTauren() end

---------------------------------------------------------------------------
-- Aspect badge: your current aspect as a small icon next to the bar. Quiet
-- while it's fine; red and pulsing when it's risky (Cheetah or Pack in a
-- fight: one hit dazes you; or no aspect at all); optionally a yellow hint
-- for the wrong one for what you're doing (Hawk in melee, Monkey at range).
---------------------------------------------------------------------------
local ASPECTS = { -- every aspect a Forever hunter may have, with all their Classic ranks
	{"HAWK", 13165, 14318, 14319, 14320, 14321, 14322, 25296}, {"MONKEY", 13163}, {"CHEETAH", 5118},
	{"PACK", 13159}, {"BEAST", 13161}, {"WILD", 20043, 20190}, {"VIPER", 34074}, {"DRAGONHAWK", 61846, 61847},
}
-- last resort for unknown spell numbers: the English word in the buff's name
-- (Dragonhawk before Hawk, since "Dragonhawk" contains "hawk")
local ASPECT_WORDS = {{"dragonhawk", "DRAGONHAWK"}, {"hawk", "HAWK"}, {"monkey", "MONKEY"}, {"cheetah", "CHEETAH"},
	{"pack", "PACK"}, {"beast", "BEAST"}, {"wild", "WILD"}, {"viper", "VIPER"}}
local NO_ASPECT_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local LEVEL_COLOR = {OK = {0.16, 0.14, 0.10}, HINT = {1, 0.8, 0.16}, DANGER = {1, 0.22, 0.16}}
local ASPECT_CHECK = 0.1 -- how often the badge re-judges while it's up
local NONE_GRACE = 0.5   -- "no aspect" must last this long before it warns
local MAX_BUFFS = 40

local aspectByID, aspectByName, aspectNames -- built once the game knows the names
local function BuildAspectLookup()
	if aspectByName and next(aspectByName) then return end
	aspectByID, aspectByName, aspectNames = {}, {}, {}
	for _, a in ipairs(ASPECTS) do
		for i = 2, #a do
			aspectByID[a[i]] = a[1]
			local name = YaHT.GetSpellName(a[i])
			if name and not IsSecret(name) and not aspectByName[name] then
				aspectByName[name] = a[1]
				aspectNames[#aspectNames + 1] = name
			end
		end
	end
end

local function Plain(v) if IsSecret(v) then return nil end return v end

-- which aspect a buff (or stance) is, from its spell number or its name
local function WhichAspect(spellID, name)
	spellID, name = Plain(spellID), Plain(name)
	if spellID and aspectByID[spellID] then return aspectByID[spellID] end
	if type(name) == "string" then
		if aspectByName[name] then return aspectByName[name] end
		local low = name:lower()
		if low:find("aspect", 1, true) then
			for _, w in ipairs(ASPECT_WORDS) do
				if low:find(w[1], 1, true) then return w[2] end
			end
		end
	end
	return nil
end

local function IconFor(icon, spellID, name)
	icon = Plain(icon)
	if icon then return icon end
	local get = C_Spell and C_Spell.GetSpellTexture
	if not get then return nil end
	local ok, t = pcall(get, Plain(spellID) or Plain(name))
	if ok and t and not IsSecret(t) then return t end
	return nil
end

-- For the debug log when nothing matched: what the game did show us.
local function DescribeBuffs()
	local seen = {}
	local byIndex = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
	if byIndex then
		for i = 1, MAX_BUFFS do
			local ok, d = pcall(byIndex, "player", i, "HELPFUL")
			if not ok or not d then break end
			if IsSecret(d) then seen[#seen + 1] = "(hidden)" break end
			seen[#seen + 1] = string.format("%s(%s)", tostring(Plain(d.name) or "?"), tostring(Plain(d.spellId) or "?"))
		end
	end
	local stances = {}
	if GetNumShapeshiftForms and GetShapeshiftFormInfo then
		local ok, n = pcall(GetNumShapeshiftForms)
		if ok and Plain(n) then
			for i = 1, n do
				local ok2, _, active, _, spellID = pcall(GetShapeshiftFormInfo, i)
				if ok2 then stances[#stances + 1] = string.format("%s%s", tostring(Plain(spellID) or "?"), Plain(active) and "*" or "") end
			end
		end
	end
	return string.format("buffs: %s | stances: %s", #seen > 0 and table.concat(seen, ", ") or "none",
		#stances > 0 and table.concat(stances, ", ") or "none")
end

-- The aspect you're in ("HAWK", ..., "NONE") and its icon, or nil if hidden.
-- Looks three ways, since Forever may differ from Classic: through all your
-- buffs, on the stance bar, and by each aspect's name.
-- Which of your buffs the aspect is: the game gives every buff a number of its own, and tells
-- addons which numbers were taken off you, even in a fight (where it hides what the buffs are). So an
-- aspect that is dropped in a fight (clicked off, /cancelaura, taken by something) can be noticed:
-- it is not a cast, and nothing else says so. Kept whenever the aspect can be read.
local aspectInstance
local function KeepInstance(d)
	local id = d and d.auraInstanceID
	if not IsSecret(id) and type(id) == "number" then aspectInstance = id end
end
local function ReadAspect()
	BuildAspectLookup()
	if AurasLocked() then return nil end
	local hidden = false
	-- 1. every buff you have
	local byIndex = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
	if byIndex then
		for i = 1, MAX_BUFFS do
			local ok, d = pcall(byIndex, "player", i, "HELPFUL")
			if not ok then hidden = true break end
			if IsSecret(d) then
				hidden = true -- (a hidden buff: yours may still come after it, so the look goes on)
			else
				if not d then break end
				local key = WhichAspect(d.spellId, d.name)
				if key then KeepInstance(d) return key, IconFor(d.icon, d.spellId, d.name) end
				if IsSecret(d.spellId) and IsSecret(d.name) then hidden = true end
			end
		end
	end
	-- 2. the stance bar
	if GetNumShapeshiftForms and GetShapeshiftFormInfo then
		local ok, n = pcall(GetNumShapeshiftForms)
		if ok and Plain(n) then
			for i = 1, n do
				local ok2, icon, active, _, spellID = pcall(GetShapeshiftFormInfo, i)
				if ok2 and Plain(active) then
					local name = Plain(spellID) and YaHT.GetSpellName(spellID)
					local key = WhichAspect(spellID, name)
					if key then return key, IconFor(icon, spellID, name) end
				end
			end
		end
	end
	-- 3. each aspect by name
	local get = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
	local named = (get and #aspectNames > 0) and true or false -- every aspect asked by name gave a plain answer
	if get then
		for _, name in ipairs(aspectNames) do
			local ok, d = pcall(get, "player", name, "HELPFUL")
			if not ok or IsSecret(d) then
				hidden = true
				named = false
			elseif d then
				KeepInstance(d)
				return aspectByName[name], IconFor(d.icon, d.spellId, name)
			end
		end
	elseif not byIndex then
		return nil
	end
	-- Some buffs are hidden (a fight; a battleground also out of one) and no aspect showed among the
	-- rest: not known. Asking by name cannot settle it: in a battleground it answered "not on" with the
	-- aspect on. What was last seen stands; a cast, the buff leaving, or dying (below) change it.
	if hidden then return nil end
	return "NONE"
end

local badge, aspectWatch
local ASPECT_NAMES = {HAWK = "Hawk", MONKEY = "Monkey", CHEETAH = "Cheetah", PACK = "Pack", BEAST = "Beast",
	WILD = "Wild", VIPER = "Viper", DRAGONHAWK = "Dragonhawk", NONE = "none"}

-- Should the badge show, and how: "OK", "HINT" or "DANGER" (nil = hidden)
local function AspectLevel(p)
	if not p.aspect then return nil end
	if not p.lock then return "OK" end -- unlocked: preview it
	if badge.previewUntil then
		if GetTime() < badge.previewUntil then return "DANGER" end -- "Preview all alerts": show the warning look
		badge.previewUntil = nil
	end
	-- a look at the no-aspect warning (after one of its settings changed): wherever you are, a city too
	if badge.nonePreviewUntil then
		if GetTime() < badge.nonePreviewUntil then return "HINT" end
		badge.nonePreviewUntil = nil
	end
	local fighting = aspectWatch.inCombat or (InCombatLockdown and InCombatLockdown())
	local shooting = YaHT.mainFrame and YaHT.mainFrame.shooting
	local engaged = fighting or shooting
	local a = badge.aspect
	if a ~= "NONE" then badge.noneSince = nil end
	SayQuiet("aspect read", a == nil and "not known: the game hides your buffs" or nil)
	if a == nil then return nil end -- the game hides it: show nothing rather than guess
	if a == "NONE" then
		SayQuiet("no-aspect switch", (not p.aspectwarnnone) and "the warning is switched off" or nil)
		-- no aspect at all: red in a fight; out of one, a yellow reminder whenever the
		-- badge would be showing (while shooting, or set to show always)
		if not p.aspectwarnnone then return nil end
		-- in a city or an inn (resting) and on a flight path nobody needs an aspect: quiet there, unless you are in a fight
		local why = not fighting and ((p.aspectnonecity ~= false and Resting() and "quiet, resting (a city or an inn)")
			or (p.aspectnoneflight ~= false and Flying() and "quiet, on a flight path")) or nil
		SayQuiet("no aspect", why)
		if why then
			badge.noneSince = nil
			return nil
		end
		local warn = fighting and "DANGER" or ((shooting or p.aspectwhen == "ALWAYS") and "HINT" or nil)
		if warn then
			-- Switching aspects can leave you without one for an instant (seen in
			-- game as a warning that came and went within a second): it only
			-- counts once it has lasted. Until then the badge just shows, quietly.
			local now = GetTime()
			badge.noneSince = badge.noneSince or now
			if now - badge.noneSince < NONE_GRACE then return "OK" end
		end
		return warn
	end
	local speed = a == "CHEETAH" or a == "PACK"
	-- Cheetah and Pack show any time, so you don't forget you're in them
	if p.aspectwhen ~= "ALWAYS" and not engaged and not (speed and p.aspectspeedalways) then return nil end
	if fighting and p.aspectwarnspeed and speed then return "DANGER" end
	if p.aspecthint and engaged then
		local pos = YaHT.meleeFrame and YaHT.meleeFrame.position
		if a == "HAWK" and pos == "MELEE" then return "HINT" end
		if a == "MONKEY" and shooting and pos and pos ~= "MELEE" then return "HINT" end
	end
	return "OK"
end

local function SetBadgeIcon()
	local tex = badge.iconTex
	if badge.aspect == nil then
		-- not known yet (or hidden): the preview shows Aspect of the Hawk's icon
		tex = IconFor(nil, 13165, YaHT.GetSpellName(13165))
	end
	if badge.aspect == "NONE" or not tex then tex = NO_ASPECT_ICON end
	if badge.drawnTex ~= tex then
		badge.drawnTex = tex
		badge.icon:SetTexture(tex)
	end
end

-- THE WARNING IN WORDS: "Pack On!" / "Cheetah On!", bouncing, for as long as the red warning for a
-- speed aspect lasts. Its own small frame, dragged while the bar is unlocked (a sample shows then).
local shout
local SHOUT_RED = {1, 0.25, 0.2}
local function ShoutText(key)
	local L = YaHT.L
	return key == "CHEETAH" and L["Cheetah On!"] or L["Pack On!"]
end
-- how a speed aspect asks for attention in a fight: "OFF", "WORDS", "ICON" or "BOTH"
local function SpeedAlert(p, key)
	if key == "PACK" then return p.aspectpackalert or "WORDS" end
	if key == "CHEETAH" then return p.aspectcheetahalert or "ICON" end
	return "OFF"
end
-- For Cheetah it is the badge itself that bounces: moved a little each frame along a smooth up-and-down
-- curve from where it stands (the game's own looping animation snapped back at the end of every loop),
-- and put back exactly when it stops.
local HOP_TIME = 0.6 -- seconds for one up and down
local HIT_TIME = 1.2 -- seconds the warning stays doubled and flashing after a hit
local NONE_GROW = 1.5 -- the no-aspect badge's size while it warns
local function BadgeRest(f)
	if f.bigK and f.bigK ~= 1 then
		f.bigK = 1
		f:SetScale(YaHT.db.profile.scale or 1)
	end
	if f.flashing then
		f.flashing = nil
		f.icon:SetVertexColor(1, 1, 1)
	end
	local base = f.hopBase
	if not base then return end
	f.hopBase = nil
	f:ClearAllPoints()
	f:SetPoint(base[1], base[2], base[3], base[4], base[5])
end
local function BadgeBounce(f, on)
	on = on and true or false
	if on == (f.bouncing or false) then return end
	f.bouncing = on
	f.hopT = 0
	if not on then BadgeRest(f) end
end
-- big: just hit. The badge is drawn at twice its size (its place is given in its own, now doubled,
-- measure: halved here so it grows where it stands) and its picture flashes red.
-- grow: a steady size while it bounces (the no-aspect warning: 1.3), without the flashing.
local function BadgeHop(f, elapsed, height, big, grow)
	if not f.hopBase then
		local point, rel, relPoint, x, y = f:GetPoint(1)
		if not point then return end
		f.hopBase = {point, rel, relPoint, x or 0, y or 0}
		f.hopT = 0
	end
	local k = big and 2 or (grow or 1)
	if (f.bigK or 1) ~= k then
		f.bigK = k
		f:SetScale((YaHT.db.profile.scale or 1) * k)
	end
	if big then
		f.flashing = true
		local dim = math.floor(GetTime() * 12) % 2 == 0
		f.icon:SetVertexColor(1, dim and 0.3 or 1, dim and 0.3 or 1)
	elseif f.flashing then
		f.flashing = nil
		f.icon:SetVertexColor(1, 1, 1)
	end
	f.hopT = (f.hopT or 0) + elapsed
	local base = f.hopBase
	local up = height * (0.5 - 0.5 * math.cos(TWO_PI * f.hopT / HOP_TIME))
	f:ClearAllPoints()
	f:SetPoint(base[1], base[2], base[3], base[4] / k, (base[5] + up) / k)
end
local function Shout(say)
	local f = shout
	if not f then return end
	if not say then f.say = nil f:Hide() return end
	if f.say ~= say then
		f.say = say
		f.t = 0
		f.text:SetText(say)
	end
	f:Show()
end
local function LayoutShout(p)
	local f = shout
	if not f then
		f = CreateFrame("Frame", "YaHTAspectShoutFrame", UIParent)
		shout = f
		YaHT.aspectShoutFrame = f
		f:SetFrameStrata("HIGH")
		f:SetClampedToScreen(true)
		f:SetMovable(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", function(self) self:StartMoving() end)
		f:SetScript("OnDragStop", function(self)
			self:StopMovingOrSizing()
			local q = YaHT.db.profile
			local _
			q.aspectshoutpoint, _, q.aspectshoutrelpoint, q.aspectshoutx, q.aspectshouty = self:GetPoint()
		end)
		local font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
		f.text = f:CreateFontString(nil, "OVERLAY")
		f.text:SetFont(font, 22, "OUTLINE")
		f.text:SetTextColor(SHOUT_RED[1], SHOUT_RED[2], SHOUT_RED[3])
		f.dragHint = f:CreateFontString(nil, "OVERLAY")
		f.dragHint:SetPoint("TOP", f, "BOTTOM", 0, -2)
		f.dragHint:SetFont(font, 11, "OUTLINE")
		f.dragHint:SetTextColor(0.8, 0.8, 0.8)
		f.dragHint:SetText(YaHT.L["Aspect warning (drag me)"])
		f.dragHint:Hide()
		f.t = 0
		-- the bounce: up and back down, like a ball, about twice a second
		f:SetScript("OnUpdate", function(self, elapsed)
			self.t = (self.t or 0) + elapsed
			-- just hit: twice the size, flashing red and white, for a moment
			local big = (self.hitUntil and GetTime() < self.hitUntil and not self.sample) and true or false
			if big ~= (self.big or false) then
				self.big = big
				local size = (self.size or 22) * (big and 2 or 1)
				if not self.text:SetFont(self.font or STANDARD_TEXT_FONT, size, "OUTLINE") then self.text:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE") end
				if not big then self.text:SetTextColor(SHOUT_RED[1], SHOUT_RED[2], SHOUT_RED[3]) end
			end
			if big then
				local white = math.floor(GetTime() * 12) % 2 == 0
				self.text:SetTextColor(1, white and 1 or SHOUT_RED[2], white and 1 or SHOUT_RED[3])
			end
			local up = math.abs(math.sin(self.t * math.pi / 0.45)) * (self.jump or 12) * (big and 2 or 1)
			self.text:ClearAllPoints()
			self.text:SetPoint("BOTTOM", self, "BOTTOM", 0, up)
		end)
		f:Hide()
	end
	local size = p.aspectshoutsize or 22
	local font = YaHT:GetMedia("font", p.font) or STANDARD_TEXT_FONT
	if not f.text:SetFont(font, size, "OUTLINE") then f.text:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE") end
	f.jump = math.max(6, size * 0.6)
	f.size, f.font, f.big = size, font, false
	f:SetSize(size * 9, size + f.jump + 4)
	f:ClearAllPoints()
	if p.aspectshoutpoint then
		f:SetPoint(p.aspectshoutpoint, UIParent, p.aspectshoutrelpoint, p.aspectshoutx, p.aspectshouty)
	else
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
	end
	local function words(v) return v == "WORDS" or v == "BOTH" end
	local on = p.aspect and (words(SpeedAlert(p, "PACK")) or words(SpeedAlert(p, "CHEETAH")))
	local placing = on and not p.lock
	f:EnableMouse(placing and true or false)
	f.dragHint:SetShown(placing and true or false)
	if placing then
		Shout(ShoutText("PACK")) -- a sample to drag
	elseif not on or f.sample then
		Shout(nil)
	end
	f.sample = placing or nil
end

local function BadgeUpdate(self, elapsed)
	local p = YaHT.db.profile
	self.judge = (self.judge or 0) - elapsed
	if self.judge <= 0 then
		self.judge = ASPECT_CHECK
		local level = AspectLevel(p)
		if level == "DANGER" and self.level ~= "DANGER" and p.aspectsound then
			YaHT:PlayChoice(p.aspectsoundkit, "WARNING")
		end
		self.level = level
		-- the words with it: only for a speed aspect in a fight (and in "Preview all alerts")
		if p.lock then
			-- each speed aspect its own way: words, the icon itself bouncing (and glowing harder), or both
			local how = level == "DANGER" and SpeedAlert(p, self.aspect) or "OFF"
			if level == "DANGER" and self.previewUntil then how = "WORDS" end -- ("Preview all alerts" shows the words)
			Shout((how == "WORDS" or how == "BOTH") and ShoutText(self.previewUntil and "PACK" or self.aspect) or nil)
			-- No aspect at all: a red question mark the size of a quiet badge is easy to overlook. It
			-- bounces, a third larger, with "No aspect" in small letters above it.
			local none = (p.aspectnonebig ~= false) and (self.aspect == "NONE" or self.nonePreviewUntil) and (level == "DANGER" or level == "HINT")
				and not self.previewUntil
			self.noneWarn = none or nil
			BadgeBounce(self, how == "ICON" or how == "BOTH" or none)
		end
		if not p.lock then self.noneWarn = nil end
		-- the saved record notes each real warning as it starts (not previews, and not the
		-- Hawk / Monkey hints, which come and go all fight long)
		if p.lock and not self.previewUntil then
			local warn
			if level == "DANGER" then
				warn = "red warning, aspect " .. (ASPECT_NAMES[self.aspect] or "unknown")
			elseif level == "HINT" and self.aspect == "NONE" then
				warn = "yellow reminder: no aspect"
			end
			if warn ~= self.recWarn then
				self.recWarn = warn
				if warn and YaHT.Record then YaHT:Record("aspect", warn) end
			end
		end
	end
	local level = self.level
	local want = level and 1 or 0
	local a = self.fade or 0
	if a < want then
		a = math.min(want, a + elapsed / FADE_IN)
	elseif a > want then
		a = math.max(want, a - elapsed / FADE_OUT)
	end
	self.fade = a
	if a <= 0 and want <= 0 then
		if p.lock then Shout(nil) end
		BadgeBounce(self, false)
		if self.noneText then self.noneText:Hide() end
		self:Hide() -- wakes again on the next aspect / combat / Auto Shot change
		return
	end
	local shown = level or self.lastLevel or "OK"
	self.lastLevel = shown
	local c = LEVEL_COLOR[shown]
	self.rim:SetVertexColor(c[1], c[2], c[3])
	self.polish.frame:SetVertexColor(c[1], c[2], c[3])
	self.rpolish.frame:SetVertexColor(c[1], c[2], c[3])
	if self.noneText then
		-- your own words, or none (an empty box); the usual ones are translated
		local words = p.aspectnonetext
		if words == nil or words == "No aspect" then words = YaHT.L["No aspect"] end
		if self.noneWords ~= words then self.noneWords = words self.noneText:SetText(words) end
		-- (while you place things, unlocked, the words show too: the badge itself stays still to be dragged)
		local placing = not p.lock and p.aspectwarnnone and p.aspectnonebig ~= false
		local say = ((self.noneWarn and shown ~= "OK") or placing) and words ~= ""
		self.noneText:SetShown(say and true or false)
		-- (the warning's colour, lightened: plain red letters this small were hard to read on dark ground)
		if say then self.noneText:SetTextColor(c[1] + (1 - c[1]) * 0.45, c[2] + (1 - c[2]) * 0.45, c[3] + (1 - c[3]) * 0.45) end
	end
	if shown == "OK" then
		self:SetAlpha(a * p.aspectalpha)
		self.icon:SetAlpha(1)
		self.halo:Hide()
	else
		-- warnings are always full strength, and pulse
		self.phase = (self.phase or 0) + elapsed
		local pulse = 0.5 + 0.5 * math.sin(TWO_PI * self.phase / 0.8)
		self:SetAlpha(a)
		self.icon:SetAlpha(0.65 + 0.35 * pulse)
		self.halo:SetVertexColor(c[1], c[2], c[3])
		self.halo:SetAlpha(self.bouncing and (0.7 + 0.3 * pulse) or (0.35 + 0.55 * pulse)) -- (a bouncing Cheetah glows harder)
		if self.bouncing then
			local big = p.aspecthit and self.hitUntil and GetTime() < self.hitUntil
			BadgeHop(self, elapsed, math.max(6, (p.aspectsize or 22) * 0.45), big, self.noneWarn and ((tonumber(p.aspectnonesize) or NONE_GROW * 100) / 100) or nil)
		end
		self.halo:Show()
	end
end

-- What was last known, kept with your character for a couple of minutes: a /reload in a running match
-- (where nothing can be read) picks it up again.
local KEEP_SECONDS = 180
local function Clock() return (time or GetServerTime or GetTime)() end -- (the clock on the wall: it runs on through a reload)
local function KeepSeen(what, value)
	local c = YaHT.db and YaHT.db.char
	if not c or value == nil then return end
	c.seen = c.seen or {}
	c.seen[what], c.seen[what .. "At"] = value, Clock()
end
local function KeptSeen(what)
	local c = YaHT.db and YaHT.db.char
	local s = c and c.seen
	if not s or s[what] == nil or type(s[what .. "At"]) ~= "number" then return nil end
	local age = Clock() - s[what .. "At"]
	if age < 0 or age > KEEP_SECONDS then return nil end
	return s[what]
end
YaHT.KeepSeen, YaHT.KeptSeen = KeepSeen, KeptSeen

local function CheckAspect()
	local key, icon = ReadAspect()
	if key == nil and badge.aspect == nil and AurasLocked() then
		local kept = KeptSeen("aspect")
		if kept and ASPECT_NAMES[kept] then
			badge.aspect, badge.iconTex = kept, nil
			if YaHT.Record then YaHT:Record("aspect", "after a reload in a match: going on with the aspect last known (" .. kept .. ")") end
		end
	end
	if key == nil then
		-- hidden (in combat): keep the aspect we last saw; casting one is still noticed
		if not badge.hidden and YaHT.debug then
			YaHT:Print("Aspect: the game hides your buffs right now, keeping " .. (ASPECT_NAMES[badge.aspect] or "unknown"))
		end
		badge.hidden = true
	else
		badge.hidden = false
		if key ~= badge.aspect and YaHT.debug then
			YaHT:Print("Aspect: " .. ASPECT_NAMES[key] .. (key == "NONE" and (" (" .. DescribeBuffs() .. ")") or ""))
		end
		badge.aspect, badge.iconTex = key, icon
	end
	KeepSeen("aspect", badge.aspect)
	SetBadgeIcon()
	badge.judge = 0 -- judge right away
	if AspectLevel(YaHT.db.profile) then badge:Show() end
end

local function ApplyAspect()
	if not badge then return end
	local p = YaHT.db.profile
	badge:SetScale(p.scale)
	local size = p.aspectsize
	badge:SetSize(size + 2, size + 2)
	badge.hopBase = nil -- (placed afresh: a bounce starts again from here)
	PlaceAroundBar(badge, p, "aspect")
	badge.rim:SetAllPoints(badge)
	badge.icon:SetSize(size, size)
	local polished = p.aspectpolish and true or false
	-- square or round: a round badge has a round rim, or (polished) a round frame
	local round = p.aspectshape == "CIRCLE"
	SizePolish(badge.polish, badge, size)
	ShowPolish(badge.polish, polished and not round)
	badge.rim:SetShown(not polished)
	badge.rim:SetTexture(round and (MEDIA .. "Disc") or WHITE)
	SetMasked(badge.icon, badge.mask, round)
	local RP = badge.rpolish
	for _, part in ipairs(ROUND_POLISH) do RP[part]:SetShown(round and polished) end
	RP.frame:SetSize(size + 2, size + 2)
	RP.shadow:SetSize((size + 2) * 1.62, (size + 2) * 1.62)
	RP.shadow:ClearAllPoints()
	RP.shadow:SetPoint("CENTER", badge, "CENTER", 0, -size * 0.06)
	local pad = math.max(6, size * 0.45)
	badge.halo:SetSize(size + 2 * pad, size + 2 * pad)
	badge.halo:SetTexture(p.aspectshape == "CIRCLE" and (MEDIA .. "Halo") or GLOW_TEX)
	if p.aspectshape == "CIRCLE" then badge.halo:SetSize((size + 2) * 1.7, (size + 2) * 1.7) end
	badge.judge = 0
	if not p.aspect then
		badge.fade = 0 badge:SetAlpha(0) badge:Hide()
	else
		badge:Show() -- judges itself on the next frame and hides if it isn't needed
	end
end

local function CreateBadge()
	local f = CreateFrame("Frame", "YaHTAspectFrame", UIParent)
	f:SetFrameStrata("MEDIUM")
	MakeDraggable(f, "aspect")
	-- "No aspect", very small, above the badge (only with the no-aspect warning)
	f.noneText = f:CreateFontString(nil, "OVERLAY")
	f.noneText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
	f.noneText:SetPoint("BOTTOM", f, "TOP", 0, 6) -- (clear of the badge's glow)
	f.noneText:SetText(YaHT.L["No aspect"])
	f.noneText:Hide()
	f.halo = f:CreateTexture(nil, "BACKGROUND", nil, -1)
	f.halo:SetTexture(GLOW_TEX)
	f.halo:SetBlendMode("ADD")
	f.halo:SetPoint("CENTER", f, "CENTER")
	f.halo:Hide()
	f.rim = f:CreateTexture(nil, "BORDER")
	f.rim:SetTexture(WHITE)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.icon:SetPoint("CENTER", f, "CENTER")
	f.polish = AddPolish(f, f.icon)
	f.mask = AddMask(f, f.icon)
	f.rpolish = AddRoundPolish(f, f.icon)
	f.fade = 0
	f:SetAlpha(0)
	f:Hide()
	f:SetScript("OnUpdate", function(self, elapsed)
		local ok, err = pcall(BadgeUpdate, self, elapsed)
		if not ok and YaHT.ReportError then YaHT.ReportError("AspectUpdate", err) end
	end)
	return f
end

-- /yaht buffs: every buff exactly as the game shows it to addons, and what
-- YaHT makes of it. Type it while Quick Shots (or an aspect) is up.
function YaHT:ReportBuffs()
	self:Print(DescribeBuffs())
	local active, _, length = ReadQuickShots()
	if active == nil then
		self:Print("Quick Shots: the game hides your buffs from addons right now")
	elseif active then
		self:Print(string.format("Quick Shots: found [%s]%s", quickFoundAs or "?", length and string.format(", lasts %.0fs", length) or ""))
	else
		self:Print("Quick Shots: not found")
	end
	local key = ReadAspect()
	self:Print("Aspect: " .. (key and ASPECT_NAMES[key] or "hidden by the game"))
end

-- "Preview all alerts" (Alerts page): every alert shows for a few seconds.
local PREVIEW_TIME = 6
-- A look at one warning for a few seconds, wherever you are: the options call these when its size or words change
function YaHT:PreviewNoAspect(sec)
	local p = self.db.profile
	if not badge or not p.aspect or not p.aspectwarnnone or not p.lock then return end
	badge.nonePreviewUntil = GetTime() + (sec or 5)
	badge.judge = 0
	badge:Show()
end
function YaHT:PreviewTrueshot(sec)
	local p = self.db.profile
	if not trueshot.frame or not trueshot.def.on(p) or not p.lock then return end
	local now = GetTime()
	if not trueshot.frame.proc then trueshot:Start(false, now, sec or 5, nil, true) end
	trueshot.frame.previewUntil = now + (sec or 5)
	if trueshotWatch then trueshotWatch:Show() end
end

function YaHT:PreviewAlerts()
	local now = GetTime()
	local p = self.db.profile
	for _, icon in ipairs({bestial, mongoose, quick, strikes, rapid, racial, raptor}) do
		if p[icon.key] and (icon ~= bestial or BestialKnown()) and (icon ~= strikes or StrikesKnown()) then
			icon:Start(false, now, PREVIEW_TIME)
			icon.frame.previewUntil = now + PREVIEW_TIME
		end
	end
	for _, icon in ipairs({sniper, trueshot, recup}) do
		if icon.def.on(p) then
			icon:Start(false, now, PREVIEW_TIME)
			icon.frame.previewUntil = now + PREVIEW_TIME
		end
	end
	if trueshotWatch then trueshotWatch:Show() end -- (the reminder comes back by itself afterwards, if it is due)
	if p.aspect and badge then
		badge.previewUntil = now + PREVIEW_TIME
		badge.judge = 0
		badge:Show()
	end
	if self.TestFeignAlert then self:TestFeignAlert() end
	if self.PreviewRange then self:PreviewRange(PREVIEW_TIME) end
	if self.PreviewPet then self:PreviewPet(PREVIEW_TIME) end
	if self.PreviewHawks then self:PreviewHawks(PREVIEW_TIME) end
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------
function YaHT:ApplyProcSettings()
	LayoutShout(self.db.profile)
	bestial:Apply()
	mongoose:Apply()
	quick:Apply()
	strikes:Apply()
	rapid:Apply()
	racial:Apply()
	raptor:Apply()
	sniper:Apply()
	recup:Apply()
	trueshot:Apply()
	if trueshotWatch then trueshotWatch:Show() end -- (look again: a setting may have changed)
	if YaHT.CheckPlains and racial.frame then pcall(YaHT.CheckPlains) end
	ApplyAspect()
end

function YaHT:InitProcs()
	-- Earlier 1.2 test builds had a separate look per proc icon: carry it over
	-- to the shared look (from Mongoose Bite, the first one), then drop the old
	-- per-icon settings (and the Elune's Light ones, now the racial alert).
	local p = self.db.profile
	for _, suffix in ipairs({"size", "alpha", "glow", "pulse", "sound"}) do
		for _, key in ipairs({"mongoose", "quickshots", "rapidfire", "racial", "elune"}) do
			local old = rawget(p, key .. suffix)
			if old ~= nil then
				-- (defaults are filled in at login, so "untouched" means "still the default")
				if key == "mongoose" and p["proc" .. suffix] == self.defaults.profile["proc" .. suffix] then p["proc" .. suffix] = old end
				p[key .. suffix] = nil
			end
		end
	end
	for _, k in ipairs({"elune", "elunepos", "eluneglowcolor", "elunepoint", "elunerelpoint", "elunex", "eluney"}) do
		if rawget(p, k) ~= nil then p[k] = nil end
	end

	self.mongooseFrame = mongoose:Create()
	self.quickShotsFrame = quick:Create()
	self.quickStrikesFrame = strikes:Create()

	mongooseWatch = NewWatcher("Mongoose", 0.1,
		{"SPELL_UPDATE_USABLE", "ACTIONBAR_UPDATE_USABLE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"},
		CheckMongoose,
		function() return Fighting(mongooseWatch) or mongoose.frame.proc end,
		function(event)
			if event == "PLAYER_REGEN_DISABLED" then mongooseWatch.inCombat = true
			elseif event == "PLAYER_REGEN_ENABLED" then mongooseWatch.inCombat = false end
		end)
	self.mongooseWatch = mongooseWatch

	-- Raptor Strike queued: the game says when what you have "on the way" changes; while it is queued
	-- (or in a fight) it is checked ten times a second, so the icon goes the moment the swing lands
	self.raptorFrame = raptor:Create()
	raptorWatch = NewWatcher("Raptor", 0.1,
		{"CURRENT_SPELL_CAST_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"},
		CheckRaptor,
		function() return Fighting(raptorWatch) or raptor.frame.proc end,
		function(event)
			if event == "PLAYER_REGEN_DISABLED" then raptorWatch.inCombat = true
			elseif event == "PLAYER_REGEN_ENABLED" then raptorWatch.inCombat = false end
		end,
		true)
	self.raptorWatch = raptorWatch

	-- buffs change rarely, so this one wakes on UNIT_AURA and only keeps
	-- polling while Quick Shots is up (to catch its end)
	quickWatch = NewWatcher("QuickShots", 0.2,
		{{"UNIT_AURA", "player"}, "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_SWING", {"UNIT_SPELLCAST_SUCCEEDED", "player"}, {"UNIT_RANGEDDAMAGE", "player"}},
		CheckQuickShots,
		function() return quick.frame.proc or speed.fast or speed.pending or (speed.lookUntil and GetTime() < speed.lookUntil) end,
		function(event, ...)
			if event ~= "PLAYER_SWING" and event ~= "PLAYER_REGEN_ENABLED" then SeedSpeed() end
			if event == "PLAYER_REGEN_ENABLED" then
				-- The fight is over and your buffs can be read again: look now (and for a moment
				-- more), not at whatever you happen to do next. (Reported: "I used Mend Pet and
				-- the Quick Shots sound went off".)
				speed.lookUntil = GetTime() + 1.5
			elseif event == "PLAYER_REGEN_DISABLED" then
				quickHiddenSaid = false
			elseif event == "UNIT_RANGEDDAMAGE" then
				speed.OnEvent()
			elseif event == "PLAYER_SWING" then
				local duration, swingType = ...
				if IsSecret(duration) or IsSecret(swingType) then return end
				local ranged = Enum and Enum.PlayerSwingType and Enum.PlayerSwingType.Ranged or 2
				if swingType == ranged then OnRangedSwing(duration) end
			elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
				local unit, _, spellID = ...
				if unit == "player" and not IsSecret(spellID) then OnHasteCast(spellID) end
			end
		end,
		true)
	self.quickShotsWatch = quickWatch

	-- Quick Strikes: the same, on your main hand's swings
	strikeWatch = NewWatcher("QuickStrikes", 0.2,
		{{"UNIT_AURA", "player"}, "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_SWING"},
		CheckStrikes,
		function() return strikes.frame.proc or strike.fast or (strike.lookUntil and GetTime() < strike.lookUntil) end,
		function(event, ...)
			if not YaHT.db.profile.quickstrikes then return end
			if event == "PLAYER_SWING" then
				local duration, swingType = ...
				if IsSecret(duration) or IsSecret(swingType) then return end
				local main = Enum and Enum.PlayerSwingType and Enum.PlayerSwingType.MainHand or 0
				if swingType == main then OnStrikeSwing(duration) end
			elseif event == "PLAYER_REGEN_ENABLED" then
				strike.lookUntil = GetTime() + 1.5 -- (your buffs can be read again: look now)
			else
				SeedStrike()
			end
		end,
		true)
	self.quickStrikesWatch = strikeWatch

	-- Rapid Fire / your racial: start on your cast, end when their time is up
	self.bestialFrame = bestial:Create()
	self.rapidFireFrame = rapid:Create()
	self.racialFrame = racial:Create()
	-- show your own race's icon (for the preview), if one of yours is in your spellbook
	for _, r in ipairs(RACIALS) do
		local get = C_Spell and C_Spell.GetSpellInfo
		local ok, info = false, nil
		if get then ok, info = pcall(get, r.name) end
		if ok and type(info) == "table" and not IsSecret(info) and Open(info.iconID) then
			racial.frame.icon:SetTexture(info.iconID)
			break
		end
	end
	-- Sniper Shot: started by your cast too (its picture from your spellbook, when it is there)
	self.sniperFrame = sniper:Create()
	self.recupFrame = YaHT.recupIcon:Create() -- (through YaHT: the setup function may only name 60 things from outside)
	do
		local get = C_Spell and C_Spell.GetSpellInfo
		local ok, info = false, nil
		if get then ok, info = pcall(get, SNIPER_NAME) end
		if ok and type(info) == "table" and not IsSecret(info) and Open(info.iconID) then
			sniper.frame.icon:SetTexture(info.iconID)
		end
	end
	castWatch = NewWatcher("CastBuffs", 0.2,
		{{"UNIT_SPELLCAST_SUCCEEDED", "player"}},
		CheckCastBuffs,
		function() return bestial.frame.proc or rapid.frame.proc or racial.frame.proc or sniper.frame.proc or YaHT.recupFrame.proc end,
		function(event, unit, _, spellID) if unit == "player" then OnCast(spellID) end end)
	self.castBuffWatch = castWatch

	-- Trueshot Aura reminder: looks when your buffs change, when a fight ends, when you come back to
	-- life; keeps looking only while the buff is missing and the reminder is not up yet
	self.trueshotFrame = trueshot:Create()
	trueshotWatch = NewWatcher("Trueshot", 0.5,
		{{"UNIT_AURA", "player"}, "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED",
			"PLAYER_TALENT_UPDATE", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_UPDATE_RESTING", {"UNIT_SPELLCAST_SUCCEEDED", "player"}},
		CheckTrueshot,
		function()
			local f = trueshot.frame
			if f.previewUntil then return true end
			local p = YaHT.db.profile
			if not p.trueshot or not p.lock or not TrueshotKnown() then return false end
			if aura.up == nil then return not (InCombatLockdown and InCombatLockdown()) end
			-- missing: keep looking, also while the reminder shows (you may walk into a city or take a flight)
			return aura.up == false
		end,
		function(event, ...)
			if event == "SPELLS_CHANGED" or event == "PLAYER_TALENT_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
				-- your spells may have changed: ask the spellbook again, and give or take the icons' places
				for k in pairs(bookKnown) do bookKnown[k] = nil end
				if event == "PLAYER_TALENT_UPDATE" then castSeen.sniper, castSeen.trueshot = nil, nil end
				if event == "PLAYER_ENTERING_WORLD" then aura.holdUntil = GetTime() + 3 end
				local now = (SniperKnown() and 1 or 0) + (TrueshotKnown() and 2 or 0) + (YaHT.RecupKnown() and 4 or 0)
				if now ~= aura.known then
					local first = aura.known == nil
					aura.known = now
					if not first or now > 0 then YaHT:ApplyProcSettings() end
				end
			elseif event == "PLAYER_DEAD" then
				-- you died: every buff is gone, the aura with them
				if aura.up ~= false then
					aura.up = false
					if YaHT.Record then YaHT:Record("trueshot", "you died: Trueshot Aura is off until you put it on") end
				end
			elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
				-- you cast it: the game shows that even in a fight, where it hides your buffs
				local unit, _, spellID = ...
				spellID = Open(spellID)
				if unit ~= "player" or not spellID then return end
				local name = YaHT.GetSpellName(spellID)
				local is = name and (name == TrueshotName() or name == "Trueshot Aura")
				for _, rank in ipairs(TRUESHOT_IDS) do if spellID == rank then is = true end end
				if is then
					castSeen.trueshot = true
					aura.up = true
					if YaHT.debug then YaHT:Print("Trueshot Aura cast") end
				end
			end
		end,
		true)
	self.trueshotWatch = trueshotWatch

	-- Plainsrunning: looked at whenever your buffs change, and when a fight starts or ends
	self.plainsWatch = NewWatcher("Plainsrunning", 0.5,
		{{"UNIT_AURA", "player"}, "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD"},
		YaHT.CheckPlains,
		function() return false end, -- nothing to poll: the game says when your buffs change
		function(event) if event == "PLAYER_ENTERING_WORLD" then YaHT.PlainsNewWorld() end end,
		true)

	-- aspect badge: re-reads your aspect only when your buffs change, and
	-- re-judges when a fight or Auto Shot starts or stops
	badge = CreateBadge()
	self.aspectFrame = badge
	aspectWatch = NewWatcher("Aspect", 1,
		{{"UNIT_AURA", "player"}, "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
			"START_AUTOREPEAT_SPELL", "STOP_AUTOREPEAT_SPELL", "PLAYER_ENTERING_WORLD", "PLAYER_DEAD", {"UNIT_SPELLCAST_SUCCEEDED", "player"},
			{"UNIT_COMBAT", "player"}},
		CheckAspect,
		function() return false end, -- nothing to poll: events are enough
		function(event, ...)
			if event == "UNIT_COMBAT" then
				-- you were hit with a speed aspect on, in a fight: the warning grows and flashes for a moment
				local unit, action = ...
				if unit == "player" and Plain(action) == "WOUND" and badge.level == "DANGER"
					and (badge.aspect == "PACK" or badge.aspect == "CHEETAH") and YaHT.db.profile.aspecthit then
					local untilWhen = GetTime() + HIT_TIME
					badge.hitUntil = untilWhen
					if shout then shout.hitUntil = untilWhen end
				end
			elseif event == "UNIT_AURA" then
				-- A buff was taken off you. If it is the one the aspect was, you have no aspect now
				-- (unless you are just changing it: a cast clears the number first, see below).
				local unit, info = ...
				if unit == "player" and type(info) == "table" and not IsSecret(info) then
					local gone = info.removedAuraInstanceIDs
					if type(gone) == "table" and not IsSecret(gone) and aspectInstance then
						for _, id in ipairs(gone) do
							if IsSecret(id) then
								if not badge.saidHidden then
									badge.saidHidden = true
									if YaHT.Record then YaHT:Record("aspect", "the game hides which buffs leave you in a fight: a dropped aspect cannot be seen") end
								end
								break
							elseif id == aspectInstance then
								aspectInstance = nil
								badge.aspect, badge.iconTex = "NONE", nil
								if YaHT.Record then YaHT:Record("aspect", "your aspect was dropped (seen by its buff leaving)") end
								if YaHT.debug then YaHT:Print("Aspect: dropped") end
								break
							end
						end
					end
					-- an aspect you just cast: the buff that arrives with it is the new one
					local came = info.addedAuras
					if badge.castAt and GetTime() - badge.castAt < 1.5 and type(came) == "table" and not IsSecret(came) then
						for _, a in ipairs(came) do
							if type(a) == "table" and not IsSecret(a) then
								local sid, id = a.spellId, a.auraInstanceID
								local known = not IsSecret(sid) and sid and WhichAspect(sid, YaHT.GetSpellName(sid))
								if (known or #came == 1) and not IsSecret(id) and type(id) == "number" then
									aspectInstance = id
									badge.castAt = nil
									break
								end
							end
						end
					end
				end
			elseif event == "PLAYER_DEAD" then
				-- you died: every buff is gone, your aspect with them (known even where the game hides buffs)
				if badge.aspect ~= "NONE" then
					aspectInstance = nil
					badge.aspect, badge.iconTex = "NONE", nil
					if YaHT.Record then YaHT:Record("aspect", "you died: no aspect until you put one on") end
				end
			elseif event == "PLAYER_REGEN_DISABLED" then aspectWatch.inCombat = true
			elseif event == "PLAYER_REGEN_ENABLED" then aspectWatch.inCombat = false
			elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
				-- you cast an aspect: the game shows that even when it hides buffs
				local unit, _, spellID = ...
				spellID = Plain(spellID)
				if unit ~= "player" or not spellID then return end
				BuildAspectLookup()
				local name = YaHT.GetSpellName(spellID)
				local key = WhichAspect(spellID, name)
				if key then
					if YaHT.debug and key ~= badge.aspect then YaHT:Print("Aspect cast: " .. ASPECT_NAMES[key]) end
					badge.aspect, badge.iconTex = key, IconFor(nil, spellID, name)
					-- (the old aspect's buff leaves now: that is a change, not a drop)
					aspectInstance, badge.castAt = nil, GetTime()
				end
			end
		end,
		true)
	self.aspectWatch = aspectWatch

	self:ApplyProcSettings()
end
