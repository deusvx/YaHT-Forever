-- A hawk that dies early (1.6.1). In a fight the game hides its summon slots from addons, but it still
-- says WHICH slot changed, and it will draw with the hidden "is it there" answer. So each hawk remembers
-- its slot from the change right after the cast, and its icon's opacity is handed to the game.
local ev
for _,f in ipairs(frames) do if f.events.PLAYER_LOGIN then ev=f end end
local names = {[1293241] = "Summon Hawk"}
local oldName = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) return names[id] or oldName(id) end
C_Spell.GetSpellTexture = function(id) if names[id] == "Summon Hawk" then return "hawk-icon" end end
MAX_TOTEMS = 4
local asked = {}
function GetTotemInfo(slot) asked[slot] = true return SECRET, SECRET, SECRET, SECRET, SECRET end

ev.scripts.OnEvent(ev,"PLAYER_LOGIN")
local db = YaHT.db.profile
assert(db.hawkdeath == true, "hiding a dead hawk should be on to start with")
db.hawk = true db.lock = true db.hawkalpha = 0.8 YaHT:ApplySettings()
local h, w, slots = YaHT.hawkFrame, YaHT.hawkWatch, YaHT.hawkSlots
local c1, c2 = h.circles[1], h.circles[2]
local dt = 0.05
local function run(sec) for k = 1, math.floor(sec/dt + 0.5) do advance(dt)
  if w.shown then w.scripts.OnUpdate(w, dt) end end end
local function fire(e, ...) w.scripts.OnEvent(w, e, ...) end
local function cast() fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-x", 1293241) end
local before = YaHT.errorCount or 0

-- no slot known yet: the icon is drawn the plain way
cast() run(0.1)
assert(slots[1] and not slots[1].gslot and not c1.gated, "a hawk without a known slot was handed to the game")
-- the game names the slot: from now on the game sets the icon's opacity from its hidden answer
fire("PLAYER_TOTEM_UPDATE", 2) run(0.2)
assert(slots[1].gslot == 2, "the new hawk's summon slot wasn't remembered")
assert(c1.gated and c1.ignore == true, "the icon wasn't handed to the game")
assert(c1.boolAlpha and c1.boolAlpha[1] == SECRET and c1.boolAlpha[2] == 0.8 and c1.boolAlpha[3] == 0, "wrong opacities handed over")
assert(asked[2], "the hawk's own slot wasn't asked")
-- a second hawk takes another slot; a later change of the first hawk's slot does not move the second
run(3) cast() run(0.1)
fire("PLAYER_TOTEM_UPDATE", 2) run(0.05)
assert(not slots[2].gslot, "the other hawk's slot was taken for the new hawk's")
fire("PLAYER_TOTEM_UPDATE", 3) run(0.2)
assert(slots[1].gslot == 2 and slots[2].gslot == 3 and c2.gated, "the second hawk's slot is wrong")
-- a change long after the cast (the hawk died, or its time ran out) is written down, nothing else
run(4)
fire("PLAYER_TOTEM_UPDATE", 2) run(0.2)
assert(slots[1] and slots[1].gslot == 2, "a late change must not move or end a hawk")
local put, changed = false, false
for _, line in ipairs(YaHT.db.global.record or {}) do
  if line:find("put hawk 1 in summon slot 2", 1, true) then put = true end
  if line:find("summon slot 2 changed", 1, true) then changed = true end
end
assert(put and changed, "the record should say which slot a hawk took and when it changed")
-- a change without a readable slot is left alone
fire("PLAYER_TOTEM_UPDATE", SECRET) fire("PLAYER_TOTEM_UPDATE") run(0.1)
-- switched off: the icons are ours again
db.hawkdeath = false run(0.2)
assert(not c1.gated and c1.ignore == false and not c2.gated, "switched off, but the game still draws the icons")
db.hawkdeath = true run(0.2)
assert(c1.gated, "switched on again, nothing happened")
-- the square shape: the same, on the square's own frame
db.hawkshape = "SQUARE" YaHT:ApplySettings() run(0.3)
local sq = YaHT.hawkIcons[1].frame.holder
assert(sq.gated and sq.boolAlpha and sq.boolAlpha[1] == SECRET and sq.boolAlpha[3] == 0, "a square hawk wasn't handed to the game")
db.hawkshape = "CIRCLE" YaHT:ApplySettings()
-- when the hawks' time is up, the next ones start plain again; samples are never handed over
run(19)
assert(not slots[1] and not slots[2], "hawks didn't end")
db.lock = false YaHT:ApplySettings() run(0.3)
assert(c1.shown and not c1.gated and c1.ignore == false, "a sample circle was handed to the game")
assert(not sq.gated, "a square stayed handed over")
assert((YaHT.errorCount or 0) == before, "problems: " .. tostring(YaHT.lastError))
assert(YaHT:IsNew("key", "hawkdeath") and YaHT:IsNew("key", "trackershine") and YaHT:IsNew("page", "alerts/hawkpage"), "made new in this version, so marked New")
print("OK69")
