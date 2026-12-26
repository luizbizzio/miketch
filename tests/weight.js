// How much each app weighs: Lua instructions and calls to LVGL, on opening and per frame. Usage: node tests/weight.js <folder with node_modules> [screen: 0 vertical, 1 horizontal, 2 full]
const fs=require('fs'), path=require('path');
const {LuaFactory}=require(path.resolve(process.argv[2],'node_modules/wasmoon'));
const dir=path.join(__dirname,'../face/app/lua'), files=fs.readdirSync(dir), read=f=>fs.readFileSync(path.join(dir,f),'utf8');
const names=['watch','calculator','memo','pedometer','list','friends','dowsing','berry','care','history','counter','analog','map','link','coin','move','calendar','dots','roulette','chain','timer','color','matchup','stopwatch','alarm','settings'];
const busy={list:'tap(80,200)',friends:'down(168,240)',berry:'tap(168,240)',care:'tap(168,240)',chain:'',dowsing:'tap(195,170)',map:'down(182,366); STEP=function(i) to(20+(i*37)%300,110+(i*53)%260) end',link:'tap(100,200)',memo:'down(20,120); X=20; STEP=function(i) to(20+(i*37)%230,110+(i*53)%240) end',coin:'tap(168,324)',roulette:'tap(300,160)',timer:'',matchup:'tap(168,328)',stopwatch:'tap(168,268)',alarm:'',dots:'down(20,120); STEP=function(i) to(5+(i*37)%320,105+(i*53)%270) end'};
(async()=>{
  console.log('app'.padEnd(12),'open:  instr     calls | frame: instr  worst     calls worst | objects');
  for(let i=0;i<names.length;i++){
    const l=await new LuaFactory().createEngine(); l.global.set('js_src',f=>read(f)); l.global.set('js_hex',f=>fs.readFileSync(path.join(dir,f)).toString('hex'));
    await l.doString('FILES={'+files.map(f=>`["${f}"]=true`).join()+'}; SRC={'+files.filter(f=>f.endsWith('.lua')).map(f=>`["${f.slice(0,-4)}"]=js_src("${f}")`).join()+`}; DISK={["/data/miketch.txt"]="app=${(i+25)%26+1}\\nzone=86400\\nsetscreen=${+process.argv[3]||0}\\n"}`);
    await l.doString(fs.readFileSync(path.join(__dirname,'band.lua'),'utf8'));
    await l.doString('function RUN(c) return assert(load(c))() end; assert(load(SRC.main,"@main"))()');
    const run=l.global.get('RUN');
    console.log(names[i].padEnd(12),run(`
      local N,ON=0,false; local s=debug.sethook
      local function measure(fn) local n=0; CALLS=0; s(function() n=n+10 end,"",10); fn(); s(); return n,CALLS end
      tap(250,440); frames(12); local on,oc=0,0
      for i=1,40 do local n,c=measure(function() frames(1) end); if n>on then on,oc=n,c end end
      advance(0.3); STEP=nil; ${busy[names[i]]??''}
      local t,w,tc,wc,k=0,0,0,0,0
      for i=1,60 do local n,c=measure(function() if STEP then STEP(i) end frames(1) end); if moving() or n>100 then k=k+1; t=t+n; tc=tc+c; w=math.max(w,n); wc=math.max(wc,c) end end
      k=math.max(k,1)
      return string.format("%12d %9d | %13d %5d %8.1f %6d | %s",on,oc,t//k,w,tc/k,wc,count())`));
    l.global.close();
  }})();
