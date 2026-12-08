-- Quick Shots sooner than the next shot: the game tells when your ranged speed changes. When the
-- new speed can be read in a fight, the icon shows at once; when it is hidden, nothing shows until
-- a shot gives it away (and the record says a hidden change came first).
local ev
for _,f in ipairs(frames) do if f.events.PLAYER_LOGIN then ev=f end end
local NORMAL = 2.589
local inFight, now, hide = false, NORMAL, false
function UnitRangedDamage() if hide then return SECRET end return now end
function UnitAffectingCombat() return inFight end
C_UnitAuras = {GetPlayerAuraBySpellID = function() return nil end, GetAuraDataBySpellName = function() return nil end}
ev.scripts.OnEvent(ev,"PLAYER_LOGIN")
local db=YaHT.db.profile local q=YaHT.quickShotsFrame local w=YaHT.quickShotsWatch
local speed = YaHT.quickSpeed
db.lock=true YaHT:ApplySettings()
local dt=0.01
local function run(sec) for k=1,math.floor(sec/dt+0.5) do advance(dt)
  if w.shown then w.scripts.OnUpdate(w,dt) end
  if q.shown then q.scripts.OnUpdate(q,dt) end end end
local function swing(d) w.scripts.OnEvent(w,"PLAYER_SWING", d, 2) run(0.05) end
local function changed() w.scripts.OnEvent(w,"UNIT_RANGEDDAMAGE","player") end

w.scripts.OnEvent(w,"PLAYER_REGEN_DISABLED") inFight = true
swing(NORMAL) run(1)
assert(not q.proc)
-- 1) readable: the speed drops to 77% a second after a shot, long before the next one
now = NORMAL / 1.3 changed() run(0.05) assert(not q.proc, "it waits a moment, so a cast is known first")
run(0.3) assert(q.proc, "the speed change should show Quick Shots before the next shot")
assert(speed.why and speed.why:find("seen at once", 1, true), "the record should say how it was found")
swing(NORMAL / 1.3) assert(q.proc)
now = NORMAL changed() run(13) assert(not q.proc, "it should end after its 12 seconds")
-- 2) a change that is not Quick Shots (a little haste) shows nothing
swing(NORMAL) run(0.5) now = NORMAL * 0.95 changed() run(0.5) assert(not q.proc, "a small speed-up is not Quick Shots")
now = NORMAL changed() run(0.5)
-- 3) Rapid Fire cast just before the change: its 40% is not taken for Quick Shots
w.scripts.OnEvent(w,"UNIT_SPELLCAST_SUCCEEDED","player","x",3045) now = NORMAL / 1.4 changed() run(0.5)
assert(not q.proc, "Rapid Fire is not Quick Shots")
now = NORMAL / 1.4 / 1.3 changed() run(0.5) assert(q.proc, "Quick Shots on top of Rapid Fire shows")
run(16) now = NORMAL assert(not q.proc)
-- 4) hidden: the change alone shows nothing; the next fast shot does, and says a hidden change came first
hide = true swing(NORMAL) run(1) changed() run(0.5) assert(not q.proc, "a hidden change must not show anything")
run(1) swing(NORMAL / 1.3) assert(q.proc, "the fast shot still shows it")
assert(speed.why:find("hidden speed change", 1, true), "the record should note the hidden change: " .. tostring(speed.why))
run(13)
-- 5) out of a fight nothing is taken from the change (the buff itself can be read there)
inFight, hide = false, false w.scripts.OnEvent(w,"PLAYER_REGEN_ENABLED") run(2)
now = NORMAL / 1.3 changed() run(0.5) assert(not q.proc, "out of a fight the buff is read, not the speed")
assert((YaHT.errorCount or 0) == 0, tostring(YaHT.lastError))
print("OK68")
