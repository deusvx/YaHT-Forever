-- Pet alerts (1.3): small warning text you can drag anywhere. PET DEAD / NO PET
-- in a fight, PET NOT ATTACKING after 3s of shooting, and PET LOW, which the
-- game draws itself from the pet's hidden health (YaHT only hands the value on).
local ev
for _,f in ipairs(frames) do if f.events.PLAYER_LOGIN then ev=f end end

-- the game: a pet whose health is hidden from addons, like on Forever
local exists, dead, attacking, mounted = false, false, true, false
local lastCurve
C_CurveUtil = {CreateCurve = function() return {pts = {}, AddPoint = function(c, x, y) c.pts[#c.pts + 1] = {x, y} end} end}
function UnitHealthPercent(u, predicted, curve) lastCurve = curve return SECRET end
function UnitExists(u) if u == "pet" then return exists end return true end
function UnitIsDead(u) if u == "pet" then return dead end return false end
function UnitIsDeadOrGhost() return false end
function IsMounted() return mounted end
function IsPetAttackActive() return attacking end

ev.scripts.OnEvent(ev,"PLAYER_LOGIN")
local db = YaHT.db.profile
local a, w = YaHT.petFrame, YaHT.petWatch
assert(a and w, "no pet alert")

local dt = 0.05
local function run(sec) for k = 1, math.floor(sec/dt + 0.5) do advance(dt)
  if w.shown then w.scripts.OnUpdate(w, dt) end end end
local function fire(e, ...) w.scripts.OnEvent(w, e, ...) end
local function near(x, y) return math.abs(x - y) < 1e-6 end

-- unlocked (a fresh install): the warnings show so you can drag them into place
run(0.1)
assert(a.shown and a.text.shown and a.text.txt == "PET DEAD", "no preview while unlocked")
assert(a.low.shown and a.low.alpha == 1 and a.lowText.txt == "PET LOW", "low warning not previewed")
assert(a.dragHint.shown and a.mouse == true, "can't be dragged while unlocked")
assert(a.pulse and a.pulse.playing, "pulse not running")
-- the pulse runs on the first line only; the low line never takes a fading parent's alpha
-- (in game it then showed for one frame a second instead of steadily)
assert(a.text.pulse == a.pulse and a.low.ignore == true, "PET LOW must not sit under the pulse")
a.scripts.OnDragStop(a)
assert(db.petpoint == "CENTER" and db.petx == 10 and db.pety == 20, "dragged spot not saved")

db.lock = true YaHT:ApplySettings() run(0.1)
assert(not a.shown and a.mouse == false and not w.shown, "should be away and asleep when locked out of a fight")

-- a hunter who never had a pet out isn't nagged about a missing one
sounds = {}
fire("PLAYER_REGEN_DISABLED") run(4)
assert(not a.shown and #sounds == 0, "NO PET for a hunter without a pet")
fire("PLAYER_REGEN_ENABLED") run(0.1)

-- pet out, in a fight: the low line is switched on and handed the hidden health through a curve
exists = true
fire("UNIT_PET", "player") fire("PLAYER_REGEN_DISABLED") run(0.1)
assert(a.shown and a.low.shown and not a.text.shown, "low line should be on in a fight")
assert(a.low.alpha == SECRET, "the hidden health wasn't handed to the low line")
assert(lastCurve and #lastCurve.pts == 4 and near(lastCurve.pts[2][1], 0.33) and near(lastCurve.pts[3][1], 0.37)
  and lastCurve.pts[2][2] == 1 and lastCurve.pts[3][2] == 0, "low curve isn't built around 35%")
assert(#sounds == 0, "sound for the low line")
db.petlowat = 50 YaHT:ApplySettings() run(0.1)
assert(near(lastCurve.pts[2][1], 0.48), "low curve didn't follow the setting")

-- the pet dies: PET DEAD at once, with one warning sound, and no low line
dead = true fire("UNIT_HEALTH", "pet") run(0.1)
assert(a.text.shown and a.text.txt == "PET DEAD" and not a.low.shown, "no PET DEAD")
local function recorded(what) for _, l in ipairs(YaHT.db.global.record or {}) do if l:find(what, 1, true) then return true end end end
assert(recorded("[pet]") and recorded("dead | pet out true, dead true"), "the pet dying wasn't written to the record")
assert(a.text.tcolor[1] == 1 and a.text.tcolor[2] < 0.5, "PET DEAD should be red")
assert(#sounds == 1, "expected one warning sound, got "..#sounds)
run(3) assert(#sounds == 1, "sound repeated")
-- its body goes away: straight on to NO PET, no flicker and no second sound
exists = false fire("UNIT_PET", "player") run(0.1)
assert(a.text.shown and a.text.txt == "NO PET" and #sounds == 1, "dead pet's body leaving should read NO PET quietly")
-- revived
exists, dead = true, false fire("UNIT_PET", "player") run(0.1)
assert(not a.text.shown and a.low.shown, "warning stayed after the pet came back")

-- pet goes missing mid-fight (dismissed): NO PET after a moment, with the sound
exists = false fire("UNIT_PET", "player") run(1)
assert(not a.text.shown, "NO PET too early")
run(1.6)
assert(a.text.shown and a.text.txt == "NO PET" and #sounds == 2, "no NO PET for a pet missing in a fight")
-- mounted: no pet is expected
mounted = true run(0.3) assert(not a.shown, "NO PET while mounted")
mounted = false run(2.6) assert(a.text.shown, "setup: NO PET back")

-- hunting without a pet (a Lone Wolf build): after three whole fights without one, NO PET stays quiet
fire("PLAYER_REGEN_ENABLED") run(0.1)   -- the pet left during this fight: doesn't count
assert(YaHT.db.char.petSeen and not YaHT.db.char.petlessFights, "a fight the pet was in counted as one without")
for i = 1, 2 do
  fire("PLAYER_REGEN_DISABLED") run(2.6)
  assert(a.text.shown and a.text.txt == "NO PET", "NO PET gave up too early (fight "..i..")")
  fire("PLAYER_REGEN_ENABLED") run(0.1)
end
fire("PLAYER_REGEN_DISABLED") run(2.6) fire("PLAYER_REGEN_ENABLED") run(0.1)
assert(YaHT.db.char.petSeen == false, "three fights without a pet should quiet NO PET")
local n = #sounds
fire("PLAYER_REGEN_DISABLED") run(4)
assert(not a.shown and #sounds == n, "NO PET still nags a hunter who fights without a pet")
fire("PLAYER_REGEN_ENABLED") run(0.1)
-- a pet out again: the warning is back for the next time it goes missing
exists = true fire("UNIT_PET", "player") fire("PLAYER_REGEN_DISABLED") run(0.1)
exists = false fire("UNIT_PET", "player") run(2.6)
assert(a.text.shown and a.text.txt == "NO PET", "NO PET didn't come back after a pet was out again")
-- the Lone Wolf spell itself: quiet at once
local oldInfo, oldKnown = C_Spell and C_Spell.GetSpellInfo, IsPlayerSpell
C_Spell = C_Spell or {}
C_Spell.GetSpellInfo = function(x) if x == "Lone Wolf" then return {spellID = 155228} end return oldInfo and oldInfo(x) end
IsPlayerSpell = function(id) if id == 155228 then return true end return oldKnown and oldKnown(id) end
fire("PLAYER_REGEN_ENABLED") run(0.1) advance(6)
fire("PLAYER_REGEN_DISABLED") run(4)
assert(not a.text.shown, "NO PET with Lone Wolf known")
-- ON FOREVER Lone Wolf is a talent that is always on: the game does not find it by its name, only by its number
do
  local wasInfo, wasKnown = C_Spell.GetSpellInfo, IsPlayerSpell
  C_Spell.GetSpellInfo = function() return nil end
  IsPlayerSpell = function(id) return id == 415370 end
  advance(6) assert(YaHT.LoneWolfKnown() == true, "Lone Wolf should be known by its Forever number")
  -- in a fight a "no" does not count: what was known stands (and NO PET stays away)
  IsPlayerSpell = function() return false end
  local wasLock = InCombatLockdown
  InCombatLockdown = function() return true end
  advance(6) assert(YaHT.LoneWolfKnown() == true, "in a fight, Lone Wolf known before must still count")
  -- out of the fight the game's answer is the truth again
  InCombatLockdown = function() return false end
  advance(6) assert(YaHT.LoneWolfKnown() == false, "out of a fight a 'no' is believed (a respec)")
  InCombatLockdown = wasLock
  C_Spell.GetSpellInfo, IsPlayerSpell = wasInfo, wasKnown
  advance(6) assert(YaHT.LoneWolfKnown() == true)
end
-- IN A RUNNING BATTLEGROUND MATCH the game may not say you have the talent: what was known before stands
do
  assert(YaHT.db.char.loneWolf == true, "that you have Lone Wolf should be kept with your character")
  local wasInfo = C_Spell.GetSpellInfo
  C_PvP = C_PvP or {}
  local wasState = C_PvP.GetActiveMatchState
  C_PvP.GetActiveMatchState = function() return 3 end
  C_Spell.GetSpellInfo = function() return nil end
  advance(6)
  assert(YaHT.LoneWolfKnown() == true, "in a match, Lone Wolf known before must still count")
  -- out of the match the game's own answer counts again (a respec is picked up)
  C_PvP.GetActiveMatchState = function() return 0 end
  advance(6)
  assert(YaHT.LoneWolfKnown() == false and YaHT.db.char.loneWolf == nil, "out of a match the game's answer is the truth")
  C_Spell.GetSpellInfo = wasInfo
  advance(6) assert(YaHT.LoneWolfKnown() == true)
  C_PvP.GetActiveMatchState = wasState
end
C_Spell.GetSpellInfo, IsPlayerSpell = oldInfo, oldKnown
fire("PLAYER_REGEN_ENABLED") run(0.1) advance(6)
sounds = {{}, {}}
exists = true fire("UNIT_PET", "player") fire("PLAYER_REGEN_DISABLED") run(0.1)

-- not attacking: only after 3 seconds of shooting
attacking = false
YaHT.mainFrame.shooting = true fire("START_AUTOREPEAT_SPELL") run(2.5)
assert(not a.text.shown, "PET NOT ATTACKING too early")
run(1)
assert(a.text.shown and a.text.txt == "PET NOT ATTACKING", "no PET NOT ATTACKING")
assert(a.text.tcolor[2] > 0.7, "PET NOT ATTACKING should be yellow")
assert(#sounds == 2, "sound for a pet that isn't attacking")
attacking = true fire("PET_ATTACK_START") run(0.1)
assert(not a.text.shown, "warning stayed once the pet attacked")
-- ... and never while you aren't shooting
attacking = false YaHT.mainFrame.shooting = false fire("STOP_AUTOREPEAT_SPELL") run(5)
assert(not a.text.shown, "PET NOT ATTACKING while not shooting")

-- the fight ends: everything goes away and the watcher sleeps
fire("PLAYER_REGEN_ENABLED") run(0.1)
assert(not a.shown and not w.shown, "should be away and asleep out of a fight")
-- "Always": the low line also works out of a fight, still without polling
db.petwhen = "ALWAYS" YaHT:ApplySettings() run(0.1)
assert(a.shown and a.low.shown and not w.shown, "low line should work out of a fight when set to Always")
db.petwhen = "COMBAT" YaHT:ApplySettings() run(0.1)
assert(not a.shown, "low line stayed out of a fight")

-- each warning can be switched off, and so can all of them
fire("PLAYER_REGEN_DISABLED") dead = true fire("UNIT_HEALTH", "pet") run(0.1)
assert(a.text.shown, "setup: PET DEAD")
db.petdead = false YaHT:ApplySettings() run(0.1) assert(not a.text.shown, "PET DEAD ignores its switch")
db.petdead = true dead = false YaHT:ApplySettings() run(0.1) assert(a.low.shown, "setup: low line")
db.petlow = false YaHT:ApplySettings() run(0.1) assert(not a.low.shown and not a.shown, "low line ignores its switch")
db.petlow = true db.pet = false dead = true YaHT:ApplySettings() run(0.1)
assert(not a.shown and not a.pulse.playing, "pet alerts ignore their main switch")
db.pet = true dead = false YaHT:ApplySettings() run(0.1)
db.petpulse = false YaHT:ApplySettings() assert(not a.pulse.playing, "pulse ignores its switch")

-- answers the game hides: nothing shows, nothing breaks
function UnitExists(u) if u == "pet" then return SECRET end return true end
fire("UNIT_PET", "player") run(3)
assert(not a.shown, "a hidden answer was taken for something")
function UnitExists(u) if u == "pet" then return exists end return true end
-- a game without curves: the low line just never shows
C_CurveUtil = nil db.petlowat = 40 YaHT:ApplySettings() run(0.1)
assert(a.low.shown and a.low.alpha == 0, "low line should stay invisible without curves")

-- the Pet page: its slider reads as a share, and Reset puts everything back (also the dragged spot)
local R = LibStub("AceConfigRegistry-3.0")
local opts = R:GetOptionsTable("YaHT")("dialog","AceConfigDialog-3.0")
local page = opts.args.alerts.args.petpage
assert(page and opts.args.alerts.args.pet, "no Pet page / switch in the menu")
assert(near(page.args.petlowat.get(), 0.4), "slider should read 40%")
page.args.petlowat.set(nil, 0.25) assert(db.petlowat == 25, "slider didn't set 25%")
page.args.reset.func()
assert(db.petlowat == 35 and db.petpoint == nil and db.petpulse == true, "Reset this page left something behind")

-- /yaht pet says what YaHT sees
local line
local add = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, msg) if msg:find("Pet: out", 1, true) then line = msg end end
SlashCmdList["YAHT"]("pet")
DEFAULT_CHAT_FRAME.AddMessage = add
assert(line and line:find("out true | dead false", 1, true), "/yaht pet: "..tostring(line))
-- THE LONE WOLF LOOK OFF (its default): the talent is still known to the warnings, and NO PET stays away
do
  local wasKnown = IsPlayerSpell
  IsPlayerSpell = function(id) return id == 415370 end
  db.lonewolf = "OFF" YaHT:ApplySettings()
  advance(6)
  assert(YaHT:LoneWolfMode() == false and YaHT.LoneWolfKnown() == true, "the look is off, the talent is known")
  exists = false fire("UNIT_PET", "player") fire("PLAYER_REGEN_ENABLED") run(0.2)
  fire("PLAYER_REGEN_DISABLED") run(4)
  assert(not (a.text.shown and a.text.txt == "NO PET"), "NO PET must stay away with Lone Wolf, also with its look off")
  fire("PLAYER_REGEN_ENABLED") run(0.2)
  IsPlayerSpell = wasKnown
  assert((YaHT.errorCount or 0) == 0, tostring(YaHT.lastError))
end
print("OK35")
