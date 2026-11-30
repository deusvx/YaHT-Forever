-- Aspect badge (1.2): the icon of your current aspect next to the bar. Quiet
-- while fine, red + pulsing for Cheetah/Pack in a fight or no aspect, an
-- optional yellow hint (Hawk in melee, Monkey at range), quiet when hidden.
local ev
for _,f in ipairs(frames) do if f.events.PLAYER_LOGIN then ev=f end end
ev.scripts.OnEvent(ev,"PLAYER_LOGIN")
local db=YaHT.db.profile local b=YaHT.aspectFrame local w=YaHT.aspectWatch
assert(b and w, "no aspect badge")
db.lock=true YaHT:ApplySettings()

local names = {[13165]="Aspect of the Hawk",[13163]="Aspect of the Monkey",[5118]="Aspect of the Cheetah",
  [13159]="Aspect of the Pack",[13161]="Aspect of the Beast",[20043]="Aspect of the Wild"}
local oldName = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) return names[id] or oldName(id) end
C_Spell.GetSpellTexture = function(id) return "icon"..id end
local current, calls = "Aspect of the Hawk", 0
C_UnitAuras = {GetAuraDataBySpellName = function(unit, name, filter)
  calls = calls + 1
  if current == SECRET then return SECRET end
  if name == current then return {icon = "buff:"..name} end
end}
local inCombat = false
function InCombatLockdown() return inCombat end
local main = YaHT.mainFrame

local dt=0.01
local function run(sec) for k=1,math.floor(sec/dt+0.5) do advance(dt)
  if w.shown then w.scripts.OnUpdate(w,dt) end
  if b.shown then b.scripts.OnUpdate(b,dt) end end end
local function fire(e) w.scripts.OnEvent(w, e, "player") end
local function red() return math.abs(b.rim.color[1]-1)<1e-6 and math.abs(b.rim.color[2]-0.22)<1e-6 end
local function yellow() return math.abs(b.rim.color[2]-0.8)<1e-6 end

-- out of combat, not shooting: knows the aspect but shows nothing
fire("PLAYER_ENTERING_WORLD") run(0.5)
assert(b.aspect=="HAWK" and b.drawnTex=="buff:Aspect of the Hawk", "aspect not read (should use the buff's own icon)")
assert(not b.shown, "badge shows out of combat")
-- reading only happens on buff changes, not every frame
calls=0 run(2) assert(calls==0, "aspect read while nothing changed")

-- start shooting: quiet badge at the idle opacity
main.shooting=true fire("START_AUTOREPEAT_SPELL") run(0.5)
assert(b.shown and math.abs(b.alpha-db.aspectalpha)<1e-6 and not b.halo.shown, "quiet badge while shooting in Hawk")

-- a fight in Cheetah: red, full strength, pulsing
inCombat=true fire("PLAYER_REGEN_DISABLED")
current="Aspect of the Cheetah" fire("UNIT_AURA") run(0.3)
assert(b.aspect=="CHEETAH" and red() and b.halo.shown and math.abs(b.alpha-1)<1e-6, "no red warning for Cheetah in a fight")
local lo,hi=1,0 for k=1,50 do run(0.02) lo=math.min(lo,b.icon.alpha) hi=math.max(hi,b.icon.alpha) end
assert(hi-lo>0.2, "warning doesn't pulse")
-- Pack too
current="Aspect of the Pack" fire("UNIT_AURA") run(0.2) assert(b.aspect=="PACK" and red(), "no warning for Pack")
-- switched off: Pack is just shown quietly
db.aspectwarnspeed=false run(0.2) assert(not red() and not b.halo.shown, "Cheetah/Pack warning ignores its setting")
db.aspectwarnspeed=true

-- no aspect in a fight: red question mark
current=nil fire("UNIT_AURA") run(0.2)
assert(b.aspect=="NONE" and not red() and b.shown, "no aspect should not warn in the first instant (aspect switches pass through it)")
run(0.6)
assert(b.aspect=="NONE" and red() and b.drawnTex:find("QuestionMark"), "no warning without an aspect")
-- switching aspects: without one for a blink is not a warning
current="Aspect of the Hawk" fire("UNIT_AURA") run(0.3) assert(not red(), "Hawk should be fine")
current=nil fire("UNIT_AURA") run(0.2) current="Aspect of the Monkey" fire("UNIT_AURA") run(0.6)
assert(not red() and b.aspect=="MONKEY", "a blink without an aspect while switching warned")
current=nil fire("UNIT_AURA") run(0.8) assert(red(), "setup: no aspect again")
-- no aspect out of a fight: nothing when the badge is for fights only, a yellow reminder when it shows always
local wasCombat, wasWhen, wasShooting = inCombat, db.aspectwhen, main.shooting
inCombat = false w.inCombat = false main.shooting = false db.aspectwhen = "COMBAT" fire("PLAYER_REGEN_ENABLED") run(1.2)
assert(b.aspect=="NONE" and (not b.shown or b.alpha < 0.05), "no aspect out of a fight should stay quiet when the badge is for fights only")
db.aspectwhen = "ALWAYS" fire("UNIT_AURA") run(1.0)
assert(b.shown and b.level == "HINT" and yellow() and b.halo.shown, "no yellow reminder for having no aspect out of a fight")
-- no aspect is hard to overlook now: the badge bounces, a third larger, with "No aspect" above it
assert(b.bouncing and b.noneWarn and b.noneText.shown and b.noneText.txt == "No aspect", "the no-aspect warning should bounce and say so")
assert(math.abs((b.bigK or 1) - 1.5) < 0.01, "the no-aspect badge should be half again as large, got "..tostring(b.bigK))
local wasINST = INST INST = false -- (out in the world from here: cities, inns and flights are not in an instance)
-- its size is yours to set, and so are its words (an empty box = none)
assert(db.aspectnonesize == 150 and db.aspectnonetext == "No aspect")
db.aspectnonesize = 200 fire("UNIT_AURA") run(1.0)
assert(math.abs((b.bigK or 1) - 2) < 0.01, "the size slider should set how big it grows, got "..tostring(b.bigK))
db.aspectnonesize = 150
db.aspectnonetext = "ASPECT!" fire("UNIT_AURA") run(1.0)
assert(b.noneText.shown and b.noneText.txt == "ASPECT!", "your own words: "..tostring(b.noneText.txt))
db.aspectnonetext = "" fire("UNIT_AURA") run(1.0)
assert(not b.noneText.shown and b.bouncing, "an empty box: no words, still bouncing")
db.aspectnonetext = "No aspect" fire("UNIT_AURA") run(1.0)
assert(b.noneText.shown and b.noneText.txt == "No aspect")
do
  local aa = YaHT.optionsTable.args.alerts.args.aspectpage.args
  assert(aa.aspectnonesize.type == "range" and aa.aspectnonetext.type == "input" and aa.aspectnonesize.hidden() == false, "a size slider and a text box on the Aspect page")
  assert(YaHT:IsNew("key", "aspectnonesize") and YaHT:IsNew("key", "aspectnonetext"))
end
-- changing its size or words in the options shows it for a few seconds wherever you are, a city too
do
  local aa = YaHT.optionsTable.args.alerts.args.aspectpage.args
  local oldR = IsResting
  IsResting = function() return true end
  fire("UNIT_AURA") run(1.5)
  assert(not b.shown or b.alpha < 0.05, "in a city: quiet")
  aa.aspectnonesize.set(nil, 180) run(1.0)
  assert(db.aspectnonesize == 180 and b.shown and b.bouncing and b.noneText.shown and math.abs((b.bigK or 1) - 1.8) < 0.01, "moving the slider should show the warning at that size, in a city too")
  aa.aspectnonetext.set(nil, "HEY") run(1.0)
  assert(b.noneText.txt == "HEY" and b.bouncing, "typing words should show them")
  run(6) assert(not b.shown or b.alpha < 0.05, "and the look goes by itself")
  assert((b.bigK or 1) == 1, "back to its own size")
  aa.aspectnonesize.set(nil, 150) aa.aspectnonetext.set(nil, "No aspect") run(6.5)
  IsResting = oldR fire("UNIT_AURA") run(1.5)
  assert(b.shown and b.bouncing and b.noneText.txt == "No aspect")
end
-- ... unless that is switched off: then it is the quiet red / yellow badge as before
db.aspectnonebig = false fire("UNIT_AURA") run(1.0)
assert(b.shown and yellow() and not b.bouncing and not b.noneText.shown and (b.bigK or 1) == 1, "switched off, the badge should stay as it was")
db.aspectnonebig = true fire("UNIT_AURA") run(1.0)
assert(b.bouncing and b.noneText.shown)
-- in a city or an inn (resting) it stays away out of a fight; in a fight it still shows; a switch brings it back
assert(db.aspectnonecity == true, "quiet in cities should start out on")
local oldResting = IsResting
IsResting = function() return true end
fire("UNIT_AURA") run(1.5)
assert(not b.shown or b.alpha < 0.05, "no aspect in a city, out of a fight: no warning")
assert(not b.bouncing or not b.noneWarn, "and nothing bouncing")
db.aspectnonecity = false fire("UNIT_AURA") run(1.5)
assert(b.shown and b.level == "HINT" and b.bouncing, "switched off: the warning shows in a city too")
db.aspectnonecity = true fire("UNIT_AURA") run(1.5)
assert(not b.shown or b.alpha < 0.05)
IsResting = function() return false end
fire("UNIT_AURA") run(1.5)
assert(b.shown and b.level == "HINT" and b.bouncing, "out of the city: the warning is back")
-- IN A BATTLEGROUND the game hides buffs on you, also out of a fight, and asking by name cannot be trusted
-- to say "not on". So: your own aspect is still found when it can be read; otherwise what was last seen
-- stands; and dying is known to take it off.
do
  local oldIndex = C_UnitAuras.GetAuraDataByIndex
  local list = {}
  C_UnitAuras.GetAuraDataByIndex = function(unit, i) return list[i] end
  local byName = C_UnitAuras.GetAuraDataBySpellName
  C_UnitAuras.GetAuraDataBySpellName = function() return nil end -- (it says "not on" whatever is on)
  -- a wholly hidden buff first, your own aspect after it: found
  list = {SECRET, {spellId = SECRET, name = SECRET, icon = SECRET}, {spellId = 13165, name = "Aspect of the Hawk", icon = "hawk"}}
  fire("UNIT_AURA") run(1.5)
  assert(b.aspect == "HAWK", "your own aspect after hidden buffs should be found: "..tostring(b.aspect))
  -- only hidden buffs to see: not known, so Hawk stands and nothing warns (the aspect may be one of them)
  list = {SECRET, SECRET}
  fire("UNIT_AURA") run(1.5)
  assert(b.aspect == "HAWK" and b.level ~= "HINT" and not b.bouncing, "hidden buffs must not read as 'no aspect': "..tostring(b.aspect))
  -- you die: every buff is gone, known even here
  fire("PLAYER_DEAD") run(1.5)
  assert(b.aspect == "NONE" and b.level == "HINT" and b.bouncing, "after dying there is no aspect: "..tostring(b.aspect))
  -- you put one on (the cast is seen): fine again
  w.scripts.OnEvent(w, "UNIT_SPELLCAST_SUCCEEDED", "player", "g", 13165) run(0.5)
  assert(b.aspect == "HAWK" and not b.bouncing, "an aspect cast is seen where buffs are hidden")
  C_UnitAuras.GetAuraDataByIndex = oldIndex
  C_UnitAuras.GetAuraDataBySpellName = byName
  current = "none" fire("UNIT_AURA") run(1.5)
  assert(b.aspect == "NONE" and (YaHT.errorCount or 0) == 0, tostring(YaHT.lastError))
end
-- A MATCH IS RUNNING: the buffs are locked away and not asked for at all; your casts and your deaths tell
do
  local asked = 0
  local oldIndex, oldName = C_UnitAuras.GetAuraDataByIndex, C_UnitAuras.GetAuraDataBySpellName
  C_UnitAuras.GetAuraDataByIndex = function() asked = asked + 1 error("Auras cannot be accessed when secret") end
  C_UnitAuras.GetAuraDataBySpellName = function() asked = asked + 1 return nil end
  C_PvP = C_PvP or {}
  local oldLock = C_PvP.GetActiveMatchState
  C_PvP.GetActiveMatchState = function() return 3 end
  w.scripts.OnEvent(w, "UNIT_SPELLCAST_SUCCEEDED", "player", "g", 13165) run(0.5)
  assert(b.aspect == "HAWK", "your cast is seen in a match")
  fire("UNIT_AURA") run(1.5)
  assert(asked == 0 and b.aspect == "HAWK" and not b.bouncing, "in a match the buffs are not asked for, and Hawk stands")
  fire("PLAYER_DEAD") run(1.5)
  assert(b.aspect == "NONE" and b.bouncing, "you died in a match: no aspect")
  w.scripts.OnEvent(w, "UNIT_SPELLCAST_SUCCEEDED", "player", "g", 13165) run(0.5)
  assert(b.aspect == "HAWK" and not b.bouncing)
  -- a /RELOAD in the running match: what was last known was kept with your character
  assert(YaHT.db.char.seen and YaHT.db.char.seen.aspect == "HAWK", "the aspect last known should be kept: "..tostring(YaHT.db.char.seen and YaHT.db.char.seen.aspect))
  b.aspect = nil fire("UNIT_AURA") run(0.5)
  assert(b.aspect == "HAWK", "after a reload in a match it goes on with what was last known")
  b.aspect = nil YaHT.db.char.seen.aspectAt = YaHT.db.char.seen.aspectAt - 600 fire("UNIT_AURA") run(0.5)
  assert(b.aspect == nil, "but not with something from ten minutes ago")
  -- before the gates open (not 3) the buffs read as anywhere
  C_PvP.GetActiveMatchState = function() return 2 end
  C_UnitAuras.GetAuraDataByIndex, C_UnitAuras.GetAuraDataBySpellName = oldIndex, oldName
  current = "Aspect of the Monkey" fire("UNIT_AURA") run(0.5)
  assert(b.aspect == "MONKEY", "before the gates open the buffs are read: "..tostring(b.aspect))
  C_PvP.GetActiveMatchState = function() return SECRET end
  fire("UNIT_AURA") run(0.5) assert((YaHT.errorCount or 0) == 0, tostring(YaHT.lastError))
  C_PvP.GetActiveMatchState = oldLock
  C_UnitAuras.GetAuraDataByIndex, C_UnitAuras.GetAuraDataBySpellName = oldIndex, oldName
  current = "none" fire("UNIT_AURA") run(1.5)
  assert(b.aspect == "NONE" and (YaHT.errorCount or 0) == 0, tostring(YaHT.lastError))
end
-- a battleground is never a city, whatever the game says about resting or flying there
local oldInst = IsInInstance
IsInInstance = function() return true, "pvp" end
IsResting = function() return true end
UnitOnTaxi = function() return true end
fire("UNIT_AURA") run(1.5)
assert(b.shown and b.level == "HINT" and b.bouncing, "in a battleground the no-aspect warning must show")
IsInInstance = oldInst
UnitOnTaxi = function() return false end
-- in a battleground the game can hide whether you are resting: a hidden answer is not a yes
IsResting = function() return SECRET end
fire("UNIT_AURA") run(1.5)
assert(b.shown and b.level == "HINT" and b.bouncing, "a hidden resting answer must not keep the warning away")
UnitOnTaxi = function() return SECRET end
fire("UNIT_AURA") run(1.5)
assert(b.shown and b.bouncing, "nor a hidden flight answer")
UnitOnTaxi = function() return false end
assert((YaHT.errorCount or 0) == 0, tostring(YaHT.lastError))
IsResting = oldResting
-- the same on a flight path
local oldTaxi = UnitOnTaxi
UnitOnTaxi = function() return true end
fire("UNIT_AURA") run(1.5)
assert(not b.shown or b.alpha < 0.05, "no aspect on a flight path: no warning")
assert(db.aspectnoneflight == true, "quiet on a flight should start out on")
db.aspectnoneflight = false fire("UNIT_AURA") run(1.5)
assert(b.shown and b.bouncing, "its own switch off: the warning shows on a flight (the city switch does not cover it)")
db.aspectnoneflight = true db.aspectnonecity = false fire("UNIT_AURA") run(1.5)
assert(not b.shown or b.alpha < 0.05, "the flight switch works without the city one")
db.aspectnonecity = true
local af = YaHT.optionsTable.args.alerts.args.aspectpage.args.aspectnoneflight
assert(af and af.hidden() == false and YaHT:IsNew("key", "aspectnoneflight"), "the flight switch should be on the Aspect page, marked New")
UnitOnTaxi = function() return false end
fire("UNIT_AURA") run(1.5)
assert(b.shown and b.level == "HINT" and b.bouncing, "landed: the warning is back")
UnitOnTaxi = oldTaxi
INST = wasINST
local aa = YaHT.optionsTable.args.alerts.args.aspectpage.args
assert(aa.aspectnonecity and aa.aspectnonecity.hidden() == false and YaHT:IsNew("key", "aspectnonecity"), "the switch should be on the Aspect page, marked New")
db.aspectwarnnone = false fire("UNIT_AURA") run(1.2)
assert(not b.shown or b.alpha < 0.05, "the no-aspect reminder ignores its switch")
-- ... and while shooting without one, even when the badge is for fights only
db.aspectwarnnone = true db.aspectwhen = "COMBAT" main.shooting = true fire("UNIT_AURA") run(1.0)
assert(b.shown and b.level == "HINT", "no reminder for shooting without an aspect")
db.aspectwhen = wasWhen main.shooting = wasShooting
inCombat = wasCombat w.inCombat = wasCombat fire(wasCombat and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED") run(0.3)
-- back to Hawk: quiet again
current="Aspect of the Hawk" fire("UNIT_AURA") run(0.3)
assert(not red() and not b.halo.shown, "warning stuck after switching to Hawk")

-- yellow hint (off by default): Hawk while in melee
YaHT.meleeFrame.position="MELEE" run(0.2) assert(not yellow(), "hint shows although switched off")
db.aspecthint=true run(0.2) assert(yellow() and b.halo.shown, "no hint for Hawk in melee")
current="Aspect of the Monkey" fire("UNIT_AURA") run(0.2) assert(not yellow(), "Monkey in melee should be fine")
YaHT.meleeFrame.position="OK" run(0.2) assert(yellow(), "no hint for Monkey while shooting at range")
db.aspecthint=false YaHT.meleeFrame.position=nil current="Aspect of the Hawk" fire("UNIT_AURA") run(0.2)

-- game hides buffs (in combat on Forever): keep the last aspect seen, no error
current=SECRET fire("UNIT_AURA") run(0.6)
assert(b.aspect=="HAWK" and b.shown, "should keep showing the last known aspect when buffs are hidden")
-- casting an aspect while buffs are hidden is still noticed: Cheetah mid-fight turns red
w.scripts.OnEvent(w, "UNIT_SPELLCAST_SUCCEEDED", "player", "g", 5118) run(0.3)
assert(b.aspect=="CHEETAH" and red() and b.drawnTex=="icon5118", "Cheetah cast in combat not noticed")
-- other spells don't change it
w.scripts.OnEvent(w, "UNIT_SPELLCAST_SUCCEEDED", "player", "g", 75) run(0.2) assert(b.aspect=="CHEETAH")
w.scripts.OnEvent(w, "UNIT_SPELLCAST_SUCCEEDED", "player", "g", 13165) run(0.3)
assert(b.aspect=="HAWK" and not red(), "switching back to Hawk in combat not noticed")
C_UnitAuras.GetAuraDataBySpellName=function() error("blocked") end fire("UNIT_AURA") run(0.3)
assert(b.aspect=="HAWK", "a blocked call should keep the last aspect")
C_UnitAuras.GetAuraDataBySpellName=function(u,n) if n==current then return {icon="buff:"..n} end end
current="Aspect of the Hawk" fire("UNIT_AURA") run(0.3)

-- fight over, Auto Shot off: hides
inCombat=false fire("PLAYER_REGEN_ENABLED") main.shooting=false fire("STOP_AUTOREPEAT_SPELL") run(0.6)
assert(not b.shown, "badge stays after the fight")
-- "Always": shows out of combat too
db.aspectwhen="ALWAYS" fire("UNIT_AURA") run(0.3) assert(b.shown and b.alpha>0.5, "always mode hidden out of combat")
db.aspectwhen="COMBAT" run(0.6) assert(not b.shown, "combat mode shows out of combat")

-- placement: lines up with the other icons on the same spot
db.mongoosepos="LEFT" db.quickshotspos="LEFT" db.aspectpos="LEFT" YaHT:ApplySettings()
local want = -6 - (db.procsize+2+6) - (db.procsize+2+6)
assert(b.point[1]=="RIGHT" and b.point[4]==want, "aspect badge should sit past both proc icons, got "..tostring(b.point[4]))
db.mongoosepos="ABOVE" db.quickshotspos="RIGHT" YaHT:ApplySettings()
assert(b.point[4]==-6, "alone on its side: no shift")

-- switched off
db.aspect=false YaHT:ApplySettings() inCombat=true fire("PLAYER_REGEN_DISABLED") run(0.3)
assert(not b.shown, "shows although switched off")
db.aspect=true

-- Cheetah / Pack show any time (also out of combat), quietly; red once a fight starts
inCombat=false fire("PLAYER_REGEN_ENABLED") main.shooting=false
current="Aspect of the Cheetah" fire("UNIT_AURA") run(0.4)
assert(b.shown and b.alpha>0.5 and not red(), "Cheetah should show (quietly) out of combat")
inCombat=true fire("PLAYER_REGEN_DISABLED") run(0.2) assert(red(), "Cheetah not red when the fight starts")
inCombat=false fire("PLAYER_REGEN_ENABLED") db.aspectspeedalways=false run(0.6)
assert(not b.shown, "Cheetah out of combat should hide when that option is off")
db.aspectspeedalways=true current="Aspect of the Hawk" fire("UNIT_AURA") run(0.6)

-- Forever may differ from Classic: find the aspect in the buff list ...
local buffs = {}
C_UnitAuras.GetAuraDataByIndex = function(u, i, f) assert(u=="player" and f=="HELPFUL") return buffs[i] end
C_UnitAuras.GetAuraDataBySpellName = function() return nil end
main.shooting=true
buffs = {{name="Battle Shout", spellId=6673, icon="x"}, {name="Aspect of the Monkey", spellId=987654, icon="realmonkey"}}
fire("UNIT_AURA") run(0.3)
assert(b.aspect=="MONKEY" and b.drawnTex=="realmonkey", "aspect with a new spell number not found by its name")
-- ... by a Classic rank number
buffs = {{name=SECRET, spellId=14322, icon="hawk8"}} fire("UNIT_AURA") run(0.2)
assert(b.aspect=="HAWK" and b.drawnTex=="hawk8", "aspect not found by its rank number")
-- ... by the word in a name YaHT has never seen
buffs = {{name="Improved Aspect of the Cheetah", spellId=555555, icon="ch"}} fire("UNIT_AURA") run(0.2)
assert(b.aspect=="CHEETAH", "aspect not recognised from its name")
buffs = {{name="Aspect of the Dragonhawk", spellId=444444, icon="dh"}} fire("UNIT_AURA") run(0.2)
assert(b.aspect=="DRAGONHAWK", "Dragonhawk mistaken for Hawk")
-- ... or on the stance bar
buffs = {}
function GetNumShapeshiftForms() return 2 end
function GetShapeshiftFormInfo(i) if i==1 then return "s1", false, true, 13165 else return "stanceicon", true, true, 13163 end end
fire("UNIT_AURA") run(0.2)
assert(b.aspect=="MONKEY" and b.drawnTex=="stanceicon", "aspect on the stance bar not found")
-- nothing anywhere: "none", and the debug log lists what it saw
function GetShapeshiftFormInfo(i) return "s", false, true, 13165 end
YaHT.debug=true buffs = {{name="Battle Shout", spellId=6673, icon="x"}} fire("UNIT_AURA") run(0.2) YaHT.debug=false
assert(b.aspect=="NONE", "should be none")
local log=YaHT.db.global.debuglog local last=log[#log]
print("debug line:", last)
assert(last:find("Battle Shout%(6673%)") and last:find("stances: 13165"), "debug log doesn't list what it saw")
GetNumShapeshiftForms=nil GetShapeshiftFormInfo=nil C_UnitAuras.GetAuraDataByIndex=nil
C_UnitAuras.GetAuraDataBySpellName=function(u,n) if n==current then return {icon="buff:"..n} end end
main.shooting=false fire("UNIT_AURA") run(0.6)

-- options: own Aspect section, valid, with a working reset
local R = LibStub("AceConfigRegistry-3.0")
local opts = R:GetOptionsTable("YaHT")("dialog","AceConfigDialog-3.0")
R:ValidateOptionsTable(opts, "YaHT")
local aa = opts.args.alerts.args.aspectpage.args
assert(aa.aspect and aa.aspectwarnspeed and aa.aspecthint and aa.reset, "Aspect section incomplete")
db.aspectsize=40 db.aspecthint=true aa.reset.func()
assert(db.aspectsize==22 and db.aspecthint==false, "Aspect reset didn't restore defaults")

-- AN ASPECT DROPPED IN A FIGHT. Buffs are hidden there, and dropping one is no cast: YaHT kept showing
-- the old aspect. The game still says which buffs (by their own numbers) leave you: the aspect's
-- number is remembered while it can be read, and its leaving means "no aspect".
db.aspectwarnnone = true db.aspectnonebig = true db.aspectwhen = "COMBAT" db.lock = true YaHT:ApplySettings()
inCombat = false w.inCombat = false main.shooting = false
local hawkBuff = {icon = "buff:hawk", auraInstanceID = 77}
C_UnitAuras.GetAuraDataBySpellName = function(unit, name) if current == SECRET then return SECRET end
  if name == current then return (name == "Aspect of the Hawk") and hawkBuff or {icon = "buff:"..name, auraInstanceID = 90} end end
current = "Aspect of the Hawk" fire("PLAYER_REGEN_ENABLED") fire("UNIT_AURA") run(0.3)
assert(b.aspect == "HAWK", "setup: Hawk out of a fight")
inCombat = true w.inCombat = true current = SECRET fire("PLAYER_REGEN_DISABLED") run(0.3)
assert(b.aspect == "HAWK", "in the fight the hidden buff keeps Hawk")
-- some other buff leaves: nothing
w.scripts.OnEvent(w, "UNIT_AURA", "player", {removedAuraInstanceIDs = {12}}) run(1.0)
assert(b.aspect == "HAWK", "another buff leaving is not the aspect")
-- the aspect's own buff leaves: no aspect, and the warning comes
w.scripts.OnEvent(w, "UNIT_AURA", "player", {removedAuraInstanceIDs = {5, 77}}) run(1.0)
assert(b.aspect == "NONE" and b.shown and red(), "dropping the aspect in a fight should be seen")
assert(b.bouncing and b.noneText.shown, "and the no-aspect warning should bounce")
-- changing aspect in a fight is not a drop: the cast comes, then the old buff leaves and the new arrives
w.scripts.OnEvent(w, "UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 13163)
w.scripts.OnEvent(w, "UNIT_AURA", "player", {removedAuraInstanceIDs = {77}, addedAuras = {{auraInstanceID = 91, spellId = SECRET}}}) run(1.0)
assert(b.aspect == "MONKEY", "a change of aspect must not read as a drop")
-- ... and the new one, dropped, is seen as well
w.scripts.OnEvent(w, "UNIT_AURA", "player", {removedAuraInstanceIDs = {91}}) run(1.0)
assert(b.aspect == "NONE" and red(), "the aspect cast in the fight, dropped, should be seen too")
-- a game that hides the numbers changes nothing and breaks nothing
w.scripts.OnEvent(w, "UNIT_SPELLCAST_SUCCEEDED", "player", "c2", 13165)
w.scripts.OnEvent(w, "UNIT_AURA", "player", {removedAuraInstanceIDs = {SECRET}, addedAuras = SECRET}) run(0.5)
w.scripts.OnEvent(w, "UNIT_AURA", "player", SECRET) run(0.5)
assert(b.aspect == "HAWK" and (YaHT.errorCount or 0) == 0, tostring(YaHT.lastError))
inCombat = false w.inCombat = false current = "Aspect of the Hawk" fire("PLAYER_REGEN_ENABLED") fire("UNIT_AURA") run(0.5)

-- unlocked: preview
inCombat=false db.lock=false YaHT:ApplySettings() run(0.3)
assert(b.shown and b.alpha>0.5, "no preview while unlocked")
assert(b.noneText.shown and not b.bouncing, "unlocked: the no-aspect words show too, and the badge keeps still to be dragged")
-- the record kept each warning coming and going
local rec = YaHT.db.global.record or {}
-- (the "[auras]" lines are the probe of what the game shows of your buffs: they name aspects by design)
local function recorded(what) for _, l in ipairs(rec) do if l:find(what, 1, true) and not l:find("[auras]", 1, true) then return true end end end
assert(recorded("[aspect] red warning, aspect Cheetah") and recorded("[aspect] red warning, aspect none") and recorded("[aspect] yellow reminder: no aspect"), "aspect warnings weren't written to the record")
assert(not recorded("cleared") and not recorded("Monkey") and not recorded("Hawk"), "the record should only keep warnings starting, not the Hawk / Monkey hints")
print("OK28")
