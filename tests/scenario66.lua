-- Rapid Recuperation (Marksmanship talent, Forever; asked for on CurseForge): your Serpent Sting gives 15
-- seconds of mana coming back while you cast. Its icon shows for those 15 seconds from the Serpent Sting
-- cast, above the bar at its left end; only for a hunter who has the talent.
local names = {[1978] = "Serpent Sting", [3045] = "Rapid Fire", [1223987] = "Rapid Recuperation"}
local oldName = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) return names[id] or oldName(id) end
local has = false
IsPlayerSpell = function(id) return has and id == 1223987 end
C_Spell.GetSpellInfo = function(n) return nil end

local ev
for _,f in ipairs(frames) do if f.events.PLAYER_LOGIN then ev=f end end
ev.scripts.OnEvent(ev,"PLAYER_LOGIN")
local db = YaHT.db.profile
local r, w, tw = YaHT.recupFrame, YaHT.castBuffWatch, YaHT.trueshotWatch
assert(r and w, "no Rapid Recuperation icon")
assert(db.recup == true and db.recuppos == "TOPLEFT", "it should start out on, above the bar at its left end (where the hawks stand)")
db.lock = true YaHT:ApplySettings()
local dt = 0.05
local function run(sec) for k = 1, math.floor(sec/dt + 0.5) do advance(dt)
  for _, f in ipairs({w, r}) do if f.shown then f.scripts.OnUpdate(f, dt) end end end end
local function cast(id) w.scripts.OnEvent(w, "UNIT_SPELLCAST_SUCCEEDED", "player", "g", id) end

-- a hunter without the talent: Serpent Sting shows nothing, and the switch is not listed
assert(YaHT.RecupKnown() == false)
cast(1978) run(0.3) assert(not r.proc and not r.shown, "no talent, no icon")
local procs = YaHT.optionsTable.args.alerts.args.procspage.args
assert(procs.recup and procs.recuppage and procs.recup.hidden() == true, "its switch is hidden for a hunter without the talent")
-- with the talent (the game says your spells changed)
has = true tw.scripts.OnEvent(tw, "SPELLS_CHANGED")
assert(YaHT.RecupKnown() == true and procs.recup.hidden() == false, "with the talent its switch is listed")
cast(1978) run(0.3)
assert(r.proc and r.shown, "Serpent Sting should start the 15 seconds")
run(7) assert(r.proc, "still there half way")
-- another Serpent Sting starts it afresh
cast(1978) run(10) assert(r.proc, "a new Serpent Sting starts the 15 seconds again")
run(5.5) assert(not r.proc, "gone when the 15 seconds are over")
run(1) assert(not r.shown and not w.shown, "faded away, and the watcher asleep")
-- another cast is not Serpent Sting
cast(3045) run(0.3) assert(not r.proc, "only Serpent Sting starts it")
run(16)
-- switched off: nothing
db.recup = false YaHT:ApplySettings() cast(1978) run(0.3) assert(not r.proc, "switched off")
db.recup = true YaHT:ApplySettings()
-- its page: the same basics as every icon, marked New
local a = procs.recuppage.args
assert(a.recup and a.recuppos and a.recupsize and a.recupshape, "the same basics as every icon")
assert(a.recuppos.values.TOPLEFT and a.recuppos.values.TOPRIGHT and procs.mongoosepage.args.mongoosepos.values.TOPLEFT, "every icon can stand in the bar's top corners")
-- two icons in the same corner stand side by side, and the hawks come after them
db.sniperpos = "TOPLEFT" db.hawkpos = "TOPLEFT"
YaHT.SniperKnown = YaHT.SniperKnown
assert(YaHT.ProcSlotShift(db, "hawk") > 0, "the hawks should move over for an icon in their corner")
db.recuppos = "ABOVE" assert(YaHT.ProcSlotShift(db, "hawk") == 0 or YaHT.SniperKnown(), "and stay put when the corner is empty")
db.recuppos = "TOPLEFT" db.sniperpos = "ABOVE"
assert(YaHT:IsNew("key", "recup") and YaHT:IsNew("page", "alerts/procspage/recuppage"), "made new, so marked New")
assert((YaHT.errorCount or 0) == 0, tostring(YaHT.lastError))
print("OK66")
