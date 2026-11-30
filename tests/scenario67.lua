-- "Match EllesmereUI" (asked for: an option to match its bar colors and such): one button gives the bar
-- EllesmereUI's look, another puts back what you had. Only offered when EllesmereUI is running.
local loaded = false
C_AddOns = C_AddOns or {}
C_AddOns.IsAddOnLoaded = function(name) return loaded and name == "EllesmereUI" end
local ev
for _,f in ipairs(frames) do if f.events.PLAYER_LOGIN then ev=f end end
ev.scripts.OnEvent(ev,"PLAYER_LOGIN")
local db = YaHT.db.profile
local bar = YaHT.optionsTable.args.bar.args.lookpage.args
assert(bar.euimatch and bar.euiundo and bar.euihead, "no EllesmereUI buttons on The bar > Look")
-- without EllesmereUI: nothing is offered
assert(bar.euihead.hidden() and bar.euimatch.hidden() and bar.euiundo.hidden(), "without EllesmereUI the buttons stay away")
-- with it: Match is offered; Put back only once there is something to put back
loaded = true
assert(not bar.euimatch.hidden() and bar.euiundo.hidden(), "with EllesmereUI: Match, and no Put back yet")
db.timercolor = {r = 0.2, g = 0.4, b = 0.6} db.height = 7 db.glow = true db.statusbar = "YaHT Bar" db.width = 250
bar.euimatch.func()
assert(db.statusbar == "Solid" and db.enableborder == true and db.border == "Thin line", "the flat bar with its thin edge")
assert(db.height == 7, "its height stays yours")
assert(db.timercolor.r == 1 and db.timercolor.g == 1 and db.timercolor.b == 1 and db.drawcolor.r == 1, "a bright white bar, and a bright red")
-- or in EllesmereUI's own colour: the choice applies at once when the bar is matched
assert(bar.euicolor and not bar.euicolor.hidden() and bar.euicolor.get() == "WHITE")
bar.euicolor.set(nil, "ACCENT")
assert(math.abs(db.timercolor.g - 0.824) < 1e-6, "EllesmereUI's bright green: "..tostring(db.timercolor.g))
assert(db.backgroundcolor.a == 0.5 and db.bordercolor.r == 0 and db.glow == false and db.sparkmode == "OFF")
assert(db.width == 250, "its width stays yours")
assert(not bar.euiundo.hidden(), "now Put back is offered")
-- the thin edge is one pixel right around the bar
local m = YaHT.mainFrame
assert(m.border and (m.border.height == nil or m.border.height == 9), "the edge should sit one pixel around a 7 high bar: "..tostring(m.border.height))
-- EllesmereUI themed in another colour: that one is taken
EllesmereUI = {ELLESMERE_GREEN = {r = 0.9, g = 0.1, b = 0.5}}
bar.euimatch.func() assert(math.abs(db.timercolor.r - 0.9) < 1e-6, "the colour EllesmereUI is themed in")
EllesmereUI = nil
bar.euicolor.set(nil, "WHITE") assert(db.timercolor.g == 1, "and white again")
-- a match made by the first version had set the height: the next match gives yours back
db.euibackup.height = 7 db.height = 14
bar.euimatch.func() assert(db.height == 7, "an earlier match's height change is taken back")
-- pressing Match twice keeps what you REALLY had
db.timercolor = {r = 1, g = 0, b = 0}
bar.euimatch.func()
bar.euiundo.func()
assert(math.abs(db.timercolor.r - 0.2) < 1e-6 and db.height == 7 and db.glow == true and db.statusbar == "YaHT Bar", "Put back should give your own look again")
assert(db.euibackup == nil and bar.euiundo.hidden(), "and then there is nothing left to put back")
assert(YaHT:IsNew("key", "euimatch"), "made new, so marked New")
assert((YaHT.errorCount or 0) == 0, tostring(YaHT.lastError))
print("OK67")
