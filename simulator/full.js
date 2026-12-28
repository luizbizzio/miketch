// Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
// https://github.com/luizbizzio/miketch
// The "full" screen, chosen in the Settings: standing up, no casing, small buttons at the bottom.
// An app has 336 x 448 pixels of the band. Its parts keep the shape and the proportions they have in the game: each app picks
// one scale for its drawing and only spreads it over the taller screen. Each app says here how it is drawn and what a touch
// means in the game's own screen, so that its rules stay the same. The band does the same (images.py and whole.lua).
const FW=336, FH=448;
const FC=document.createElement('canvas'); FC.width=FW; FC.height=480; // the last 32 rows are under the red buttons
const FG=FC.getContext('2d',{willReadFrequently:true}); FG.imageSmoothingEnabled=false;
const NOWHERE=[-99,-99];
const NUDGE=globalThis.NUDGE_??-.002; // when a pixel of the band falls between two of the game, take the second one, as images.py does
const zoom=(s,x=0,y=0,by=s%1?NUDGE:0)=>G.setTransform(s,0,0,s,x+by,y+by); // from here on: s pixels of the band for each one of the game
const snap=(s,x,y,at)=>zoom(s,...at.map((v,i)=>Math.round((i?y:x)+s*v))); // what moves always starts on a whole pixel
const cut=(img,sx,sy,w,h,x,y)=>G.drawImage(img,sx,sy,w,h,x,y,w,h);
const box=(color,x,y,w,h)=>{G.fillStyle=color; G.fillRect(x,y,w,h);};
const bare=()=>settings.buttons!=='show'; // the red buttons are hidden: 32 more pixels are seen
function key(x,y,w,h,down){ // a button as the game draws them: outline, face, and an edge that goes away when it is down
  if(down){box(INK,x,y+4,w,h-4); box(C.lcd,x+2,y+6,w-4,h-8); return;}
  box(INK,x,y,w,h); box(C.lcd,x+2,y+2,w-4,h-4); box(C.dark,x+2,y+h-6,w-4,2); box(C.mid,x+2,y+h-4,w-4,2);}

// ---- Digital Watch: the minutes under the hours ----
digital.full={at:(x,y)=>[x/2,y/2], draw(){const bg=C===LIT?watchBgLit:watchBg; if(!ready(bg)) return; zoom(2);
  const more=bare()?16:0; cut(bg,0,0,168,4,0,0); cut(bg,0,119,168,41,0,183+more); // the ground stays at the edge, the numbers between it and the top
  const {h,m}=getTime(); G.fillStyle=C.dark;
  [h/10|0,h%10,m/10|0,m%10].forEach((n,i)=>DIG[n].forEach((bits,r)=>{for(let c=0;c<4;c++) if(bits&(8>>c)) G.fillRect(44+48*(i%2)+8*c,14+more/2+88*(i>>1)+8*r,8,8);}));}};

// ---- Calculator: four by five, square keys, and a display as wide as they are ----
const PLACES={C:[0,0],'/':[1,0],'*':[2,0],'-':[3,0], 7:[0,1],8:[1,1],9:[2,1],'+':[3,1,1,2], 4:[0,2],5:[1,2],6:[2,2],
  1:[0,3],2:[1,3],3:[2,3],'=':[3,3,1,2], 0:[0,4,2,1],'.':[2,4]};
const KEYX=24, KEYY=74, keyBox=k=>{const [c,r,w=1,h=1]=PLACES[k]; return [36*c,36*r,36*w,36*h];};
calculator.full={
  at(X,Y){const x=(X-KEYX)/2, y=(Y-KEYY)/2;
    for(const k in PLACES){const [a,b,w,h]=keyBox(k); if(x>=a&&x<a+w&&y>=b&&y<b+h) return [KEYS[k][0]+8,KEYS[k][1]+8];} return NOWHERE;},
  draw(){if(!ready(calcBg,calcNum)) return; zoom(1.5,24,18); cut(calcBg,2,4,188,24,2,4);
    if(calc.showOp) cut(calcNum,16*'-+*/'.indexOf(calc.showOp),16,16,16,8,8);
    [...(calc.show??'')].forEach((ch,i,a)=>cut(calcNum,16*'0123456789.-?'.indexOf(ch),0,16,16,24+16*(MAX-a.length+i),8));
    zoom(2,KEYX,KEYY);
    for(const k in PLACES){const [x,y,w,h]=keyBox(k), down=calc.held===k; key(x+1,y+1,w-2,h-2,down);
      const [a,b]=KEYS[k]; cut(calcBg,a+10,b+7,11,12,x+(w>>1)-6,y+(h>>1)-8+(down?4:0));}}};

// ---- Pokemon List: the same shelves, one more row's height between them ----
const seat=i=>[10+84*(i%2),72*(i>>1)-2];
pokemonList.full={
  at(X,Y){const x=X/2, y=Y/2, i=(x/84|0)+2*Math.min(y/72|0,2), [a,b]=seat(i), [c,d]=pokemonList.place(i); return [x-a+c,y-b+d];},
  draw(){if(!ready(partyBg,partyItem,icons)) return; zoom(2);
    WORLD.team.forEach((p,i)=>{const [x,y]=seat(i), j=pokemonList.jump; cut(partyBg,14,46,68,12,x-2,y+58);
      monAt(p.id,x,y+(j?.slot===i?j.shown:0)); if(p.item) G.drawImage(partyItem,x+52,y+45);});}};

// ---- Kitchen Timer: Snorlax and the numbers at the same scale, sitting behind the buttons ----
const SNY=60, BELLY=38, LOW=20; // where the head starts; rows of belly added; how much lower the numbers are
timer.full={
  at(X,Y){if(Y>=392) return [X/1.75,144]; const x=(X+24)/2, y=(Y-SNY)/2-LOW; return y>=60&&y<128?[x,y]:NOWHERE;},
  draw(){if(!ready(digitsImg,timerBg,timerImg)) return; const st=timer.state; zoom(2,-24,SNY);
    cut(timerBg,0,0,192,110,0,0); for(let y=110;y<110+BELLY;y++) cut(timerBg,0,110,192,1,0,y); cut(timerBg,0,110,192,18,0,110+BELLY);
    box(C.lcd,90,84,12,20); // its colon goes with the numbers
    let l=st==='EDIT', r=l; if(st==='RING'||st==='HUSH'){l=!timer.beat||timer.beat%2===1; r=!timer.beat||timer.beat%2===0;}
    if(r) cut(timerImg,0,0,64,64,128,8); else cut(timerImg,64,0,64,64,120,16);
    if(l) cut(timerImg,128,0,64,64,0,8); else cut(timerImg,192,0,64,64,8,16);
    const xs=[56,72,104,120]; xs.forEach((x,i)=>drawNum(timer.digits[i],x,80+LOW)); cut(timerBg,90,84,12,20,90,84+LOW);
    if(st==='EDIT'){const f=128+16*(Math.floor(Date.now()/(10*FRAME))%2); for(const x of xs){cut(timerImg,f,96,16,16,x,64+LOW); cut(timerImg,f,112,16,16,x,112+LOW);}}
    zoom(1.75,0,392); const down=[st==='RUN'||st==='RING',st==='EDIT'||st==='PAUSE'||st==='HUSH',false];
    for(let i=0;i<3;i++){const k=2*i+(down[i]||timer.held===i?1:0); cut(timerImg,k%4*64,64+(k>>2)*32,64,32,64*i,0);}}};

// ---- Marking Map: the map, and the markers in a row under it ----
const MS=1.875, MX=-14, MY=38, ROW=183, inTray=(x,y)=>y>=146&&x>=88;
const mapPlace=([x,y])=>inTray(x,y)?[97+(x-144)*1.625,ROW+(y-152)]:[x,y];
markingMap.full={
  at(X,Y){const x=(X-MX)/MS, y=(Y-MY)/MS;
    return y>=167?[Math.max(88,Math.min(144+(x-97)/1.625,191)),Math.max(146,Math.min(152+(y-ROW)/4,158))]:[x,Math.min(y,x>=88?145:158)];},
  draw(){if(!ready(mapBg,mapImg,mapMarks)) return; zoom(MS,MX,MY); cut(mapBg,0,0,192,158,0,0);
    for(const i of [...markingMap.order].reverse()){const [x,y]=mapPlace(markingMap.at[i]); snap(MS,MX,MY,[x-16,y-16]); frameOf(mapImg,i+(i===markingMap.held?6:0),32,32,0,0);}
    if(markingMap.n%30<15){snap(MS,MX,MY,world.at()); frameOf(mapMarks,0,16,16,0,0);}}};

// ---- Counter: the game's own arrangement, larger ----
counter.full={
  at:(X,Y)=>[(X+72)/2.5,(Y-24)/2.5],
  draw(){if(!ready(counterBg,counterImg,digitsImg)) return; zoom(2.5,-72,24);
    cut(counterBg,48,16,96,64,48,16); [...String(counter.value).padStart(4,'0')].forEach((n,i)=>drawNum(+n,64+16*i,32));
    frameOf(counterImg,counter.held?1:0,64,64,66,80);}};

// ---- apps made of pieces of the game's own screen ----
// [x, y, width, height] there, [x, y] here, and the size here when it is stretched (only plain edges are)
const LG=LC.getContext('2d',{willReadFrequently:true});
function small(app){const g=G; G=LG; G.fillStyle=C.lcd; G.fillRect(0,0,GW,GH); app.draw(); G=g;}
const pieces=(app,s,list,first=()=>{},then=()=>{})=>app.full={
  at(X,Y){const x=X/s, y=Y/s, p=list.find(([,,w,h,a,b,W=w,H=h])=>x>=a&&x<a+W&&y>=b&&y<b+H); return p?[p[0]+(x-p[4])*p[2]/(p[6]??p[2]),p[1]+(y-p[5])*p[3]/(p[7]??p[3])]:NOWHERE;},
  draw(){small(app); zoom(s); first(); for(const [x,y,w,h,a,b,W=w,H=h] of list) G.drawImage(LC,x,y,w,h,a,b,W,H); then();}};

// the head and the slider
pieces(colorChanger,2,[[12,0,168,112,0,26],[12,112,168,44,0,160]]);
// the one being hit above, the one that hits below, the strength between them, the words at the bottom
pieces(moveTester,2,[[80,0,112,96,52,10],[14,10,66,44,2,84],[0,66,79,30,0,130],[0,96,113,32,0,160],[0,128,130,32,0,192],[154,128,38,32,130,192]]);
// Loudred, and the switch lying down under it
pieces(alarm,2,[[0,0,160,160,4,16],[160,56,32,32,52,184],[160,88,32,32,84,184],[164,36,24,20,20,190],[164,120,24,20,124,190]],()=>{box(C.dark,0,176,168,48);
  G.drawImage(LC,0,54,1,106,0,70,4,106); G.drawImage(LC,159,54,1,106,164,70,4,106);
  const k=alarm.ringing()?(alarm.n>>1)%2:0; // the game cuts the ears at its edge: here the circles go on, turned around their middle
  for(const side of [1,-1]) for(const fx of [1,-1]) for(const fy of [1,-1]){G.save(); G.translate(84-side*72,24); G.scale(side*fx,fy); frameOf(alarmImg,k,64,64,-8,-8); G.restore();}});
// more sky and more water; the button comes closer to the two of them
pieces(matchup,2,[[12,0,168,30,0,18],[12,30,168,72,0,54],[4,102,60,58,0,146],[72,102,48,58,60,146],[128,102,60,58,108,146],
  [12,0,168,1,0,0,168,18],[12,30,168,1,0,48,168,6],[4,159,60,1,0,204,60,20],[128,159,60,1,108,204,60,20]],()=>box(C.mid,0,126,168,20),
  ()=>{const m=matchup.mons(); if(!ready(icons)) return; if(m.length) monAt(m[matchup.left].id,-4,136,0,true); if(m.length>1) monAt(m[matchup.right].id,108,136);});
// title and lines; each name over its box
pieces(settings,2,[[12,4,168,28,0,18],...[[36,36],[76,24],[116,54]].flatMap(([y,w],i)=>[[74,y,112,32,28,68+52*i],[7,y+8,w+2,16,83-(w>>1),50+52*i]])],()=>box(C.mid,0,0,168,4),
  ()=>{box(C.lcd,52,102,64,16); cut(settingsText,0,160,64,16,52,102);}); // BUTTONS, instead of CASE

// ---- Memo Pad: the tools under the paper, lying down ----
function tool(k,x,y,down){const src=down?k?3:2:k?1:0; // the button is ours, the picture on it is the game's
  box(C.mid,x,y,76,32); box(INK,x,y+(down?4:0),76,down?28:32); box(down?C.lcd:C.mid,x+2,y+(down?6:2),72,down?24:22);
  if(!down){box(INK,x+2,y+24,72,2); box(C.dark,x+2,y+26,72,4);}
  G.save(); G.translate(x+38,y+(down?18:13)); G.rotate(-Math.PI/2); G.drawImage(memoImg,32*src+5,down?18:16,20,50,-10,-25,20,50); G.restore();}
memo.full={
  at:(X,Y)=>Y>=350?[170,X<168?40:120]:[(X-12)/2,(Y-40)/2],
  draw(){if(!ready(memoBg,memoImg)) return; zoom(2,12,40); box(C.mid,-6,-20,168,224); box(C.dark,-2,-2,160,154); box(C.lcd,0,0,156,150);
    memo.pad.draw(); tool(0,0,160,!memo.pen); tool(1,80,160,!!memo.pen);}};

// ---- Pedometer and Coin Toss: the game's own arrangement, larger ----
pedometer.full={
  at:(X,Y)=>[(X+72)/2.5,(Y-24)/2.5],
  draw(){if(!ready(pedoBg,pedoImg,digitsImg)) return; zoom(2.5,-72,24); cut(pedoBg,40,20,112,56,40,20);
    frameOf(pedoImg,pedometer.btn.held<0?0:1,64,64,66,80); [...String(pedometer.steps).padStart(5,'0')].forEach((n,i)=>drawNum(+n,56+16*i,32));}};
coin.full={
  at:(X,Y)=>[(X+72)/2.5,(Y-34)/2.5],
  draw(){if(!ready(coinBg,coinImg)) return; zoom(2.5,-72,34); G.drawImage(coinBg,0,0); snap(2.5,-72,34,[64,Math.floor(coin.y)-32]); frameOf(coinImg,coinFace(),64,64,0,0);}};

// ---- Friendship Checker: a larger field ----
const FIELD=[-26,177,-38,231]; // the edges of the field, as in EDGE
{const enter=friends.enter; friends.enter=function(){enter.call(this); if(P===LAYOUTS.full) for(const m of this.mons){m.x=m.x<96?40:128; m.y=m.y*1.4+5;}};}
friends.full={at:(X,Y)=>[X/2,Y/2], draw(){zoom(2); friends.draw();}};

// ---- Dowsing Machine: more tiles ahead and behind ----
const RADAR={x:84,get y(){return bare()?120:112;},left:4,right:164,top:6,get bottom(){return bare()?234:218;},ahead:9,behind:8}; // always in the middle of what is seen
dowsing.full={
  at:(X,Y)=>[X/2,Y/2],
  draw(){if(!ready(dowBg,dowImg,digitsImg)) return; zoom(2); const d=dowsing, n=d.n;
    for(let y=0;y<(bare()?240:224);y++){const k=y-RADAR.y, far=Math.abs(k); cut(dowBg,12,85+(far<6?k:Math.sign(k)*(17+(far-6)%11)),168,1,0,y);} // one tile after the other
    if((n>=18&&n<28)||(n>=38&&n<48)) for(const i of d.items.slice().reverse()) if(i.seen) frameOf(dowImg,14+i.r,128,128,i.seen[0]-64,i.seen[1]-64);
    if(n>=0&&n<18) frameOf(dowImg,WAVE[n],128,128,d.x-64,d.y-64);
    if(d.score) [...String(d.found).padStart(3,'0')].forEach((c,i)=>drawNum(+c,102+16*i,12));}};

// ---- Berry Searcher: the Marking Map's place, and the words under it ----
berrySearcher.full={at:(X,Y)=>[X,Y], draw(){small({draw:berryMap}); snap(MS,MX,MY,[61,ROW-8]); cut(LC,104,144,72,16,0,0); zoom(MS,MX,MY); LG.fillStyle=C.lcd; LG.fillRect(100,142,92,18); cut(LC,0,0,192,160,0,0);
    if(berryHere()){snap(MS,MX,MY,world.at()); frameOf(mapMarks,0,16,16,0,0);}}};

// ---- Day-Care Checker: the egg in front of the two ----
daycare.full={
  at:(X,Y)=>[X/2,Y/2],
  draw(){if(!ready(careBg,careNum,icons,icons2)) return; zoom(2); const l=daycare.look, size=l<0?0:l<2?10:10-Math.floor((l-1)/4);
    box(C.dark,0,0,168,62); for(const i of [0,1]) cut(careBg,4+104*i,8,20,32,7+84*i,18);
    cut(careBg,12,98,168,30,0,116); box(C.mid,0,146,168,78);
    mosaic(size,2); if(size>3) return; const mons=daycare.seen.mons;
    mons.forEach(([id,level,sex],i)=>{monAt(id,i?96:8,102,Math.floor(daycare.n/10)%2,!i);
      [...String(level).padStart(3)].forEach((d,k)=>{if(d!==' ') frameOf(careNum,+d,16,16,84*i+22+16*k,26);});
      if(sex==='m'||sex==='f') frameOf(careNum,sex==='f'?11:10,16,16,84*i+67,26);});
    if(daycare.seen.egg) monAt(EGG,52,146);}};

// ---- Pokemon History: three by four ----
pokemonHistory.full={
  at:(X,Y)=>Y>=60&&Y<440?[20,20]:NOWHERE,
  draw(){if(!ready(historyBg,icons)) return; zoom(2); cut(historyBg,44,0,104,16,32,10); world.history.forEach((id,i)=>monAt(id,52*(i%3),49*Math.floor(i/3)+9));}};

// ---- Analog Watch ----
analog.full={at:(x,y)=>[x,y], draw(){small(analog); zoom(2,-32,bare()?72:56); cut(LC,24,8,152,152,24,8);}};

// ---- Link Searcher: the words above, the moving bar below ----
link.full={
  at:(X,Y)=>[X/2,Y/2],
  draw(){small(link); zoom(2); const s=link.sub; cut(LC,32,110,128,48,20,160);
    if(s==='status'){cut(LC,40,0,112,26,28,20); for(let i=0;i<4;i++){const y=32+16*i; cut(LC,4,y,120,16,8,58+22*i); cut(LC,152,y,26,16,134,58+22*i);}}
    else if(s==='intro'){cut(LC,40,0,112,26,28,30); cut(LC,12,54,168,24,0,84);}
    else cut(LC,12,4,168,106,0,40);}};

// ---- Calendar: taller weeks ----
const WEEK=30, FIRST=45, calRow=y=>Math.floor((y-FIRST+7)/WEEK);
calendar.full={
  at(X,Y){const r=calRow(Y/2); return r<0||r>5?NOWHERE:[X/2+12,32+24*r];},
  draw(){if(!ready(calBg,calImg)) return; const {y:year,m,today,first,days}=calendar.info(), marks=calendar.marks(m,year); zoom(2,-24,0);
    box(C.mid,12,0,168,32); cut(calBg,0,0,192,18,0,14); cut(calImg,32*m,0,32,16,80,14);
    for(let d=1;d<=days;d++){const i=first+d-1, x=16+24*(i%7), y=FIRST+WEEK*Math.floor(i/7), row=i%7?16:32;
      if(marks.includes(d)) cut(calImg,112,16,16,16,x,y);
      if(d>9) cut(calImg,8*(d/10|0),row,8,16,x,y); cut(calImg,8*(d%10),row,8,16,x+8,y);
      if(d===today) cut(calImg,128,16,32,32,x-8,y-8);}}};

// ---- Dot Artist: twelve more rows of dots ----
dotArtist.full={at:(X,Y)=>[X/1.75,(Y-84)/1.75], draw(){const shade=[C.lcd,C.mid,C.dark,INK], a=dotArtist; zoom(1);
  [...a.more.slice(0,144),...a.dots,...a.more.slice(144)].forEach((d,i)=>box(shade[d-1],i%24*14,Math.floor(i/24)*14,14,14));}};

// ---- Roulette: the buttons under the wheel ----
roulette.full={
  at(X,Y){if(Y>=330) return [170,[34,80,126][Math.max(0,Math.min(2,Math.floor((X-24)/96)))]]; const x=(X-8)/2; return x<151?[x,(Y-12)/2]:NOWHERE;},
  draw(){if(!ready(rouletteBg,rouletteImg)) return; zoom(2,8,12); roulette.pad.draw(); cut(rouletteBg,0,0,140,160,0,0);
    G.save(); G.translate(160,0); G.scale(-1,1); cut(rouletteBg,0,0,20,160,0,0); G.restore(); // the right edge of the wheel is the left one, without the line
    for(const b of [[-4,-6,4,224],[160,-6,4,224],[0,-6,160,6],[0,160,160,58]]) box(C.mid,...b);
    drawHand(HANDS.spinner,roulette.angle,0,80,80);
    const down=roulette.pressed();
    for(const i of [0,1,2]) frameOf(rouletteImg,2*i+(down[i]?1:0),40,40,12+48*i,166);}};

// ---- Trainer Counter: a taller podium ----
const STEP=[[36,2,112,34],[52,88,68,176],[108,104,128,192],[-4,112,16,200]]; // like PODIUM
trainerCounter.full={
  at(X,Y){const x=X/2, y=Y/2, i=[1,2,3].find(i=>{const [a,b]=STEP[i]; return x>=a+4&&x<a+60&&y>=b+14&&y<b+50;}); return i?[PODIUM[i][0]+30,PODIUM[i][1]+30]:NOWHERE;},
  draw(){if(!ready(podiumBg,chainNum,icons,icons2)) return; zoom(2); const a=trainerCounter;
    box(C.mid,0,0,168,68); for(const [x,w,to] of [[4,56,0],[62,22,56],[90,12,78],[108,22,90],[132,56,112]]){cut(podiumBg,x,78,w,82,to,134);} box(C.mid,0,216,168,8);
    const all=[world.chain?[world.chain,world.count]:null,...world.best.map((n,i)=>[WORLD.team[i].id,n])];
    for(const i of [0,1,2,3]) if(all[i]) [...String(all[i][1]).padStart(3)].forEach((d,k)=>{if(d!==' ') frameOf(chainNum,+d,8,16,STEP[i][2]+8*k,STEP[i][3]);});
    for(const i of [3,2,1,0]) if(all[i]){const up=a.jump===i&&i?Math.floor(24*Math.sin(11.25*a.n*(Math.PI/180))):0; monAt(all[i][0],STEP[i][0],STEP[i][1]-up,up>0?Math.floor(a.n/10):0);}}};

// ---- Stopwatch: Voltorb larger, and the numbers as wide as they can be ----
stopwatch.full={
  at:(X,Y)=>[(X+72)/2.5,(Y-34)/2.5],
  draw(){if(!ready(swBg,swImg,swBtn,digitsImg)) return;
    zoom(1.75,0,62); cut(swBg,0,8,192,32,0,8);
    zoom(2.5,-72,34); swFace();
    zoom(1.75,0,62); const t=Math.floor(stopwatch.ms()/10);
    [t/360000%24,t/6000%60,t/100%60,t%100].forEach((v,i)=>{v=Math.floor(v); drawNum(v/10|0,8+48*i,8); drawNum(v%10,24+48*i,8);});}};

// ---- the red buttons can be hidden (Settings): the place is still theirs, and with "touch" they come back while they are touched ----
// What is seen there goes on with the bottom of each app: a color and, in some, a column of another one [color, x, width].
const UNDER=new Map([[digital,['mid']],[memo,['mid']],[daycare,['mid']],[moveTester,['ink']],[roulette,['mid']],
  [trainerCounter,['mid']],[matchup,['mid','lcd',120,96]],[alarm,['dark']]]);
function drawUnder(){const shade=k=>k==='ink'?INK:C[k], [color,other,x,w]=UNDER.get(apps[cur])??['lcd'];
  box(shade(color),0,FH,FW,32); if(other) box(shade(other),x,FH,w,32);}

LAYOUTS.full={W:336,H:480,x:0,y:0,w:336,h:448,
  open:20, // the top of the screen is left to the system: its panel is pulled from there
  start(){this.before=[[...EDGE],dowsing.view]; EDGE.splice(0,4,...FIELD); dowsing.view=RADAR; dotArtist.extra=6;},
  stop(){EDGE.splice(0,4,...this.before[0]); dowsing.view=this.before[1]; dotArtist.extra=0;},
  at(x,y){return apps[cur].full.at(2*x,2*y);}, // x and y come in pixels of half the size of the band
  draw(){const app=apps[cur], own=G;
    G=FG; zoom(1); box(C.lcd,0,0,FW,FH);
    drawUnder(); app.full.draw(); // whoever walks or jumps down there is still seen
    zoom(2); change.draw(168,224); zoom(1); if(change.closed()) box(CURTAIN,0,FH,FW,32); recolor(); G=own;
    X.imageSmoothingEnabled=false; X.drawImage(FC,0,0);
    if(bare()&&(settings.buttons==='hide'||nav.held<0&&!nav.seen)) return;
    // the two red buttons, from side to side, with the game's colors
    for(const i of [0,1]){const x=168*i, y=448, down=nav.held===i&&nav.look, q=(c,a,b,w,h)=>{X.fillStyle=c; X.fillRect(x+a,y+b,w,h);};
      const t=down?7:4, l=i?2:0; q('#080808',0,0,168,32); q(down===2?'#ff738c':'#ff424a',l,t,166,32-t); q('#ce314a',i?164:162,t,4,32-t);
      if(down!==2&&!i) for(let r=t;r<32;r+=2) q('#ff5a6b',0,r,46-(r>>1),2);}}};
