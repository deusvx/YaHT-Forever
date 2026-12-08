-- YaHT tracking wheel: a small button that shows what you are tracking. Click it
-- and the things you can track open around it as a pie, one piece each. Move the
-- mouse into the piece you want (the whole piece lights up) and on out of the
-- pie: that one is picked.
--
-- Forever keeps tracking in the minimap's own list (C_Minimap), the same list its
-- tracking button uses, so the wheel reads and sets that list. The game takes a
-- pick made by mouse movement alone (seen in game, 2026-11-24). When the game
-- refuses a pick (in flight, for one), nothing changes and the next one is tried
-- like any other: an earlier build gave up on mouse picks after one refusal, which
-- switched them off for the whole session after a single try on a gryphon.
if select(2,UnitClass("player")) ~= "HUNTER" then return end

local YaHT = YaHT
local L = YaHT.L

local function IsSecret(v)
	return issecretvalue and issecretvalue(v) or false
end
local function Plain(v) if IsSecret(v) then return nil end return v end
local function Try(obj, method, ...)
	if type(obj[method]) ~= "function" then return false end
	return (pcall(obj[method], obj, ...))
end

local MEDIA = "Interface\\AddOns\\YaHT\\media\\"
local NOTHING = "Interface\\Icons\\INV_Misc_Spyglass_03"  -- shown while you track nothing
local OPEN_TIME = 0.14    -- the pie opens this fast
local CLOSE_TIME = 0.1    -- and fades away this fast
local GLIDE = 0.09        -- a piece lights up (and its track grows) over this long
local GAP = 10
local GROW = 1.22         -- the track you are heading for is drawn this much bigger
local MAX_PIECES = 12     -- media has a piece of pie for 1 to 12 tracks ("Wedge<n>", pointing up)
local HOLE = 30 / 126     -- the hole in the middle of the pie (for the button), as a share of its radius
local PIE = {0.15, 0.15, 0.17, 0.72}        -- a piece of the pie: grey, see-through
local PIE_ACTIVE = {0.30, 0.25, 0.13, 0.76} -- the piece of what you track now: a breath of gold
local PIE_AIMED = {1, 0.90, 0.62, 0.50}     -- the piece you are heading for
local RIM, RIM_ACTIVE, RIM_AIMED = {0, 0, 0}, {0.72, 0.58, 0.24}, {1, 1, 1} -- (the gold is kept quiet)
local RING, RING_ACTIVE = {0.62, 0.52, 0.34}, {1, 0.80, 0.30} -- the polished look's ring: resting, and what you track
-- where the closed button sits among the game's windows
local LAYERS = {BACK = "LOW", MIDDLE = "MEDIUM", FRONT = "HIGH"}
local TEXT, TEXT_AIMED = {1, 1, 1}, {1, 0.90, 0.62}

local hub, wheel
local slices = {}

---------------------------------------------------------------------------
-- What the game tells us
---------------------------------------------------------------------------
-- The tracking list: {index, name, texture, active}. Spells only (Track Beasts,
-- Find Minerals...) unless "everything" is on, which adds the minimap's other filters.
local function Types()
	local list = {}
	local m = C_Minimap
	if not (m and type(m.GetNumTrackingTypes) == "function" and type(m.GetTrackingInfo) == "function") then return list end
	local ok, n = pcall(m.GetNumTrackingTypes)
	n = ok and Plain(n)
	if type(n) ~= "number" then return list end
	local all = YaHT.db.profile.trackerall
	for i = 1, n do
		local okI, info = pcall(m.GetTrackingInfo, i)
		if okI and type(info) == "table" then
			local name, kind = Plain(info.name), Plain(info.type)
			if type(name) == "string" and (all or kind == "spell") then
				list[#list + 1] = {index = i, name = name, texture = Plain(info.texture),
					active = Plain(info.active) and true or false, spell = kind == "spell", id = Plain(info.spellID)}
			end
		end
	end
	return list
end

-- What you track right now (a spell before a minimap filter), or nil
local function Current(list)
	local other
	for _, t in ipairs(list) do
		if t.active then
			if t.spell then return t end
			other = other or t
		end
	end
	return other
end

-- Improved Tracking (Survival, new in Forever): more damage to the kind of creature you track, so
-- tracking nothing wastes it. Have you put points in it? Asked from the talent trees by its name
-- (in another language: by its place, Survival's first row, second talent), or from your spells.
-- In a fight the game answers addons little: a "no" there does not count, what was known stands.
local IMPROVED = "Improved Tracking"
local IMPROVED_IDS = {24293, 24294, 24295} -- its number on Forever (the first is certain; the next two were its ranks in Classic)
local improved, improvedHow
local function Known(id)
	for _, fn in ipairs({IsPlayerSpell, IsSpellKnown}) do
		if type(fn) == "function" then
			local ok, known = pcall(fn, id)
			if ok and Plain(known) then return true end
		end
	end
	return false
end
local function SpellName(id)
	local get = C_Spell and C_Spell.GetSpellName
	if type(get) == "function" then local ok, n = pcall(get, id) if ok and type(Plain(n)) == "string" then return n end end
	if type(GetSpellInfo) == "function" then local ok, n = pcall(GetSpellInfo, id) if ok and type(Plain(n)) == "string" then return n end end
	return nil
end
-- Every way the game may tell it; each way's answer is kept in "seen" (shown by /yaht track)
local function AskImproved()
	local has, seen = false, {}
	local english = type(GetLocale) ~= "function" or GetLocale() == "enUS" or GetLocale() == "enGB"
	-- 1. the talent trees, the Classic way
	if type(GetNumTalentTabs) == "function" and type(GetNumTalents) == "function" and type(GetTalentInfo) == "function" then
		local okT, tabs = pcall(GetNumTalentTabs)
		tabs = okT and Plain(tabs)
		local found
		for tab = 1, type(tabs) == "number" and tabs or 0 do
			local okN, n = pcall(GetNumTalents, tab)
			n = okN and Plain(n)
			for i = 1, type(n) == "number" and n or 0 do
				local ok, name, _, tier, column, rank = pcall(GetTalentInfo, tab, i)
				if ok and type(name) == "table" then -- (a newer game hands back one table)
					local t = name
					name, tier, column, rank = t.name, t.tier or t.row, t.column, t.rank or t.currentRank
				end
				name, tier, column, rank = ok and Plain(name), Plain(tier), Plain(column), Plain(rank)
				if name == IMPROVED or (not english and tab == 3 and tier == 1 and column == 2) then
					found = tostring(rank) .. " points"
					if type(rank) == "number" and rank > 0 then has = true end
				end
			end
		end
		seen[#seen + 1] = "trees " .. tostring(tabs) .. ": " .. (found or "not in them")
	else
		seen[#seen + 1] = "trees: none"
	end
	-- 2. by its number, and by the number the game gives its name
	local ids = {}
	for _, id in ipairs(IMPROVED_IDS) do ids[#ids + 1] = id end
	local get = C_Spell and C_Spell.GetSpellInfo
	if type(get) == "function" then
		local ok, info = pcall(get, IMPROVED)
		local id = ok and type(info) == "table" and not IsSecret(info) and Plain(info.spellID)
		if type(id) == "number" then ids[#ids + 1] = id seen[#seen + 1] = "by name: spell " .. id .. " (mine)" has = true end
	end
	for _, id in ipairs(ids) do
		if Known(id) then has = true seen[#seen + 1] = "spell " .. id .. ": known" end
	end
	-- 3. the newer game's talent trees
	local CT, TR = C_ClassTalents, C_Traits
	if not has and CT and TR and type(CT.GetActiveConfigID) == "function" and type(TR.GetConfigInfo) == "function" then
		local okC, config = pcall(CT.GetActiveConfigID)
		config = okC and Plain(config)
		local nodesSeen, found = 0, nil
		if config then
			local okI, info = pcall(TR.GetConfigInfo, config)
			for _, tree in ipairs(okI and type(info) == "table" and type(info.treeIDs) == "table" and info.treeIDs or {}) do
				local okN, nodes = pcall(TR.GetTreeNodes, tree)
				for _, node in ipairs(okN and type(nodes) == "table" and nodes or {}) do
					nodesSeen = nodesSeen + 1
					local okD, ni = pcall(TR.GetNodeInfo, config, node)
					if okD and type(ni) == "table" then
						for _, entry in ipairs(type(ni.entryIDs) == "table" and ni.entryIDs or {}) do
							local okE, ei = pcall(TR.GetEntryInfo, config, entry)
							local def = okE and type(ei) == "table" and ei.definitionID
							local okF, di = false, nil
							if def then okF, di = pcall(TR.GetDefinitionInfo, def) end
							local spell = okF and type(di) == "table" and Plain(di.spellID)
							if type(spell) == "number" and (spell == IMPROVED_IDS[1] or SpellName(spell) == IMPROVED) then
								local rank = Plain(ni.activeRank) or Plain(ni.currentRank) or Plain(ni.ranksPurchased)
								found = "spell " .. spell .. ", " .. tostring(rank) .. " points"
								if type(rank) == "number" and rank > 0 then has = true end
							end
						end
					end
				end
			end
		end
		seen[#seen + 1] = "new trees (" .. tostring(config) .. ", " .. nodesSeen .. " talents): " .. (found or "not in them")
	end
	return has, table.concat(seen, "; ")
end
local function HasImproved()
	local ok, has, how = pcall(AskImproved)
	if not ok then has, how = false, "error: " .. tostring(has) end
	local fighting = (InCombatLockdown and InCombatLockdown()) and true or false
	if has or not fighting or improved == nil then
		improved, improvedHow = has, how
		local char = YaHT.db and YaHT.db.char
		if char then char.improvedTracking = (has and "yes: " or "no: ") .. how end -- (kept, to see why when it is wrong)
	end
	return improved
end

-- Is your target a boss? A skull-level or world boss, or anything you fight while the game says a
-- boss fight is on (a dungeon boss is not skull-level: it counts from the pull).
local encounter = false
-- The Dungeon Journal addon, when you have it, knows every dungeon boss by name (also the ones
-- that are only an elite of your own level): its list is read, never copied.
local journalNames
local function JournalBoss(name)
	if type(name) ~= "string" then return false end
	if not journalNames then
		local ns = _G.ForeverDungeonJournal_NS
		local levels = type(ns) == "table" and ns.BOSS_LEVELS
		if type(levels) ~= "table" then return false end -- (not installed, or not loaded yet: asked again next time)
		journalNames = {}
		for _, bosses in pairs(levels) do
			if type(bosses) == "table" then
				for boss in pairs(bosses) do if type(boss) == "string" then journalNames[boss] = true end end
			end
		end
	end
	return journalNames[name] and true or false
end
local function OnBoss(any) -- (any: every enemy you can attack counts)
	if type(UnitExists) ~= "function" then return false end
	local ok, there = pcall(UnitExists, "target")
	if not ok or not Plain(there) then return false end
	local okD, dead = pcall(UnitIsDead, "target")
	if okD and Plain(dead) then return false end
	if type(UnitCanAttack) == "function" then
		local okA, can = pcall(UnitCanAttack, "player", "target")
		if okA and not IsSecret(can) and not can then return false end
	end
	if any or encounter then return true end
	local okC, class = pcall(UnitClassification, "target")
	class = okC and Plain(class) or nil
	local okL, level = pcall(UnitLevel, "target")
	level = okL and Plain(level) or nil
	local how
	if class == "worldboss" then how = "world boss"
	elseif level == -1 then how = "skull level"
	end
	if not how and type(UnitIsBossMob) == "function" then
		local okB, boss = pcall(UnitIsBossMob, "target")
		if okB and Plain(boss) then how = "the game calls it a boss" end
	end
	if not how and type(UnitIsUnit) == "function" then -- (the game's own boss frames)
		for i = 1, 5 do
			local okU, same = pcall(UnitIsUnit, "target", "boss" .. i)
			if okU and Plain(same) then how = "boss frame " .. i break end
		end
	end
	if not how and type(UnitName) == "function" then
		local okN, name = pcall(UnitName, "target")
		if okN and JournalBoss(Plain(name)) then how = "in the Dungeon Journal's list" end
	end
	-- a dungeon boss is often only an elite a level or more above you (no skull, no boss fight told)
	if not how and (class == "elite" or class == "rareelite") and type(level) == "number" and type(IsInInstance) == "function" then
		local okI, inside, kind = pcall(IsInInstance)
		local okP, mine = pcall(UnitLevel, "player")
		mine = okP and Plain(mine) or nil
		if okI and Plain(inside) and (kind == "party" or kind == "raid") and type(mine) == "number" and level > mine then how = "elite above your level in a dungeon" end
	end
	-- (kept, to see why when it is wrong)
	local char = YaHT.db and YaHT.db.char
	if char then char.trackerTarget = (how and ("boss: " .. how) or "not a boss") .. "; class " .. tostring(class) .. ", level " .. tostring(level) end
	return how and true or false
end
-- The tracking that pays on each kind of creature (the game's English names for the kinds)
local KIND_TRACK = {
	Beast = {1494, "Track Beasts"}, Humanoid = {19883, "Track Humanoids"}, Undead = {19884, "Track Undead"},
	Elemental = {19880, "Track Elementals"}, Demon = {19878, "Track Demons"}, Giant = {19882, "Track Giants"},
	Dragonkin = {19879, "Track Dragonkin"},
}
-- Is Improved Tracking wasted on your target? Its kind is known: yes unless you track that kind.
-- Not known (the game hides it, or names it in another language): yes while you track nothing.
local function Wasted(list)
	local kind
	if type(UnitCreatureType) == "function" then
		local ok, k = pcall(UnitCreatureType, "target")
		if ok then kind = Plain(k) end
	end
	local want = type(kind) == "string" and KIND_TRACK[kind] or nil
	local any = false
	for _, t in ipairs(list) do
		if t.active and t.spell then
			any = true
			if want and (t.id == want[1] or t.name == want[2]) then return false end
		end
	end
	if want then return true, want[2] end
	return not any
end

local function Set(index, on)
	local m = C_Minimap
	if not (m and type(m.SetTracking) == "function") then return false end
	return (pcall(m.SetTracking, index, on and true or false))
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
-- A round icon: a disc behind it as its rim, the picture cut round by the game
-- (square where the game has no masks), and a soft light on its upper half.
local function Icon(parent, size)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b.rim = b:CreateTexture(nil, "BACKGROUND")
	b.rim:SetTexture(MEDIA .. "Disc")
	b.rim:SetPoint("TOPLEFT", b, "TOPLEFT", -1.5, 1.5)
	b.rim:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1.5, -1.5)
	b.rim:SetVertexColor(0, 0, 0)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints(b)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	if type(b.CreateMaskTexture) == "function" then
		local ok, mask = pcall(b.CreateMaskTexture, b)
		if ok and mask then
			Try(mask, "SetTexture", MEDIA .. "Disc", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			Try(mask, "SetAllPoints", b.icon)
			if Try(b.icon, "AddMaskTexture", mask) then b.mask = mask end
		end
	end
	b.gloss = b:CreateTexture(nil, "ARTWORK", nil, 1)
	b.gloss:SetTexture(MEDIA .. "Gloss")
	Try(b.gloss, "SetBlendMode", "ADD")
	b.gloss:SetAllPoints(b.icon)
	b.gloss:SetAlpha(0.5)
	-- the polished look, as on the hawk circles: a bevelled ring with fine edges and a shadow under it
	b.shadow = b:CreateTexture(nil, "BACKGROUND", nil, -3)
	b.shadow:SetTexture(MEDIA .. "Halo")
	b.shadow:SetVertexColor(0, 0, 0)
	b.shadow:SetAlpha(0.7)
	b.ring = b:CreateTexture(nil, "OVERLAY")
	b.ring:SetTexture(MEDIA .. "Ring")
	b.ring:SetAllPoints(b)
	b.line = b:CreateTexture(nil, "OVERLAY", nil, 1)
	b.line:SetTexture(MEDIA .. "RingLine")
	b.line:SetVertexColor(0, 0, 0)
	b.line:SetAllPoints(b)
	b.shadow:Hide() b.ring:Hide() b.line:Hide()
	return b
end

-- Sizes a button and gives it the standard or the polished look
local function Dress(b, size)
	local polished = YaHT.db.profile.trackerpolish and true or false
	b:SetSize(size, size)
	b.polished = polished
	b.icon:ClearAllPoints()
	if polished then
		b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.icon:SetSize(size * 0.78, size * 0.78) -- (the ring takes the rest)
		b.shadow:ClearAllPoints()
		b.shadow:SetPoint("CENTER", b, "CENTER", 0, -size * 0.06)
		b.shadow:SetSize(size * 1.62, size * 1.62)
	else
		b.icon:SetAllPoints(b)
	end
	if b.shine then b.shine:SetSize(size * 2.3, size * 2.3) end
	b.shadow:SetShown(polished)
	b.ring:SetShown(polished)
	b.line:SetShown(polished)
end

local function Mix(a, b, k)
	return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, (a[4] or 1) + ((b[4] or 1) - (a[4] or 1)) * k
end

-- A track and its piece of the pie, from "resting" (glow 0) to "heading for it" (glow 1)
local function Paint(s)
	local k = s.glow or 0
	local r, g, b = Mix(s.active and RIM_ACTIVE or RIM, RIM_AIMED, k)
	if s.polished then
		-- the ring carries the colour; the disc behind the icon stays dark
		s.rim:SetVertexColor(0, 0, 0)
		r, g, b = Mix(s.active and RING_ACTIVE or RING, RIM_AIMED, k)
		s.ring:SetVertexColor(r, g, b)
	else
		s.rim:SetVertexColor(r, g, b)
	end
	if s.piece then
		-- (a texture has one alpha: SetAlpha would overwrite this one, so the pie's fade-in is part of it)
		local a
		r, g, b, a = Mix(s.active and PIE_ACTIVE or PIE, PIE_AIMED, k)
		s.piece:SetVertexColor(r, g, b, a * (s.fade or 1))
	end
end

local function Refresh()
	if not hub then return end
	local list = Types()
	local now = Current(list)
	hub.icon:SetTexture(now and now.texture or NOTHING)
	hub.icon:SetDesaturated(not now)
	if hub.polished then
		local c = now and RING_ACTIVE or RING
		hub.rim:SetVertexColor(0, 0, 0)
		hub.ring:SetVertexColor(c[1], c[2], c[3])
	else
		local c = now and RIM_ACTIVE or RIM
		hub.rim:SetVertexColor(c[1], c[2], c[3])
	end
	hub.current = now and now.name or nil
	-- Improved Tracking and no tracking spell on: the button shines until you pick one
	-- (on a boss: while you do not track its kind. Set to "any target": the same on every enemy, and with no target whenever you track nothing)
	local mode = YaHT.db.profile.trackershine
	if mode == true then mode = "BOSS" end
	local shine, want = false, nil
	if (mode == "BOSS" or mode == "ALWAYS") and #list > 0 and HasImproved() then
		if OnBoss(mode == "ALWAYS") then shine, want = Wasted(list) end
		if not shine then -- tracking nothing at all wastes it anywhere, boss or not
			shine = true
			for _, t in ipairs(list) do if t.active and t.spell then shine = false end end
		end
	end
	hub.want = shine and want or nil -- (the tracking that would pay on this boss, where known)
	if shine ~= hub.shining then
		hub.shining = shine
		hub.shine:SetShown(shine)
		hub.shineAt = 0
	end
	for _, s in ipairs(slices) do
		s.active = false
		for _, t in ipairs(list) do
			if t.index == s.index then s.active = t.active end
		end
		Paint(s)
	end
end

-- Closes the pie (it fades away; at once when told to)
local function Close(atOnce)
	if not wheel or not wheel:IsShown() then return end
	wheel.open = false
	if wheel.aimed then wheel.aimed.lit = false end
	wheel.aimed = nil
	if atOnce then
		wheel:Hide()
		hub.layer = hub.rest or "LOW" hub:SetFrameStrata(hub.layer)
	else
		wheel.closingAt = wheel.closingAt or GetTime()
	end
end

-- byClick: a real click on a track (the game always takes that)
local function Pick(s, byClick)
	if byClick and s.active then
		Set(s.index, false) -- a click on the one you track switches it off
	elseif not s.active then
		Set(s.index, true)
	end
	Close()
	Refresh()
end

-- how far from the middle the tracks sit
local function Radius(n, size)
	return math.max(size * 2.1, n * (size + GAP) / (2 * math.pi) * 1.2)
end

local function Open()
	local p = YaHT.db.profile
	local list = Types()
	if #list == 0 then
		YaHT:Print(L["Nothing to track yet: the game lists no tracking for this character."])
		return
	end
	local size = p.trackersize
	for i, t in ipairs(list) do
		local s = slices[i]
		if not s then
			s = Icon(wheel, size)
			s.piece = wheel:CreateTexture(nil, "BACKGROUND")
			s.piece:SetPoint("CENTER", hub, "CENTER", 0, 0)
			s:RegisterForClicks("LeftButtonUp")
			s:SetScript("OnClick", function(self) if wheel.open then Pick(self, true) end end)
			slices[i] = s
		end
		s.index, s.name, s.active, s.lit, s.glow, s.fade = t.index, t.name, t.active, false, 0, 0
		s.angle = (i - 1) / #list * 2 * math.pi -- the first one on top, then clockwise
		-- its piece of the pie: the picture points up, turned to where this track sits
		s.piece:SetTexture(MEDIA .. "Wedge" .. math.min(#list, MAX_PIECES))
		Try(s.piece, "SetRotation", -s.angle)
		s.piece:Show()
		s.icon:SetTexture(t.texture or NOTHING)
		Paint(s)
		s:Show()
	end
	for i = #list + 1, #slices do slices[i]:Hide() slices[i].piece:Hide() end
	wheel.count, wheel.radius = #list, Radius(#list, size)
	wheel.edge = wheel.radius + size * 1.3 -- the pie's edge: past it, the track you headed for is picked
	wheel.openedAt, wheel.closingAt, wheel.open = GetTime(), nil, true
	wheel.aimed = nil
	wheel.label:ClearAllPoints() -- the name sits under the pie, clear of the tracks
	wheel.label:SetPoint("TOP", hub, "CENTER", 0, -wheel.edge - 8)
	wheel.label:SetText(hub.want or hub.current or L["No tracking"]) -- (shining on a boss: the one to pick)
	wheel.label:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
	hub.layer = "DIALOG" hub:SetFrameStrata("DIALOG") -- in front while its pie is open, so a click in the middle closes it
	wheel:SetAlpha(1)
	wheel:Show()
end

-- Which track the mouse is heading for (nil while it is still in the middle), and how far out it is
local function Aim(self)
	local x, y = GetCursorPosition()
	local cx, cy = hub:GetCenter()
	local scale = hub:GetEffectiveScale()
	if not (x and cx and scale and scale > 0) then return nil, 0 end
	local dx, dy = x / scale - cx, y / scale - cy
	local far = math.sqrt(dx * dx + dy * dy)
	if far < self.edge * HOLE then return nil, far end -- still on the button in the middle
	local turn = math.atan2(dx, dy) -- 0 = straight up, growing clockwise, like the tracks are laid out
	if turn < 0 then turn = turn + 2 * math.pi end
	local i = math.floor(turn / (2 * math.pi / self.count) + 0.5) % self.count + 1
	return slices[i], far
end

local function Step(self, elapsed)
	local now = GetTime()
	-- fading away
	if self.closingAt then
		local left = 1 - (now - self.closingAt) / CLOSE_TIME
		if left <= 0 then
			self.closingAt = nil
			self:Hide()
			hub.layer = hub.rest or "LOW" hub:SetFrameStrata(hub.layer)
		else
			self:SetAlpha(left)
		end
		return
	end
	local p = YaHT.db.profile
	local size = p.trackersize
	-- the pie opens from the middle
	local t = math.min(1, (now - self.openedAt) / OPEN_TIME)
	local ease = 1 - (1 - t) * (1 - t)
	local r = self.radius * ease
	local aimed, far = Aim(self)
	if aimed ~= self.aimed then
		if self.aimed then self.aimed.lit = false end
		if aimed then aimed.lit = true end
		self.aimed = aimed
		self.label:SetText(aimed and aimed.name or hub.current or L["No tracking"])
		local c = aimed and TEXT_AIMED or TEXT
		self.label:SetTextColor(c[1], c[2], c[3])
	end
	local step = math.min(1, (elapsed or 0.016) / GLIDE)
	for i = 1, self.count do
		local s = slices[i]
		-- the light glides on and off instead of jumping
		local goal = s.lit and 1 or 0
		if s.glow ~= goal or s.fade ~= t then
			if s.glow ~= goal then
				s.glow = s.glow + (goal - s.glow) * step
				if math.abs(goal - s.glow) < 0.02 then s.glow = goal end
			end
			s.fade = t
			Paint(s)
		end
		local big = size * (1 + (GROW - 1) * s.glow)
		if s.dressed ~= big or s.polished ~= (p.trackerpolish and true or false) then
			s.dressed = big
			Dress(s, big)
			Paint(s)
		end
		s:ClearAllPoints()
		s:SetPoint("CENTER", hub, "CENTER", math.sin(s.angle) * r, math.cos(s.angle) * r)
		s:SetAlpha(t)
		s.piece:SetSize(self.edge * 2 * ease, self.edge * 2 * ease)
	end
	-- out of the pie: the one you headed for is picked (or, set to clicks, the wheel just closes)
	if t >= 1 and far > self.edge then
		if aimed and p.trackerpick ~= "CLICK" then
			Pick(aimed, false)
		else
			Close()
		end
	end
end


---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------
function YaHT:ApplyTrackerSettings()
	if not hub then return end
	local p = self.db.profile
	Dress(hub, p.trackersize)
	for _, s in ipairs(slices) do s.dressed = nil end -- (drawn again in the look that is set now)
	-- its place among the game's windows while it is closed (open, it is always in front)
	hub.rest = LAYERS[p.trackerlayer] or "LOW"
	if not (wheel and wheel:IsShown()) then hub.layer = hub.rest hub:SetFrameStrata(hub.rest) end
	hub:ClearAllPoints()
	if p.trackerpoint then
		hub:SetPoint(p.trackerpoint, UIParent, p.trackerrelpoint, p.trackerx, p.trackery)
	else
		hub:SetPoint("CENTER", UIParent, "CENTER", -230, -350)
	end
	hub:SetMovable(not p.lock)
	hub.dragHint:SetShown(not p.lock and p.tracker)
	Close(true)
	hub:SetShown(p.tracker and true or false)
	Refresh()
end

-- /yaht track: what YaHT sees of the game's tracking list
function YaHT:ReportTracker()
	local all = self.db.profile.trackerall
	self.db.profile.trackerall = true
	local list = Types()
	self.db.profile.trackerall = all
	if #list == 0 then
		self:Print("Tracking: the game lists nothing (no tracking list on this client, or nothing learned).")
	end
	for _, t in ipairs(list) do
		self:Print(string.format("Tracking %d: %s%s%s", t.index, t.name, t.spell and " (spell)" or "", t.active and " - ON" or ""))
	end
	-- (last, so a long list does not push these two lines out of the chat window)
	HasImproved()
	self:Print("Improved Tracking: " .. (improved and "yes" or "no") .. " (" .. tostring(improvedHow) .. ")" .. (hub and hub.shining and " - the button shines" or ""))
	local kind = "?"
	if type(UnitCreatureType) == "function" then
		local ok, k = pcall(UnitCreatureType, "target")
		kind = not ok and "error" or IsSecret(k) and "hidden" or tostring(k)
	end
	self:Print("Target: " .. (OnBoss() and "a boss" or "not a boss") .. ", kind " .. kind .. (encounter and ", boss fight on" or ""))
end

function YaHT:InitTracker()
	hub = Icon(UIParent, 36)
	hub.layer = "LOW" hub:SetFrameStrata("LOW") -- behind your bags and other windows while it is closed
	hub:SetClampedToScreen(true)
	hub:RegisterForClicks("LeftButtonUp")
	hub:RegisterForDrag("LeftButton")
	hub:SetScript("OnDragStart", function(self)
		if YaHT.db.profile.lock then return end
		Close(true)
		self:StartMoving()
	end)
	hub:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p = YaHT.db.profile
		local _
		p.trackerpoint, _, p.trackerrelpoint, p.trackerx, p.trackery = self:GetPoint()
	end)
	hub:SetScript("OnClick", function()
		if wheel.open then Close() else Open() end
	end)
	hub.dragHint = hub:CreateFontString(nil, "OVERLAY")
	hub.dragHint:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
	hub.dragHint:SetPoint("TOP", hub, "BOTTOM", 0, -4)
	hub.dragHint:SetTextColor(0.8, 0.8, 0.8)
	hub.dragHint:SetText(L["Tracking wheel (drag me)"])
	hub.dragHint:Hide()
	-- the shine: a gold light behind the button that breathes (see Refresh for when)
	hub.shine = hub:CreateTexture(nil, "BACKGROUND", nil, -2)
	hub.shine:SetTexture(MEDIA .. "Halo")
	Try(hub.shine, "SetBlendMode", "ADD")
	hub.shine:SetVertexColor(1, 0.80, 0.30)
	hub.shine:SetPoint("CENTER", hub, "CENTER", 0, 0)
	hub.shine:Hide()
	hub.shining, hub.shineAt = false, 0
	hub:SetScript("OnUpdate", function(self, elapsed)
		if not self.shining then return end
		self.shineAt = self.shineAt + (elapsed or 0)
		self.shine:SetAlpha(0.45 + 0.55 * (0.5 + 0.5 * math.sin(self.shineAt * 4.5)))
	end)
	self.trackerFrame = hub

	wheel = CreateFrame("Frame", "YaHTTrackerWheel", UIParent)
	wheel:SetFrameStrata("HIGH") -- (under the button, so a click in the middle still closes it)
	wheel:SetSize(1, 1)
	wheel:SetPoint("CENTER", hub, "CENTER", 0, 0)
	wheel.label = wheel:CreateFontString(nil, "OVERLAY")
	wheel.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
	wheel.count, wheel.radius, wheel.edge, wheel.openedAt, wheel.open = 0, 0, 0, 0, false
	wheel:Hide()
	wheel:SetScript("OnUpdate", function(self, elapsed)
		local ok, err = pcall(Step, self, elapsed)
		if not ok and YaHT.ReportError then YaHT.ReportError("TrackerWheel", err) end
	end)
	self.trackerWheel = wheel
	self.trackerSlices = slices

	local watch = CreateFrame("Frame")
	for _, e in ipairs({"MINIMAP_UPDATE_TRACKING", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "ENCOUNTER_START", "ENCOUNTER_END"}) do
		pcall(watch.RegisterEvent, watch, e)
	end
	watch:SetScript("OnEvent", function(_, event)
		if event == "ENCOUNTER_START" then encounter = true
		elseif event == "ENCOUNTER_END" or event == "PLAYER_ENTERING_WORLD" then encounter = false end
		if not YaHT.db then return end
		local ok, err = pcall(Refresh)
		if not ok and YaHT.ReportError then YaHT.ReportError("TrackerEvent", err) end
	end)
	self.trackerWatch = watch
	self:ApplyTrackerSettings()
end
