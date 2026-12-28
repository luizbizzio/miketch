-- A make-believe band to run the face on a PC: LVGL, vibration, sensors, clock and files.
T=T or 1798319880; os.time=function() return math.floor(T) end; SCRIPT_PATH="/app/" ; VIB={}; TIMERS={}; SUB={}; HAS_VIB=true
DISK=DISK or {}; BYTES={}
os.rename=function(a,b) if NORENAME then return nil,"no" end assert(DISK[a]); DISK[b],DISK[a]=DISK[a],nil; if b:find("png$") then MADE=(MADE or 0)+1 end return true end
os.remove=function(n) assert(DISK[n],"nothing to remove: "..n); DISK[n]=nil; return true end
io={open=function(n,m) assert(n:match("^/data/miketch[%w_]*%.%a+$") or n:match("^/data/miketch[%w_]*%.%a+%.tmp$") or n:match("^/tmp/miketch[%w_]*%.%a+$") or n:match("^/tmp/miketch[%w_]*%.png%.tmp$") or n:match("^/app/[%w_.]+$"),n); if NOTMP and n:find("^/tmp") then return nil,"no tmp" end assert(m=="rb" or m=="wb"); local own=FILES[n:match("^/app/(.+)$")]
  if m=="wb" and (own or READONLY and n:find("^/app/")) then return nil,"read only" end if m=="rb" and own then local at=0; return {seek=function(_,w,k) assert(not NOSEEK); assert(w=="set" and math.type(k)=="integer"); at=k; return k end, read=function(_,k) local all=BYTES[n]; if not all then all=js_hex(n:sub(6)):gsub("..",function(h) return string.char(tonumber(h,16)) end); BYTES[n]=all end return k=="a" and all or all:sub(at+1,at+k) end, close=function() end} end
  if m=="rb" and not DISK[n] then return nil,"no file" end
  return {read=function() return DISK[n] end, write=function(_,t) if FULL and not n:find("^/tmp") then DISK[n]=t:sub(1,#t//2) return nil,"No space left" end DISK[n]=t; if n:match("^/data/miketch.txt") then WRITES=(WRITES or 0)+1 elseif n:match("^/tmp.*png$") then PICTURES=(PICTURES or 0)+1 end return true end, close=function() return true end} end}
local id=0; OBJS={}
local FLAGS={HIDDEN=1,CLICKABLE=2,SCROLLABLE=16,EVENT_BUBBLE=16384,GESTURE_BUBBLE=32768,SCROLL_CHAIN=768,SCROLL_CHAIN_HOR=256,SCROLL_CHAIN_VER=512}
local EV={PRESSED=1,PRESSING=2,PRESS_LOST=3,CLICKED=7,RELEASED=8}
local function strict(name,t) return setmetatable(t,{__index=function(_,k) error("does not exist: "..name.."."..tostring(k),2) end}) end
local KEYS={}; for k in ("x y w h width bg_color bg_opa border_width outline_width pad_all radius src text text_font text_color"):gmatch("%S+") do KEYS[k]=true end
local M={}
function M:set(t) CALLS=(CALLS or 0)+1; for k,v in pairs(t) do assert(KEYS[k],"unknown property "..k); if math.type(v)=="float" and v==v//1 then v=math.tointeger(v) end
  assert(math.type(v)~="float","fraction in "..k); if k=="src" then assert(FILES[v:match("^/app/(.+)$")] or DISK[v],"image missing: "..tostring(v)) end SETS=(SETS or 0)+1; self.p[k]=v end end
function M:add_flag(f) CALLS=(CALLS or 0)+1; assert(f); self.f=self.f|f end
function M:clear_flag(f) CALLS=(CALLS or 0)+1; assert(f); self.f=self.f&~f end
function M:onevent(e,fn) assert(e and fn); self.ev[e]=fn end
local function new(kind) return function(parent,t) id=id+1
  local o=setmetatable({id=id,kind=kind,parent=parent,p={},ev={},f=FLAGS.CLICKABLE|FLAGS.SCROLLABLE|FLAGS.GESTURE_BUBBLE|FLAGS.SCROLL_CHAIN},{__index=M}); o:set(t); OBJS[id]=o; return o end end
local lvgl=strict("lvgl",{Object=new"Object",Image=new"Image",Label=new"Label",FLAG=strict("FLAG",FLAGS),EVENT=strict("EVENT",EV),
  OPA=function(v) return v*255//100 end, Font=function(n,s) assert(n=="MiSans-Regular"); return s end,
  Timer=function(t) local o={paused=t.paused,period=t.period,cb=t.cb,last=T}; function o:pause() self.paused=true end function o:resume() self.paused=false end
    function o:set(a) for k,v in pairs(a) do self[k]=v end end TIMERS[#TIMERS+1]=o; return o end,
  indev=strict("indev",{get_act=function() return {get_point=function() return PX,PY end} end})})
local vib={type={NONE=0,CROWN=1,KEY_BOARD=2,WATCH_FACE=3,SUCCESS=4,FAILED=5,SYSTEM_OPRATION=6,HEALTH_ALERT=7,SYSTEM_EVENT=8,NOTIFICATION=9,TARGET_DONE=10,BREATHING_TRAINING=11,INCOMING_CALL=12,CLOCK_ALARM=13},
  start=function(t) assert(type(t)=="table","should be table"); assert(math.type(t.type)=="integer" and t.is_repeat==false); if REFUSE then return -5 end if WEIRD then if WEIRD==3 then error("refused") end return WEIRD==2 or nil end VIB[#VIB+1]=tostring(t.type); HANDLE=(HANDLE or 6)+1; return HANDLE end,
  cancel=function(h) assert(h==HANDLE,"wrong handle"); VIB[#VIB+1]="x" end}
local FEEL={} -- sensor -> listeners; FEELS("sensor_gyro",{{timestamp=,x=,y=,z=}}) sends readings
function FEELS(n,list) for _,s in ipairs(FEEL[n] or {}) do if s.on then INCB=s; s.fn(s,0,list); INCB=nil end end end
local topic={subscribe=function(n,i,fn) assert((n=="sensor_accel" or n=="sensor_gyro") and i==0 and fn); SUBS=(SUBS or 0)+1
  local s={fn=fn,on=not NOSENSOR}; FEEL[n]=FEEL[n] or {}; table.insert(FEEL[n],s)
  s.frequency=function(_,hz) assert(hz>0); assert(not s.gone,"gone"); s.hz=hz end; s.unsubscribe=function() assert(INCB~=s,"unsubscribed in its own callback"); assert(not s.gone,"twice"); s.on,s.gone=false,true; SUBS=SUBS-1 end; return s end}
function HZ(n) local m=0; for _,s in ipairs(FEEL[n] or {}) do if s.on then m=math.max(m,s.hz or 0) end end return m end
function light(on) DARK=not on; ScreenStateChangedCB(on and "OFF" or "ON", on and "ON" or "OFF") end
local mods={topic=topic,lvgl=lvgl,vibrator=vib,dataman={subscribe=function(k,o,fn) assert(o and fn); SUB[k]=function(v) fn(o,v) end end}}
require=function(n) if n=="vibrator" and not HAS_VIB then error("module not found") end if mods[n]==nil then mods[n]=assert(load(assert(SRC[n],"no module "..n),"@"..n))() end
  return mods[n], "/app/"..n..".lua" end -- as in real Lua: the second value is the path of the file
function advance(s) local stop=T+s; while T<stop-1e-9 do T=T+0.001
  if not STILL and math.floor(T*1000)%math.max(1000//math.max(HZ("sensor_accel"),1),200)==0 then FEELS("sensor_accel",{{timestamp=T*1e6,x=0,y=0,z=9.8}}) end
  if not DARK then for _,t in ipairs(TIMERS) do if not t.paused and T-t.last>=t.period/1000-1e-9 then t.last=T; t.cb(t) end end end end end
local function hidden(o) while o do if o.f&1~=0 then return true end o=o.parent end return false end
local function pos(o) local x,y=0,0; while o do x=x+(o.p.x or 0); y=y+(o.p.y or 0); o=o.parent end return x,y end
local function find(x,y) local best; for i=1,id do local o=OBJS[i]; if o.kind=="Object" and o.f&2~=0 and not hidden(o) then local a,b=pos(o); if x>=a and x<a+o.p.w and y>=b and y<b+o.p.h then best=o end end end return best end
function send(o,e) while o do if o.ev[e] then o.ev[e](o,e) end if o.f&16384==0 then break end o=o.parent end end
-- with the screen lying down the tests give the same touches, as if it were standing, and here they go to the right place
-- on the full screen each app has its own numbers (places.lua), checked apart: here the touch is already on the grid of the game
local function raw(x,y) if not (mods.ui and mods.ui.whole and not REAL) or y>=396 or y<100 and y>=0 then return false end
  if not GRID then GRID=mods.ui.grid; mods.ui.grid=function(x,y,no) if not mods.ui.whole or REAL then return GRID(x,y,no) end return x*4/7,(y>=448 and y-168 or y)*4/7 end end return true end
function spot(x,y) if mods.ui and mods.ui.whole and not REAL then if y>=396 then return x,math.max(y,450) end if y<100 and y>=0 then return x,y*20//100 end return 168,240 end
  if not (mods.ui and mods.ui.wide) then return x,y end
  if y>=396 then return x<168 and 336-(84-(x-84)//2) or 84+(x-252)//2, math.max(y,420) end
  if y<100 and y>=0 then return x,y*20//100 end
  return 327-math.floor((y-100)*8/7), 20+math.floor(x*8/7) end
-- the box around the screen lying down is the first one that holds the finger
function around() for i=1,id do local o=OBJS[i]; if o.kind=="Object" and o.f&2~=0 and o.f&16384==0 then AROUND=i return end end end
function hit(x,y) return find(spot(x,y)) end
local function aim(x,y) if raw(x,y) then PX,PY=x,y-100; if PY>=280 then PY=PY+168 end else PX,PY=spot(x,y) end end
function down(x,y) T0=find(spot(x,y)); aim(x,y); send(T0,1) end
function to(x,y) if mods.ui.whole and not REAL and y<100 and y>=0 and T0.p.y==20 then PX,PY=x,-1 else aim(x,y) end send(T0,2) end
function up() send(T0,8); send(T0,7) end
function frames(n) for _=1,n do for _,t in ipairs(TIMERS) do if t.period==33 and not t.paused then t.cb(t) end end end end
function moving() for _,t in ipairs(TIMERS) do if t.period==33 then return not t.paused end end end
function tap(x,y) down(x,y); up() end
function vibs() local s=table.concat(VIB," "); VIB={}; return s end
function texts() local r={}; for i=1,id do local o=OBJS[i]; if o.kind=="Label" and not hidden(o) then r[#r+1]=o.p.text end end return table.concat(r," | ") end
-- in the order LVGL draws: children over their parent, the newer ones over their siblings
-- and each one is only seen inside its parent (the last four columns)
function dump() local r,kids={},{}; for i=1,id do local k=OBJS[i].parent or 0; kids[k]=kids[k] or {}; table.insert(kids[k],OBJS[i]) end
  local function walk(o,px,py,a,b,c,d) if o.f&1~=0 then return end local p=o.p; local x,y=px+(p.x or 0),py+(p.y or 0)
    r[#r+1]=table.concat({o.kind,x,y,p.w or p.width,p.h or 0,p.src or "",p.bg_opa or 0,p.bg_color or 0,p.text_color or 0,p.text_font or 0,((p.text or ""):gsub("\n","\\n")),a,b,c,d},"\t")
    a,b,c,d=math.max(a,x),math.max(b,y),math.min(c,x+(p.w or p.width)),math.min(d,y+(p.h or 480)); if a>=c or b>=d then return end
    for _,k in ipairs(kids[o] or {}) do walk(k,x,y,a,b,c,d) end end
  for _,o in ipairs(kids[0]) do walk(o,0,0,0,0,336,480) end if mods.ui.wide then r[#r+1]="wide" end return table.concat(r,"\n") end
function hex(n) return (DISK[n]:gsub(".",function(c) return ("%02x"):format(c:byte()) end)) end
function pictures() local r={}; for k in pairs(DISK) do if k:match("^/data/miketch_.*bin$") or k:match("^/tmp/.*png$") then r[#r+1]=k end end table.sort(r); return #r.." "..(r[1] or "") end
function count() local n=0; for i=1,id do if not hidden(OBJS[i]) then n=n+1 end end return n.." of "..id end
