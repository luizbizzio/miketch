// Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
// https://github.com/luizbizzio/miketch
// Runs the face on the make-believe band of the tests and saves the screens that pictures.py turns into docs/.
// Usage: node tools/shots.js <folder with node_modules> <output folder>
const fs=require('fs'), path=require('path'), {LuaFactory}=require(path.resolve(process.argv[2],'node_modules/wasmoon')), out=process.argv[3]; fs.mkdirSync(out,{recursive:true});
const root=path.join(__dirname,'..'), dir=path.join(root,'face/app/lua'), files=fs.readdirSync(dir), read=f=>fs.readFileSync(path.join(dir,f),'utf8');
async function band(saved){
  const l=await new LuaFactory().createEngine(); l.global.set('js_src',f=>read(f)); l.global.set('js_hex',f=>fs.readFileSync(path.join(dir,f)).toString('hex')); l.global.set('js_disk',saved);
  await l.doString('FILES={'+files.map(f=>`["${f}"]=true`).join()+'}; SRC={'+files.filter(f=>f.endsWith('.lua')).map(f=>`["${f.slice(0,-4)}"]=js_src("${f}")`).join()+'}; DISK={["/data/miketch.txt"]=js_disk}');
  await l.doString(fs.readFileSync(path.join(root,'tests/band.lua'),'utf8')); await l.doString('function RUN(c) return assert(load(c))() end; assert(load(SRC.main,"@main"))()');
  const run=l.global.get('RUN'); run('SUB.timeHour(21*256); SUB.timeMinute(18*256);'); return run;}
const at=(x,y)=>`${Math.round(x*7/4)},${Math.round(y*7/4)+100}`, tap=(x,y)=>`tap(${at(x,y)});`;
const wrote=new Set();
function shot(run,name){const t=run('return dump()'); fs.writeFileSync(path.join(out,name+'.tsv'),t);
  for(const [p] of new Set(t.matchAll(/\/(data|app|tmp)\/\S+png/g))){const b=path.basename(p); if(files.includes(b)) continue; const own=/^(miketch_)?[twf]\d_/.test(b), to=own?b.replace('miketch_',''):`${name}-${b.replace('miketch_','')}`;
    if(own&&wrote.has(to)) continue; wrote.add(to); fs.writeFileSync(path.join(out,to),Buffer.from(run(`return hex("${p}")`),'hex'));}}
const stroke=points=>points.map((p,i)=>i?`to(${at(...p)}); frames(1);`:`down(${at(...p)});`).join(' ')+' up(); frames(1);';
const ring=(x,y,r,s=1,a=0,b=6.4)=>Array.from({length:17},(_,i)=>[x+r*Math.cos(a+(b-a)*i/16),y+r*s*Math.sin(a+(b-a)*i/16)]);
// a Poké Ball in the memo pad
const BALL=[ring(70,78,46),ring(70,78,12),[[24,78],[58,78]],[[82,78],[116,78]],ring(70,78,5)].map(stroke);
const STORY='story=001100000000000100000000000000010012\nrecords=015700310009\n';
// [app, name, what is saved, what is done]
const APPS=[[1,'watch'],[2,'calc','',[[64,112],[160,80],[96,80],[96,144],[32,112]].map(p=>tap(...p)).join('')],[3,'memo','',BALL.join('')+'advance(1);'],[4,'pedo','','SUB.healthStepCount(256); SUB.healthStepCount(8848*256); advance(2);'],[5,'party'],[6,'friends','','advance(6);'],
  [7,'dowsing','ground=1000000000206204201\n',tap(120,60)+'frames(27);'],[8,'berries'],[9,'care',STORY],[10,'history'],[11,'counter','',tap(98,110).repeat(26)],[12,'analog'],[13,'map'],[14,'link','',tap(90,100)+'advance(4);'],[15,'coin','',tap(96,128)+'frames(12);'],[16,'move'],
  [17,'calendar','',tap(100,60)+tap(150,110)],[18,'dots'],[19,'roulette','',`down(${at(80,80)}); to(${at(80,12)}); frames(2); up(); down(${at(80,80)}); to(${at(140,115)}); frames(2); up(); down(${at(80,80)}); to(${at(20,115)}); frames(2); up(); advance(1);`],[20,'podium',STORY],[21,'timer'],[22,'color'],[23,'matchup','',tap(96,132)+'frames(40);'],[24,'stopwatch','',tap(96,96)+'advance(83.4);'],[25,'alarm','alarmh=7\\nalarmm=30\\n']];
(async()=>{
  for(const [n,mode] of ['vertical','horizontal','full'].entries()) for(const color of ['pink','blue']) for(const [no,name,saved='',act=''] of APPS){
    if(color==='blue'&&n===2) continue; // there is no casing to paint
    const r=await band(`app=${no}\nzone=86400\nsetscreen=${n}\nsetcase=${color==='blue'?1:0}\n${saved}`); r('advance(0.5);'+act); shot(r,`${mode}_${color}_${name}`);}
  for(let i=0;i<8;i++) shot(await band(`app=1\nzone=86400\ntheme=${i}\n`),`theme_${i}`);
  for(const [hide,name] of ['shown','bare'].entries()){const r=await band(`app=21\nzone=86400\nsetscreen=2\nsetbuttons=${hide}\n`); shot(r,name+'_timer');} // both with the arrows, which blink
})();
