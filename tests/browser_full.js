// The touches of the full screen, in the simulator. In the page of the simulator: testFull()
window.testFull=()=>{settings.screen='full'; draw(); const keep={...localStorage}, bad=[], R={}; let n=0;
 window.requestAnimationFrame=()=>0; CV.setPointerCapture=()=>{};
 const fr=k=>{for(let i=0;i<k;i++){timer.tick(); alarm.frame(); if(apps[cur]!==alarm) apps[cur].frame?.(); nav.frame(); change.frame();} draw();};
 const ev=(t,x,y)=>{const r=CV.getBoundingClientRect(); CV.dispatchEvent(new PointerEvent(t,{bubbles:true,buttons:t==='pointerup'?0:1,pointerId:1,clientX:r.left+(x+.01)*r.width/P.W,clientY:r.top+(y+.01)*r.height/P.H}));};
 const tap=(x,y)=>{ev('pointerdown',x,y); fr(1); ev('pointerup',x,y); fr(1);};
 const drag=(a,b)=>{ev('pointerdown',...a); fr(1); ev('pointermove',...b); fr(1); ev('pointerup',...b); fr(1);};
 const open=a=>{change.phase='idle'; apps[cur].leave?.(); cur=apps.indexOf(a); a.enter?.(); draw();};
 const ok=(what,v)=>{n++; if(!v) bad.push(what);};
 open(memo); memo.pad.clear(); drag([112,140],[212,140]); ok('memo draws',memo.pad.ink[padIndex(25,25)]&&memo.pad.ink[padIndex(50,25)]&&memo.pad.ink[padIndex(37,25)]);
 tap(90,380); ok('memo eraser',memo.pen===0); drag([112,140],[212,140]); ok('memo erases',!memo.pad.ink.some(v=>v)); tap(250,380); ok('memo pencil',memo.pen===1);
 open(pedometer); pedometer.steps=77; tap(168,280); ok('pedometer resets',pedometer.steps===0);
 open(friends); ev('pointerdown',200,300); ok('friends',friends.x===100&&friends.y===150&&friends.held); ev('pointerup',200,300); fr(200);
 ok('friends inside',friends.mons.every(m=>m.x>=-27&&m.x<=178&&m.y>=-39&&m.y<=232));
 open(dowsing); dowsing.items=[{x:2,y:8,r:2,known:false,seen:null}]; const p=dowsing.spot(dowsing.items[0]); tap(2*p[0]+10,2*p[1]); ok('dowsing wave',dowsing.x===p[0]+5&&dowsing.y===p[1]); fr(18); ok('dowsing finds',dowsing.items[0]?.known);
 open(berrySearcher); tap(100,100); ok('berry',berrySearcher.look>=0);
 open(daycare); tap(100,100); ok('daycare',daycare.look>=0);
 open(pokemonHistory); tap(100,200);
 open(analog); ev('pointerdown',100,100); draw(); ok('analog light',C===LIT); ev('pointerup',100,100);
 open(link); tap(100,100); ok('link',link.sub==='search'); fr(65); ok('link status',link.sub==='status');
 open(coin); tap(168,354); ok('coin',coin.spin>=0); fr(200); ok('coin stops',coin.spin<0);
 open(moveTester); const M=(x,y)=>[2*x,2*y]; const a0=[moveTester.atk,moveTester.def1,moveTester.def2];
 for(const [x,y,k] of [[12,176,'atk'],[100,176,'atk'],[64,34,'def1'],[152,34,'def1'],[64,66,'def2'],[152,66,'def2']]){const b=moveTester[k]; tap(...M(x,y)); ok('move '+k+x,moveTester[k]!==b);}
 open(calendar); {const {first,days,m,y}=calendar.info(); let good=true; for(let d=1;d<=days;d++){const i=first+d-1, b=calendar.marks(m,y).includes(d); tap(24*(i%7)*2+24,2*(FIRST+WEEK*(i/7|0)+8)); good&&=calendar.marks(m,y).includes(d)!==b;} ok('calendar',good);}
 open(dotArtist); {const top=dotArtist.more[2*24+3], mid=dotArtist.dots[4*24+3], low=dotArtist.more[288-24+3]; tap(3*14+7,2*14+7); tap(3*14+7,10*14+7); tap(3*14+7,437);
  ok('dot top',dotArtist.more[2*24+3]===top%4+1); ok('dot middle',dotArtist.dots[4*24+3]===mid%4+1); ok('dot bottom',dotArtist.more[288-24+3]===low%4+1);}
 open(roulette); roulette.pad.clear(); roulette.pad.open(); drag([120,80],[180,80]); ok('roulette draws',roulette.pad.ink[padIndex(28,17)]&&roulette.pad.ink[padIndex(43,17)]);
 tap(72,380); ok('roulette spins',roulette.sub==='spin'); fr(80); tap(168,380); ok('roulette stops',roulette.sub==='stop'); fr(400); ok('roulette stopped',roulette.sub==='draw'); tap(264,380); ok('roulette clears',!roulette.pad.ink.some(v=>v));
 open(trainerCounter); for(const i of [1,2,3]){tap(2*(STEP[i][0]+32),2*(STEP[i][1]+40)); ok('podium'+i,trainerCounter.jump===i); fr(20);}
 open(colorChanger); const t0=colorChanger.theme; for(let i=0;i<8;i++){tap(2*(28+16*i),358); ok('color'+i,colorChanger.theme===i);} colorChanger.theme=t0;
 open(matchup); const l0=matchup.left; tap(56,360); fr(2); ok('match left',matchup.left!==l0); const r0=matchup.right; tap(280,360); fr(2); ok('match right',matchup.right!==r0); tap(168,350); fr(2); ok('match button',matchup.sub!=='pick'); fr(300);
 open(stopwatch); stopwatch.total=0; tap(168,280); ok('stopwatch',stopwatch.running); tap(168,280); ok('stopwatch stops',!stopwatch.running);
 open(alarm); alarm.on=false; alarm.h=5; alarm.m=5; tap(120,2*(104-20)+80-24); const h1=alarm.h; tap(2*60,2*(104+16)); tap(2*108,2*(148+16)); ok('alarm arrows',alarm.h!==5&&alarm.m===4); tap(2*68,400); ok('alarm on',alarm.on); tap(2*100,400); ok('alarm off',!alarm.on);
 open(settings); const s0={...settings}; tap(2*128,2*136); ok('settings buttons',settings.buttons!==s0.buttons&&settings.case===s0.case); tap(2*40,2*188); ok('settings vib',settings.vibration!==s0.vibration); settings.vibration=s0.vibration;
 settings.buttons='touch'; open(counter); const red=()=>{draw(); return X.getImageData(100,470,1,1).data[0]>200;}; ok('hidden',!red()); ev('pointerdown',250,470); fr(1); ok('back while touched',red()); ev('pointerup',250,470); fr(60); ok('hidden, and they change the app',!red()&&apps[cur]===analog); settings.buttons='hide'; open(counter); ev('pointerdown',250,470); fr(1); ok('never seen, not even while touched',!red()); ev('pointerup',250,470); fr(60); ok('and they still change the app',!red()&&apps[cur]===analog); settings.buttons=s0.buttons;
 {const g=G, b=settings.buttons, look=()=>{small(settings); return LG.getImageData(8,84,64,16).data.join();}; settings.screen='vertical'; const caseName=look(); settings.screen='full'; ok('settings in small: BUTTONS, not CASE',look()!==caseName&&G===g); settings.buttons=b;}
 // anything, anywhere
 let seed=7; const rnd=k=>(seed=(seed*1103515245+12345)&0x7fffffff,seed>>8)%k; let steps=0;
 try{for(;steps<2500;steps++){const x=rnd(336), y=rnd(100)<8?456:rnd(448); if(rnd(3)) tap(x,y); else drag([x,y],[rnd(336),rnd(480)]); if(rnd(4)===0) fr(rnd(30)); if(rnd(20)===0) pedometer.walk(rnd(300));}}catch(e){bad.push('random '+steps+' '+e.stack);}
 localStorage.clear(); for(const q in keep) localStorage.setItem(q,keep[q]);
 return n+' checks, failed: '+JSON.stringify(bad)+', random actions '+steps;};
