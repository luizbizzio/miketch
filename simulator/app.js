// Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
// https://github.com/luizbizzio/miketch
// The apps, as on the band, and the band itself. The page around it is in page.js.
const CV=document.getElementById('scr'), X=CV.getContext('2d');

// Pokétch green theme (the other seven: recolor()), the same ones as in data.js
const BLACK='#000000'; // pixels off on the AMOLED screen
const NORMAL={lcd:'#73b573',mid:'#528452',dark:'#395231'};
// backlight palette, on while the screen is pressed
const LIT={lcd:'#84e784',mid:'#63ad84',dark:'#398c6b'};
let pressed=false, C=NORMAL;

// Pokétch screen: 192x160 on the DS (24x20 tiles of 8x8). Apps draw ONLY on this grid.
const GW=192, GH=160, T=8;
const LC=document.createElement('canvas'); LC.width=GW; LC.height=GH;
let G=LC.getContext('2d',{willReadFrequently:true}); // full.js draws elsewhere for a while
// Where the screen (x, y, w, h) and the red buttons go on the band, which is W x H.
// vertical: edge to edge, 1.75x, so each 8x8 tile becomes exactly 14x14; centered, 100 px free above and below.
// horizontal: double size, exact pixels, and around it the game's own casing, which has the buttons at the right.
const LAYOUTS={vertical:{W:336,H:480,casing:'casing',x:0,y:100,w:336,h:280,nav:[40,416]},
  horizontal:{W:480,H:336,casing:'casing_wide',x:20,y:8,w:384,h:320,nav:[420,40]}};
let P=LAYOUTS.vertical;
function layout(){ // follows the Settings
  const now=LAYOUTS[settings.screen]; if(now===P) return;
  P.stop?.(); P=now; P.start?.(); CV.width=P.W; CV.height=P.H;}
// ---- Digital Watch digits: 4x9 tiles, one bit per tile (from the game tilemap) ----
const F=0b1111, L=0b1000, R=0b0001, M=0b1001, I=0b0010;
const DIG=[
 [F,M,M,M,M,M,M,M,F],[I,I,I,I,I,I,I,I,I],[F,R,R,R,F,L,L,L,F],[F,R,R,R,F,R,R,R,F],
 [M,M,M,M,F,R,R,R,R],[F,L,L,L,F,R,R,R,F],[F,L,L,L,F,M,M,M,F],[F,M,M,M,R,R,R,R,R],
 [F,M,M,M,F,M,M,M,F],[F,M,M,M,F,R,R,R,F]];
function drawDigit(col,row,n){G.fillStyle=C.dark;
  DIG[n].forEach((bits,r)=>{for(let c=0;c<4;c++)if(bits&(8>>c))
    G.fillRect((col+c)*T,(row+r)*T,T,T);});}
// background from the game files; the colon is part of it
const IMAGES=[]; // all of them
const loadImg=name=>{const i=new Image(); let n=0; i.onerror=()=>{if(n<9) setTimeout(()=>{i.src=artURL(name);},Math.min(300*2**n++,10000));}; i.src=artURL(name); IMAGES.push(i); return i;}; // see boot.js
const watchBg=loadImg('watch_bg.png'), watchBgLit=loadImg('watch_bg_lit.png');

// ---- calculator ----
const calcNum=loadImg('calc_num.png'); // 0-9 . - ? and, under them, - + * /
const INK='#102918', calcBg=loadImg('calc_bg.png');
// key: [x, y, width] on the DS grid, every key is 32 tall
const KEYS={7:[16,32,32],8:[48,32,32],9:[80,32,32],C:[112,32,64],
 4:[16,64,32],5:[48,64,32],6:[80,64,32],'+':[112,64,32],'-':[144,64,32],
 1:[16,96,32],2:[48,96,32],3:[80,96,32],'*':[112,96,32],'/':[144,96,32],
 0:[16,128,64],'.':[80,128,32],'=':[112,128,64]};
const MAX=10; // display digits

// The arithmetic is the game's own (calculator/value.c), limits and oddities included.
// Values are {s, neg, dp}: 64-bit unsigned digits, sign and number of decimal places.
const u64=v=>BigInt.asUintN(64,v), p10=k=>10n**BigInt(k);
const val=()=>({s:0n,neg:0,dp:0,bad:false});
const intLen=v=>Math.max(Math.min(String(v.s).length,MAX+1)-v.dp,1)+v.neg; // characters before the dot
const valLen=v=>intLen(v)+(v.dp?1+v.dp:0);
function simplify(v){ // drop trailing zeros, then cut decimals to fit the display
  while(v.dp&&v.s%10n===0n){v.s/=10n; v.dp--;}
  const extra=valLen(v)-MAX;
  if(v.dp&&extra>0&&extra<=v.dp){v.s/=p10(extra); v.dp-=extra;}
}
function align(x,y){const dp=Math.max(x.dp,y.dp);
  return [x,y].map(v=>({...v,s:u64(v.s*p10(dp-v.dp)),dp}));}
function compute(a,b,op,r){ // writes the result in r; false = it cannot be shown
  if(op==='*'){r.s=u64(a.s*b.s); r.dp=a.dp+b.dp; r.neg=a.neg^b.neg; simplify(r);}
  else if(op==='/'){
    if(!b.s){r.bad=true; return false;}
    const [x,y]=align(a,b); r.s=x.s/y.s; r.dp=0;
    const len=intLen(r); let rest=x.s%y.s;
    while(rest&&len+1+r.dp<MAX){rest=u64(rest*10n); r.s=u64(r.s*10n+rest/y.s); r.dp++; rest%=y.s;}
    r.neg=a.neg^b.neg;
  }else{
    const [x,y]=align(a,b); if(op==='-') y.neg^=1;
    const t=(x.neg?-x.s:x.s)+(y.neg?-y.s:y.s);
    if(!t) Object.assign(r,val(),{neg:x.neg&y.neg}); else{r.neg=t<0n?1:0; r.s=u64(t<0n?-t:t); r.dp=x.dp; simplify(r);}
  }
  return valLen(r)<=MAX;
}
function valText(v){ // null = does not fit, the display keeps what it had
  let t=String(v.s); if(v.dp){t=t.padStart(v.dp+1,'0'); t=t.slice(0,-v.dp)+'.'+t.slice(-v.dp);}
  if(!v.s) return t; if(v.neg) t='-'+t; return t.length>MAX?null:t;
}

// Same state machine as the game: A first number, OP operator, B second number, R result, ERR
let calc;
function calcReset(){calc={state:'A',a:val(),b:val(),r:val(),op:null,dot:false,show:null,showOp:null,held:null};}
calcReset();
function calcKey(k){
  const c=calc, isOp='+-*/'.includes(k);
  const show=v=>{c.show=valText(v)??c.show;};
  const clear=()=>{const h=c.held; calcReset(); calc.show='0'; calc.held=h;};
  const run=()=>{c.showOp=null;
    if(!compute(c.a,c.b,c.op,c.r)){c.state='ERR'; c.show='?'.repeat(MAX); return false;}
    c.dot=false; show(c.r); return true;};
  if(k==='C'){clear(); return;}
  if(c.state==='ERR'){ // only a digit, the dot or C leave the error screen
    if(isOp||k==='=') return;
    clear(); calcKey(k); return;
  }
  if(isOp){
    if(c.state==='B'&&!run()) return;
    if(c.state==='B'||c.state==='R') c.a={...c.r};
    c.op=c.showOp=k; c.dot=false; c.state='OP';
  }else if(k==='='){
    if(c.state==='A'){c.a=val(); return;} // like the game: the next digit starts over
    if(c.state==='OP') c.b={...c.a};
    if(c.state==='R') c.a={...c.r}; // "=" again repeats the last operation
    if(run()) c.state='R';
  }else{
    if(c.state==='OP'){c.b=val(); c.dot=false; c.state='B'; if(k==='.') c.show='0';}
    if(c.state==='R'){if(k==='.'){clear(); calcKey(k); return;} c.a=val(); c.dot=false; c.state='A';}
    if(k==='.'){c.dot=true; return;}
    const v=c.state==='A'?c.a:c.b;
    if(valLen(v)>=MAX) return;
    if(c.dot){v.s=u64(v.s*10n+BigInt(k)); v.dp++;} else if(!v.dp) v.s=u64(v.s*10n+BigInt(k));
    show(v);
  }
}
function drawCalc(){
  if(!ready(calcBg,calcNum)) return;
  G.drawImage(calcBg,0,0);
  if(calc.showOp) G.drawImage(calcNum,16*'-+*/'.indexOf(calc.showOp),16,16,16,8,8,16,16);
  if(calc.show){const t=calc.show; [...t].forEach((ch,i)=>
    G.drawImage(calcNum,16*'0123456789.-?'.indexOf(ch),0,16,16,24+16*(MAX-t.length+i),8,16,16));}
  if(calc.held){const [x,y,w]=KEYS[calc.held]; // pressed key: face moves 4 px down, no shadow
    G.fillStyle=C.lcd; G.fillRect(x,y,w,32);
    G.drawImage(calcBg,x,y,w,24,x,y+4,w,24);
    G.fillStyle=INK; G.fillRect(x,y+28,w-2,2);}
}
function keyAt(x,y){return Object.keys(KEYS).find(k=>{const [a,b,w]=KEYS[k];
  return x>=a&&x<a+w&&y>=b&&y<b+32;})||null;}
const calculator={name:'CALCULATOR',draw:drawCalc,
  // starts over when another app is chosen, not after an alert or a reload
  store(){const {held,...c}=calc; save('calc',JSON.stringify(c,(k,v)=>typeof v==='bigint'?v+'n':v));},
  leave(){calc.held=this.start=null; if(startsOver(this)){calcReset(); this.store();}},
  down(x,y){this.start=calc.held=keyAt(x,y); if(calc.held) vibrate('light');},
  move(x,y){if(keyAt(x,y)!==this.start) calc.held=this.start=null;},
  up(ok){const k=calc.held; calc.held=this.start=null; if(ok&&k){calcKey(k); this.store();}},
  key(e){let k=e.key==='Enter'?'=':e.key==='Escape'||e.key==='c'?'C':e.key===','?'.':e.key;
    if(!(k in KEYS)||e.ctrlKey||e.metaKey||e.altKey||(e.key==='Enter'&&e.target.tagName==='BUTTON')) return false;
    if(!e.repeat||'0123456789'.includes(k)){calcKey(k); this.store();}
    calc.held=k; return true;},
  keyup(){calc.held=null;}};

// ---- kitchen timer ----
// Same states as the game:
// EDIT, RUN, PAUSE, RING (arms drumming) and HUSH (alarm stopped, waiting for START or RESET).
const digitsImg=loadImg('digits.png'), timerBg=loadImg('timer_bg.png'),
      timerImg=loadImg('timer_sprites.png');
const FRAME=2000/59.8261; // the game updates once every 2 DS screen refreshes: 29.9 times per second
// on the band this becomes the vibration motor; here it shakes the device (and buzzes phones)
const deviceEl=document.querySelector('.device');
// light: a tap was taken; medium: something happened; strong: timer and alarm, the only ones left in "alarms" mode
const BUZZ={light:[10,1],medium:[30,2],strong:[80,4]}; // [ms, pixels on the page]
function vibrate(force){
  if(settings.vibration==='off'&&force!=='strong') return; // the alarm and the timer always do
  const [ms,px]=BUZZ[force]; if(navigator.userActivation?.hasBeenActive) navigator.vibrate?.(ms);
  deviceEl.style.setProperty('--buzz',px+'px'); deviceEl.classList.toggle('buzz-b',!deviceEl.classList.contains('buzz-b')); deviceEl.classList.add('buzz');}
function stopVibrate(){deviceEl.classList.remove('buzz','buzz-b');}
const timer={name:'KITCHEN TIMER',
  state:'EDIT', digits:[0,0,0,0], set:0, start:0, pausedAt:0, ringAt:0, beat:0, held:null, arrow:null,
  enter(){if(this.state==='RING'){this.ringAt=Date.now(); this.beat=0;}},
  leave(){this.held=this.arrow=null; stopVibrate();},
  show(sec){const m=sec/60|0, s=sec%60; this.digits=[m/10|0,m%10,s/10|0,s%10];},
  tick(){const now=Date.now();
    if(this.state==='RUN'){
      const gone=Math.floor((now-this.start)/1000);
      if(gone>=this.set){this.show(0); this.state='RING'; this.ringAt=now; this.beat=0; alertFrom(this);}
      else this.show(this.set-gone);
    }
    if(this.state==='RING'){
      const b=Math.floor((now-this.ringAt)/(8*FRAME)); if(b!==this.beat){this.beat=b; vibrate('strong');}
    }
    if(this.arrow&&now>=this.arrow.next){this.step(this.arrow); this.arrow.next=now+4*FRAME; this.arrow.going=true;}
  },
  step({i,d}){const n=i===2?6:10; this.digits[i]=(this.digits[i]+d+n)%n; vibrate('light');},
  press(b){
    if(b===2){this.state='EDIT'; this.show(0); stopVibrate(); return;}
    if(b===0){
      if(this.state==='EDIT'){const [a,m,c,s]=this.digits; this.set=(a*10+m)*60+c*10+s;
        if(this.set){this.start=Date.now(); this.state='RUN';}}
      else if(this.state==='PAUSE'){this.start+=Date.now()-this.pausedAt; this.state='RUN';}
      else if(this.state==='HUSH'){this.state='RING'; this.ringAt=Date.now(); this.beat=0;}
    }else{
      if(this.state==='RUN'){this.pausedAt=Date.now(); this.state='PAUSE';}
      else if(this.state==='RING'){this.state='HUSH'; stopVibrate();}
    }
  },
  btnAt(x,y){return y>=128&&y<160&&x>=0&&x<192?x/64|0:null;},
  arrowAt(x,y){ // hit areas are larger than the drawn arrows, to suit a finger on the band
    if(this.state!=='EDIT'||y<60||y>=128||x<36||x>=156) return null;
    return {i:x<72?0:x<96?1:x<120?2:3,d:y<96?1:-1};},
  down(x,y){this.held=this.btnAt(x,y); this.arrow=this.arrowAt(x,y);
    if(this.state==='RING'){this.hush(); if(this.held!==2) this.held=null;} // only RESET still has something to do afterwards
    if(this.arrow) this.arrow.next=Date.now()+400;},
  hush(){this.state='HUSH'; stopVibrate(); vibrate('light');}, // a touch anywhere; the game only takes the STOP button
  move(x,y){if(this.btnAt(x,y)!==this.held) this.held=null;
    if(this.arrow){const a=this.arrowAt(x,y); if(!a||a.i!==this.arrow.i||a.d!==this.arrow.d) this.arrow=null;}},
  up(ok){if(ok&&this.held!=null){const s=this.state; this.press(this.held); if(this.held===2||this.state!==s) vibrate('light');}
    else if(ok&&this.arrow&&!this.arrow.going) this.step(this.arrow);
    this.held=this.arrow=null;},
  draw(){
    if(![digitsImg,timerBg,timerImg].every(i=>i.complete&&i.naturalWidth)) return;
    const st=this.state, spr=(sx,sy,w,h,x,y)=>G.drawImage(timerImg,sx,sy,w,h,x,y,w,h);
    G.drawImage(timerBg,0,0);
    // arms: up while editing, resting while counting, one up / one down while ringing
    let L=st==='EDIT', R2=L;
    if(st==='RING'||st==='HUSH'){L=!this.beat||this.beat%2===1; R2=!this.beat||this.beat%2===0;}
    if(R2) spr(0,0,64,64,128,8); else spr(64,0,64,64,120,16);
    if(L) spr(128,0,64,64,0,8); else spr(192,0,64,64,8,16);
    // START / STOP / RESET stay down while they have nothing to do
    const down=[st==='RUN'||st==='RING', st==='EDIT'||st==='PAUSE'||st==='HUSH', false];
    for(let i=0;i<3;i++){const k=i*2+(down[i]||this.held===i?1:0); spr(k%4*64,64+(k/4|0)*32,64,32,i*64,128);}
    const xs=[56,72,104,120];
    if(st==='EDIT'){const f=128+16*(Math.floor(Date.now()/(10*FRAME))%2);
      for(const x of xs){spr(f,96,16,16,x,64); spr(f,112,16,16,x,112);}}
    xs.forEach((x,i)=>G.drawImage(digitsImg,16*this.digits[i],0,16,32,x,80,16,32));
  }};

// ---- shared helpers for the ROM-art apps ----
const ready=(...l)=>l.every(i=>i.complete&&i.naturalWidth);
// draw frame k of a strip whose frames are w x h
const frameOf=(img,k,w,h,x,y)=>G.drawImage(img,k*w,0,w,h,x,y,w,h);
const drawNum=(n,x,y)=>frameOf(digitsImg,n,16,32,x,y);
const inCircle=(x,y,cx,cy,r)=>(x-cx)**2+(y-cy)**2<r*r;
const load=(k,d)=>{try{return JSON.parse(localStorage.getItem('miketch.'+k))??d;}catch{return d;}};
const save=(k,v)=>{try{localStorage.setItem('miketch.'+k,JSON.stringify(v));}catch{}};
try{Object.assign(calc,JSON.parse(load('calc','{}'),(k,v)=>/^\d+n$/.test(v)?BigInt(v.slice(0,-1)):v));}catch{calcReset();}

// ---- counter ----
const counterBg=loadImg('counter_bg.png'), counterImg=loadImg('counter_sprites.png');
// Like in the game, Counter, Coin Toss, Roulette, Move Tester and the others with startsOver() start over when another app is chosen.
const startsOver=app=>{const k=app.keep; app.keep=false; return !k;};
const counter={name:'COUNTER', value:load('counter',0), held:false,
  hit(x,y){return x>=66&&x<130&&y>=84&&y<140;},
  leave(){this.held=false; if(startsOver(this)) save('counter',this.value=0);},
  down(x,y){this.held=this.hit(x,y); if(this.held) vibrate('light');},
  move(x,y){if(!this.hit(x,y)) this.held=false;},
  up(ok){if(ok&&this.held) save('counter',this.value=(this.value+1)%10000); this.held=false;},
  draw(){if(!ready(counterBg,counterImg,digitsImg)) return;
    G.drawImage(counterBg,0,0); frameOf(counterImg,this.held?1:0,64,64,66,80);
    [...String(this.value).padStart(4,'0')].forEach((n,i)=>drawNum(+n,64+16*i,32));}};

// ---- coin toss ----
const coinBg=loadImg('coin_bg.png'), coinImg=loadImg('coin_sprites.png');
const coin={name:'COIN TOSS', heads:load('heads',true), spin:-1, y:128, v:0,
  leave(){this.spin=-1; this.y=128; if(startsOver(this)) save('heads',this.heads=true);},
  tap(x,y){if(this.spin<0&&inCircle(x,y,96,128,24)){
    this.heads=crypto.getRandomValues(new Uint8Array(1))[0]%2===1; save('heads',this.heads); this.spin=0; this.y=128; this.v=-10.5; vibrate('light');}},
  frame(){if(this.spin<0) return; // same physics as the game, once per frame
    this.spin++; this.y+=this.v; this.v+=0.6875;
    if(this.v>0&&this.y>=128){vibrate(this.v>8?'medium':'light'); this.v*=-0.56; this.y=128; if(this.v>=-2) this.spin=-1;}},
  draw(){if(!ready(coinBg,coinImg)) return; G.drawImage(coinBg,0,0);
    frameOf(coinImg,coinFace(),64,64,64,Math.floor(this.y)-32);}};
const coinFace=()=>coin.spin<0?(coin.heads?0:2):[0,1,2,1][(coin.spin>>1)%4];

// ---- stopwatch ----
// seq is the look of the Voltorb: 0 idle, 1 pressed, 2 running, 3 held (blinks),
// 4 about to blow (blinks faster), 5 exploding, 6 after the reset
const swBg=loadImg('stopwatch_bg.png'), swImg=loadImg('stopwatch_sprites.png'),
      swBtn=loadImg('stopwatch_button.png');
const stopwatch={name:'STOPWATCH', running:false, total:0, since:0, seq:0, n:0, touch:false, wasRunning:false, held:0,
  ms(){return this.running?this.total+Date.now()-this.since:this.total;},
  start(){this.since=Date.now(); this.running=true;},
  pause(){this.total=this.ms(); this.running=false;},
  look(q){this.seq=q; this.n=0;},
  enter(){this.look(this.running?2:0);},
  leave(){this.touch=false; this.look(0); stopVibrate();},
  hit(x,y){return inCircle(x,y,96,96,39);},
  down(x,y){if(this.seq>3||!this.hit(x,y)) return;
    this.touch=true; this.held=0; this.wasRunning=this.running&&[this.total,this.since]; if(this.running) this.pause(); this.look(1); vibrate('light');},
  move(x,y){if(this.touch&&!this.hit(x,y)) this.up(false);},
  up(ok){if(!this.touch) return; this.touch=false;
    const was=this.wasRunning; if(ok===!!was){this.look(0); return;} // stopped, or not started after all
    if(ok) this.start(); else{[this.total,this.since]=was; this.running=true;} // a swipe does not stop it
    this.look(2);},
  frame(){this.n++;
    if(this.touch){this.held++;
      if(this.held===15) this.look(3);
      else if(this.held===75){this.touch=false; this.look(4);}}
    else if(this.seq===4&&this.n>=90){this.look(5); vibrate('medium');}
    else if(this.seq===5&&this.n>=60){this.running=false; this.total=0; this.look(6);}
    else if(this.seq===6&&this.n>=80) this.look(0);},
  draw(){if(!ready(swBg,swImg,swBtn,digitsImg)) return;
    const t=Math.floor(this.ms()/10); G.drawImage(swBg,0,0); swFace();
    [t/360000%24,t/6000%60,t/100%60,t%100].forEach((v,i)=>{v=Math.floor(v);
      drawNum(v/10|0,8+48*i,8); drawNum(v%10,24+48*i,8);});}};
function swFace(){const {seq:q,n}=stopwatch, blink=[3,4,2];
    frameOf(swBtn,q===1?1:q===3?blink[(n/7|0)%3]:q===4?blink[(n>>2)%3]:q===5?5+((n+1)/3|0)%2:q===6?6:0,80,88,56,56);
    // sprite strip starts at cell 10 of the game file
    const k=q===1?1:q===2?2+(n>>1)%2:q===3?4:q===4?5+(n>>2)%3:q===5?10+(n/3|0)%4:q===6?8+(n/10|0)%2:-1;
    if(k>=0) frameOf(swImg,k,160,160,16,0);}

// ---- alarm clock ----
const alarmBg=loadImg('alarm_bg.png'), alarmImg=loadImg('alarm_sprites.png');
const alarm={name:'ALARM CLOCK', n:0, arrow:null, ...load('alarm',{on:false,h:0,m:0}),
  store(){save('alarm',{on:this.on,h:this.h,m:this.m});},
  hushed:false, // unlike the game, a touch on the screen hushes it and leaves it on for the next day
  ringing(){const t=getTime(), r=this.on&&t.h===this.h&&t.m===this.m; if(!r) this.hushed=false; return r&&!this.hushed;},
  leave(){this.arrow=this.flip=null; this.n=0; stopVibrate();},
  hush(){this.hushed=true; stopVibrate(); vibrate('light');},
  arrowAt(x,y){ // hit areas are larger than the drawn arrows
    if(this.on||y<84||y>=160||x<36||x>=132) return null; return {k:x<84?'h':'m',d:y<128?1:-1};},
  step({k,d}){const n=k==='h'?24:60; this[k]=(this[k]+d+n)%n; this.store(); vibrate('light');},
  down(x,y){
    if(this.ringing()) this.hush();
    if(x>=160){this.flip=y>=56&&y<88?true:y>=88&&y<120?false:null; return;} // what the switch will say when the finger is lifted
    this.arrow=this.arrowAt(x,y); if(this.arrow) this.arrow.next=Date.now()+400;},
  move(x,y){if(!this.arrow) return; const a=this.arrowAt(x,y);
    if(!a||a.k!==this.arrow.k||a.d!==this.arrow.d) this.arrow=null;},
  flip:null, up(ok){const on=this.flip;
    if(ok&&on!==null&&on!==this.on){this.on=on; this.hushed=false; this.n=0; this.store(); if(!on) stopVibrate(); vibrate('light');}
    else if(ok&&this.arrow&&!this.arrow.going) this.step(this.arrow);
    this.arrow=this.flip=null;},
  frame(){const r=this.ringing();
    if(r!==this.was){this.was=r; this.n=0; if(r) alertFrom(this); else stopVibrate();} else this.n++;
    if(r&&this.n%15===0) vibrate('strong');
    if(this.arrow&&Date.now()>=this.arrow.next){this.step(this.arrow); this.arrow.next=Date.now()+4*FRAME; this.arrow.going=true;}},
  draw(){if(!ready(alarmBg,alarmImg,digitsImg)) return;
    const r=this.ringing(), n=this.n;
    // frame k centered on (x, y); fx / fy mirror it
    const spr=(k,x,y,fx=1,fy=1)=>{G.save(); G.translate(x,y); G.scale(fx,fy); frameOf(alarmImg,k,64,64,-32,-32); G.restore();};
    G.drawImage(alarmBg,0,0);
    spr(r?4:5,40,64); spr(r||!this.on?4:5,120,64,-1); // awake while ringing, one eye open while editing
    const ear=r?(n>>1)%2:0; spr(ear,32,32); spr(ear,128,32,-1);
    spr(this.on?3:2,176,88);
    if(!this.on&&(n/15|0)%2===0){spr(6,56,104); spr(6,56,148,1,-1); spr(6,104,104); spr(6,104,148,1,-1);}
    if(r&&(n/15|0)%2) return; // digits blink
    const t=this.on?getTime():this;
    drawNum(t.h/10|0,40,112); drawNum(t.h%10,56,112); drawNum(t.m/10|0,88,112); drawNum(t.m%10,104,112);}};

// ---- analog watch ----
const analogBg=loadImg('analog_bg.png'), analogBgLit=loadImg('analog_bg_lit.png');
// rotates a hand the way the DS does (nearest pixel, 8.8 fixed point), so the pixels match the game
function drawHand(rows,angle,cy,px=100,py=84){
  const w=rows[0].length, h=rows.length, a=(angle>>4)*2*Math.PI/4096, r=v=>Math.floor(v+.5);
  const s=r(Math.sin(a)*4096), c=r(Math.cos(a)*4096), ps=Math.floor(s/16), ns=Math.floor(-s/16), pc=Math.floor(c/16);
  const X=px+r(-s*cy/4096)-w, Y=py+r(c*cy/4096)-h;
  const col={'@':C===LIT?'#296342':INK,'#':C.dark,'o':C.mid,'L':C.lcd};
  for(let y=0;y<2*h;y++)for(let x=0;x<2*w;x++){const dx=x-w, dy=y-h;
    const ch=rows[((ns*dx+pc*dy)>>8)+h/2]?.[((pc*dx+ps*dy)>>8)+w/2];
    if(ch&&ch!=='.'){G.fillStyle=col[ch]; G.fillRect(X+x,Y+y,1,1);}}
}
const analog={name:'ANALOG WATCH', backlight:true,
  draw(){const bg=C===LIT?analogBgLit:analogBg; if(!ready(bg)) return; G.drawImage(bg,0,0);
    const {h,m}=getTime();
    drawHand(HANDS.minute,HANDS.minuteAngle[m],-24); // angles come from the game file
    drawHand(HANDS.hour,HANDS.hourAngle[h%12*30+(m>>1)],-16);}};

// ---- calendar ----
const calBg=loadImg('calendar_bg.png'), calImg=loadImg('calendar_sprites.png');
const calendar={name:'CALENDAR',
  info(){const d=getDate(), y=d.getFullYear(), m=d.getMonth();
    return {y, m, today:d.getDate(), first:new Date(y,m,1).getDay(), days:new Date(y,m+1,0).getDate()};},
  marks(m,y){const k=load('calendar',{m,y,days:[]}); return k.m===m&&(k.y??y)===y?k.days:[];}, // like the game, only the current month is kept; unlike it, not for the next year
  tap(x,y){const {y:year,m,first,days}=this.info(), c=Math.floor((x-12)/24), r=Math.floor((y-20)/24);
    if(c<0||c>6||r<0||r>5) return; const d=r*7+c-first+1; if(d<1||d>days) return;
    const l=this.marks(m,year); save('calendar',{m,y:year,days:l.includes(d)?l.filter(v=>v!==d):[...l,d]}); vibrate('light');},
  draw(){if(!ready(calBg,calImg)) return; const {y:year,m,today,first,days}=this.info(), marks=this.marks(m,year);
    const put=(sx,sy,w,h,x,y)=>G.drawImage(calImg,sx,sy,w,h,x,y,w,h);
    G.drawImage(calBg,0,0); put(32*m,0,32,16,80,0);
    for(let d=1;d<=days;d++){const i=first+d-1, x=16+24*(i%7), y=24+24*(i/7|0), row=i%7?16:32;
      if(marks.includes(d)) put(112,16,16,16,x,y);
      if(d>9) put(8*(d/10|0),row,8,16,x,y);
      put(8*(d%10),row,8,16,x+8,y);
      if(d===today) put(128,16,32,32,x-8,y-8);}}};

// ---- drawing pad shared by Memo Pad and Roulette ----
// 78x75 cells of 2x2 pixels. The finger is read once per frame and the gaps are filled with a line.
// "ink" is what shows; "mark" is the game's own list of touched cells, which starts empty in every visit.
const PW=78, PH=75, padIndex=(x,y)=>x+y*PW, inPad=(x,y)=>x>=0&&x<PW&&y>=0&&y<PH;
const makePad=key=>({ink:Uint8Array.from(load(key,'').padEnd(PW*PH,'0')),
  mark:new Uint8Array(PW*PH), at:null, last:null,
  open(){this.mark.fill(0); this.at=this.last=null;},
  close(){this.at=this.last=null; this.store();},
  store(){save(key,this.ink.join(''));},
  clear(){this.ink.fill(0); this.mark.fill(0);},
  cell(){if(!this.at) return null; const [x,y]=this.at; // edges as in the game
    return x>=0&&y>=0&&x<2*PW&&y<2*PH?[x>>1,y>>1]:null;},
  // cells between two points, both ends left out (12-bit fixed point, like the game)
  line([x,y],[ex,ey],plot){const dx=Math.abs(ex-x), dy=Math.abs(ey-y), wide=dx>dy;
    const n=wide?dx:dy, dir=Math.sign(wide?ex-x:ey-y), step=n?Math.trunc((wide?ey-y:ex-x)*4096/n):0;
    for(let i=1,v=(wide?y:x)*4096+step;i<n;i++,v+=step){const a=(wide?x:y)+dir*i, b=v>>12;
      const c=wide?[a,b]:[b,a]; if(inPad(...c)) plot(...c,wide);}},
  draw(){G.fillStyle=INK; this.ink.forEach((v,i)=>{if(v) G.fillRect(i%PW*2,(i/PW|0)*2,2,2);});}});

// ---- memo pad ----
const memoBg=loadImg('memo_bg.png'), memoImg=loadImg('memo_sprites.png');
const memo={name:'MEMO PAD', pen:1, pad:makePad('memo'),
  enter(){this.pen=1; this.pad.open();},
  leave(){this.pad.close();},
  around(a,x,y){for(let j=Math.max(y-2,0);j<Math.min(y+2,PH);j++)for(let i=Math.max(x-2,0);i<Math.min(x+2,PW);i++) a[padIndex(i,j)]=0;},
  dab(x,y){if(this.pen) this.pad.ink[padIndex(x,y)]=1; else this.around(this.pad.ink,x,y);}, // the eraser is 4x4 cells
  step(){const p=this.pad, c=p.cell(), from=p.last; p.last=c; if(!c) return;
    if(!from){p.mark[padIndex(...c)]=this.pen; this.dab(...c); return;}
    if(from[0]===c[0]&&from[1]===c[1]) return;
    p.line(from,c,(x,y)=>{const i=padIndex(x,y); if(this.pen&&p.mark[i]) return;
      if(!this.pen) this.around(p.mark,x,y); p.mark[i]=this.pen; this.dab(x,y);});
    if(!this.pen) this.around(p.mark,...c);
    this.dab(...c);},
  down(x,y){if(this.drag(x,y)){this.pad.at=[x,y]; this.step();}},
  move(x,y){if(this.pad.at) this.pad.at=[x,y];},
  tap(x,y){if(x<164||x>=188) return; const p=this.pen; if(y>=8&&y<72) this.pen=0; else if(y>=88&&y<152) this.pen=1; if(this.pen!==p) vibrate('light');},
  up(){this.step(); this.pad.at=this.pad.last=null; this.pad.store();},
  frame(){if(this.pad.at) this.step();},
  draw(){if(!ready(memoBg,memoImg)) return; this.pad.draw(); G.drawImage(memoBg,0,0);
    frameOf(memoImg,this.pen?0:2,32,80,160,0); frameOf(memoImg,this.pen?3:1,32,80,160,80);}};

// ---- buttons, with the game's rules ----
// "touch" on press, "tap" on release inside, "drag" as soon as the finger slides off (it must press again)
const makeButtons=(rects,works=()=>true)=>({id:0, held:-1, state:null,
  hit(x,y){return rects.findIndex(([a,b,c,d])=>x>=a&&x<c&&y>=b&&y<d);},
  reset(){this.held=-1; this.state=null;},
  down(x,y){this.held=this.hit(x,y); if(this.held>=0){this.id=this.held; this.state='touch'; if(works(this.id)) vibrate('light');}},
  move(x,y){if(this.held>=0&&this.hit(x,y)!==this.held){this.held=-1; this.state='drag';}},
  up(ok){if(this.held>=0){this.held=-1; this.state=ok?'tap':'drag';}}});

// ---- roulette ----
const rouletteBg=loadImg('roulette_bg.png'), rouletteImg=loadImg('roulette_sprites.png');
const roulette={name:'ROULETTE', pad:makePad('roulette'), btn:makeButtons([[151,18,191,50],[151,64,191,96],[151,110,191,142]],i=>roulette.sub===(i===1?'spin':'draw')),
  sub:'draw', spin:null, angle:load('arrow',0), speed:0, stop:false, delay:0,
  enter(){this.pad.open(); this.btn.reset(); this.sub='draw'; this.spin=null;},
  leave(){if(startsOver(this)){this.pad.clear(); save('arrow',this.angle=0);} this.pad.close(); this.btn.reset(); this.sub='draw'; this.spin=null;},
  step(){const b=this.btn, s=b.state, p=this.pad;
    if(this.sub==='draw'){
      if(s==='tap'&&b.id===0){b.state=null; this.sub='spin'; this.spin='up'; this.speed=336; this.turn(); this.stop=false; return;}
      if(s==='touch'&&b.id===2){b.state=null; this.sub='clear'; return;}
      const from=p.last; let c=p.cell(); if(c&&(p.at[0]>=155||p.at[1]>=149)) c=null;
      if(!from){ // a stroke only starts on a cell not touched yet
        if(c&&!p.mark[padIndex(...c)]){p.mark[padIndex(...c)]=p.ink[padIndex(...c)]=1; p.last=c;} return;}
      p.last=c; if(!c||(from[0]===c[0]&&from[1]===c[1])) return;
      p.line(from,c,(x,y,wide)=>{const i=padIndex(x,y); if(p.mark[i]) return; if(!wide) p.mark[i]=1; p.ink[i]=1;});
      p.ink[padIndex(...c)]=1;
    }else if(this.sub==='spin'){
      if(s==='tap'){b.state=null; if(b.id===1){this.sub='stop'; this.stop=true;}}
    }else if(this.sub==='stop'){b.state=null; if(!this.spin) this.sub='draw';} // a touch meanwhile does nothing
    else if(s==='drag'||s==='tap'){if(s==='tap'){p.clear(); p.store();} this.sub='draw';}},
  pressed(){const s=this.sub, h=this.btn.held; return [s!=='draw'&&s!=='clear'||h===0,s!=='spin'||h===1,s!=='draw'];},
  turn(){this.angle=(this.angle+this.speed)&65535;}, // 65536 = one full turn
  frame(){this.step();
    if(this.spin==='up'){this.turn(); this.speed+=336; if(this.speed>=12288){this.speed=12288; this.spin='full';}}
    else if(this.spin==='full'){this.turn(); if(this.stop){this.delay=Math.floor(Math.random()*8); this.speed=6656; this.spin='brake';}}
    else if(this.spin==='brake'){this.turn(); if(this.delay===0) this.delay=-1; else this.spin='slow';}
    else if(this.spin==='slow'){if(this.speed>80){this.speed-=80; this.turn();} else{this.spin=null; save('arrow',this.angle); vibrate('medium');}}},
  down(x,y){this.btn.down(x,y); if(this.drag(x,y)) this.pad.at=[x,y]; this.step();},
  move(x,y){this.btn.move(x,y); if(this.pad.at) this.pad.at=[x,y];},
  up(ok){this.btn.up(ok); this.step(); this.pad.at=this.pad.last=null; this.pad.store();},
  draw(){if(!ready(rouletteBg,rouletteImg)) return; this.pad.draw(); G.drawImage(rouletteBg,0,0);
    drawHand(HANDS.spinner,this.angle,0,80,80);
    const down=this.pressed();
    [18,64,110].forEach((y,i)=>frameOf(rouletteImg,2*i+(down[i]?1:0),40,40,151,y-4));}};

// ---- dot artist ----
const DOT_DEFAULT='1'.repeat(24*7)+'144444111111111111111141'+'111411111111111111111141'+'111411111111111111411141'
  +'111411444141414441444141'+'111411414141414111414111'+'111411444144414441414141'+'1'.repeat(24*7);
const dotArtist={name:'DOT ARTIST', dots:[...load('dots',DOT_DEFAULT)].map(Number), at:null, last:-1,
  more:[...load('dots_more','1'.repeat(24*12))].map(Number), extra:0, // six more rows above and below, only on the full screen
  enter(){this.last=NaN;},
  leave(){this.at=null;},
  step(tapped){const [x,y]=this.at.map(v=>Math.floor(v/T)); if(x<0||x>=24||y<-this.extra||y>=20+this.extra) return;
    const i=y*24+x; if(i===this.last&&!tapped) return; this.last=i;
    const [l,k]=y<0?[this.more,i+144]:y<20?[this.dots,i]:[this.more,i-336]; l[k]=l[k]%4+1;},
  down(x,y){this.at=[x,y]; this.step(true);},
  move(x,y){this.at=[x,y];},
  up(){this.step(false); this.at=null; save('dots',this.dots.join('')); if(this.extra) save('dots_more',this.more.join(''));},
  frame(){if(this.at) this.step(false);},
  draw(){const shade=[C.lcd,C.mid,C.dark,INK];
    this.dots.forEach((d,i)=>{G.fillStyle=shade[d-1]; G.fillRect(i%24*T,(i/24|0)*T,T,T);});}};

// ---- pedometer ----
const pedoBg=loadImg('pedometer_bg.png'), pedoImg=loadImg('pedometer_sprites.png');
const pedometer={name:'PEDOMETER', steps:load('steps',0), btn:makeButtons([[66,84,130,140]]),
  walk(n=1){this.steps=(this.steps+n)%100000; save('steps',this.steps); dowsing.walk(n); link.walk(); world.walk(n);},
  leave(){this.btn.reset();},
  down(x,y){this.btn.down(x,y);}, move(x,y){this.btn.move(x,y);},
  up(ok){this.btn.up(ok); if(this.btn.state==='tap'){this.steps=0; save('steps',0); vibrate('medium');} this.btn.state=null;},
  draw(){if(!ready(pedoBg,pedoImg,digitsImg)) return; G.drawImage(pedoBg,0,0);
    frameOf(pedoImg,this.btn.held<0?0:1,64,64,66,80);
    [...String(this.steps).padStart(5,'0')].forEach((n,i)=>drawNum(+n,56+16*i,32));}};

// ---- move tester ----
const moveBg=loadImg('move_bg.png'), moveImg=loadImg('move_sprites.png'), moveText=loadImg('move_text.png');
// type chart of the game: + 2x, - half, 0 no effect; rows attack, columns defend, in the game's type order
const TYPE_CHART='.....-.0-......... +.--.+-0+.....-+.+ .+...-+.-...+-.... ...---.-0...+..... ..0+.+-.+.+.-+.... .-+.-.+.-.+....+.. .---...--.-.+.+..+ 0......+-.....+..- .....+..-.--.-.+.. .................. .....-+.+.--+..+-. ....++....+--...-. ..--++-.-.-+-...-. ..+.0......+--..-. .+.+....-.....-..0 ..+.+...-.--+..-+. ........-.......+. .-.....+-.....+..-'.split(' ');
const TYPE_ORDER=[0,10,11,13,12,15,1,3,4,2,14,6,5,7,16,17,8], NO_TYPE=18; // order in this app
const MOVE_FIRST={atk:0,def1:0,def2:NO_TYPE};
const moveTester={name:'MOVE TESTER', ...load('moves',MOVE_FIRST),
  btn:makeButtons([[0,96,24,128],[88,96,112,128],[80,8,104,40],[168,8,192,40],[80,40,104,72],[168,40,192,72]]),
  power(){const row=TYPE_CHART[this.atk], v=t=>({'+':1,'-':-1,0:-10})[row[t]]||0, a=v(this.def1), b=this.def2===NO_TYPE?0:v(this.def2);
    return a===-10||b===-10?0:3+a+(this.def2===this.def1?0:b);}, // number of "!"
  next(t,d,none){const n=TYPE_ORDER.length, i=TYPE_ORDER.indexOf(t);
    if(i<0) return TYPE_ORDER[d>0?0:n-1];
    return none&&(i+d<0||i+d>=n)?NO_TYPE:TYPE_ORDER[(i+d+n)%n];},
  leave(){this.btn.reset(); if(startsOver(this)){Object.assign(this,MOVE_FIRST); save('moves',MOVE_FIRST);}},
  down(x,y){this.btn.down(x,y);}, move(x,y){this.btn.move(x,y);},
  up(ok){const b=this.btn; b.up(ok); if(b.state==='tap'){const k=['atk','def1','def2'][b.id>>1];
      this[k]=this.next(this[k],b.id%2?1:-1,k==='def2'); save('moves',{atk:this.atk,def1:this.def1,def2:this.def2});} b.state=null;},
  draw(){if(!ready(moveBg,moveImg,moveText)) return; G.drawImage(moveBg,0,0);
    const text=(row,w,x,y)=>G.drawImage(moveText,0,16*row,w,16,x,y,w,16), n=this.power();
    text(this.atk,48,32,104); text(this.def1,48,112,16); text(this.def2,48,112,48); text(19+n,176,8,136);
    [[0,96],[88,96],[80,8],[168,8],[80,40],[168,40]].forEach(([x,y],i)=>frameOf(moveImg,(i%2?2:0)+(this.btn.held===i?1:0),24,32,x,y));
    for(let i=0;i<n;i++) frameOf(moveImg,4,24,32,16+8*i,16);}};

// ---- color changer ----
// Everything is drawn in the green theme; draw() then swaps the colors for the chosen one.
const colorBg=loadImg('color_bg.png'), colorImg=loadImg('color_sprites.png');
const colorChanger={name:'COLOR CHANGER', theme:load('theme',0),
  down(x,y){this.sliding=this.drag(x,y); this.move(x,y);},
  move(x,y){if(!this.sliding||x<32||x>=168||y<120||y>=144) return; const t=Math.min(Math.floor((x-32)/16),7);
    if(t!==this.theme){this.theme=t; save('theme',t); vibrate('light');}},
  draw(){if(!ready(colorBg,colorImg)) return; G.drawImage(colorBg,0,0); frameOf(colorImg,0,32,32,24+16*this.theme,116);}};
const pixel=c=>255<<24|parseInt(c.slice(5),16)<<16|parseInt(c.slice(3,5),16)<<8|parseInt(c.slice(1,3),16);
// Some browsers (Brave, Firefox) change a little the pixels that a page reads, against tracking: the neighbors of each color count too.
const CLOSE=[-2,-1,0,1,2].flatMap(b=>[-2,-1,0,1,2].flatMap(g=>[-2,-1,0,1,2].map(r=>b*65536+g*256+r)));
const THEME_MAPS=THEMES.map(t=>new Map(t.flat().flatMap((c,i)=>CLOSE.map(n=>[pixel(THEMES[0].flat()[i])+n,pixel(c)]))));
function recolor(){if(!colorChanger.theme) return;
  const map=THEME_MAPS[colorChanger.theme], img=G.getImageData(0,0,G.canvas.width,G.canvas.height), px=new Int32Array(img.data.buffer);
  let from=px[0]+1, to=0; // most pixels are like the one before
  for(let i=0;i<px.length;i++){const p=px[i]; if(p!==from){from=p; to=map.get(p)??p;} px[i]=to;} // the curtain is not in the map: it never changes
  G.putImageData(img,0,0);}

// ---- matchup checker ----
// How well two Pokémon of the party get along, with the daycare's rules.
const matchupBg=loadImg('matchup_bg.png'), matchupImg=loadImg('matchup_sprites.png'), icons=loadImg('friends.png'), icons2=loadImg('friends2.png');
const EGG=494;
function monAt(id,x,y,frame=0,right=false){ // a Pokémon in double size, like in the game, inside its box of 64 x 64; frame: 0 or 1
  G.save(); G.beginPath(); G.rect(x,y,64,64); G.clip(); G.imageSmoothingEnabled=false;
  if(right&&!DEX[id-1][4]){G.translate(2*x+65,0); G.scale(-1,1);} // the DS leaves a mirrored sprite one pixel to the right
  G.drawImage(frame?icons2:icons,id%32*32,(id>>5)*32,32,32,x,y,64,64); G.restore();}
// 0 to 3 hearts for a pair; "traded" Pokémon come from another trainer, which helps
function hearts(a,b){const A=DEX[a.id-1], B=DEX[b.id-1], NONE=15, DITTO=13, other=!!(a.traded||b.traded);
  if(A[2]===NONE||B[2]===NONE||(A[2]===DITTO&&B[2]===DITTO)) return 0;
  if(A[2]===DITTO||B[2]===DITTO) return other?2:1;
  if(a.sex===b.sex||a.sex==='n'||b.sex==='n') return 0;
  if(![A[2],A[3]].some(g=>g===B[2]||g===B[3])) return 0;
  return (a.id===b.id?2:1)+(other?1:0);}
const HEART_ANIM=[[[0,64]],[[0,32],[1,32]],[[0,32],[1,32],[2,32]],[[0,32],[1,32],[2,32],[3,32]], // [cell, ticks]
  [1,4,5,4,1,4,5,4,1,4].map(c=>[c,8]).concat([3,0,3,0].map(c=>[c,16]))]; // this one loops: a perfect match
const SWIM=[-6,-11,-14,-16,-14,-11,-6,0,6,11,14,16,14,11,6,0];
const GO=['go'], PAUSE=['wait'], MATCH_SCRIPT=[[GO,PAUSE,['flip'],['back']],[GO],[GO,GO],[GO,GO,GO,PAUSE,['happy'],PAUSE]];
const matchup={name:'MATCHUP CHECKER', btn:makeButtons([[76,112,116,152],[8,114,56,148],[136,114,184,148]],i=>matchup.sub==='pick'&&matchup.mons().length>(i?2:1)),
  party:WORLD.team,
  sub:'pick', ...load('pair',{left:0,right:1}), script:null, at:0, cmd:null, timer:0, off:0, meter:0, n:0, look:'face',
  mons(){return this.party.filter(p=>p.id);},
  calm(){this.off=0; this.meter=0; this.n=0; this.look='face';}, // Luvdisc back to their places
  enter(){const size=this.mons().length; if(this.left===this.right||Math.max(this.left,this.right)>=size){this.left=0; this.right=size>1?1:0;}
    this.sub='pick'; this.script=null; this.btn.reset(); this.calm();},
  leave(){this.script=null; this.btn.reset(); if(startsOver(this)){this.left=0; this.right=1; this.store();}},
  store(){save('pair',{left:this.left,right:this.right});},
  step(){const b=this.btn, s=b.state, size=this.mons().length;
    if(this.sub==='pick'&&b.id===0&&s==='touch'){b.state=null; if(size>1) this.sub='press';}
    else if(this.sub==='pick'&&b.id>0&&s==='tap'){b.state=null;
      if(size>2){const [me,it]=b.id===1?['left','right']:['right','left'];
        do this[me]=(this[me]+1)%size; while(this[me]===this[it]); this.store(); this.calm();}}
    else if(this.sub==='press'){
      if(s==='drag') this.sub='pick';
      else if(s==='tap'){const m=this.mons(), n=hearts(m[this.left],m[this.right]); this.calm();
        this.meter=n; this.script=MATCH_SCRIPT[n]; this.at=0; this.cmd=null; this.sub='show'; this.next();}}
    else if(this.sub==='show'){b.reset(); if(!this.script) this.sub='pick';}}, // a touch meanwhile does nothing
  next(){if(this.cmd==='go') vibrate('medium'); // one beat per heart, where the game plays its sound
    for(;;){this.cmd=this.script[this.at++]?.[0]; this.timer=16;
    if(this.cmd==='flip') this.look='away', vibrate('light');
    else if(this.cmd==='happy'){this.look='happy'; this.meter=4; this.n=0; vibrate('medium');}
    else{if(!this.cmd) this.script=null; return;}}},
  frame(){this.n++; if(this.look==='happy'&&this.n===4) vibrate('medium'); // second beat of a perfect match
    this.step(); if(!this.script) return;
    if(this.cmd==='wait'){if(this.timer) this.timer--; else this.next();}
    else{this.off+=this.cmd==='go'?1:-1; if(!--this.timer) this.next();}},
  down(x,y){this.btn.down(x,y); this.step();}, move(x,y){this.btn.move(x,y);}, up(ok){this.btn.up(ok); this.step();},
  draw(){if(!ready(matchupBg,matchupImg,icons)) return; G.drawImage(matchupBg,0,0);
    const m=this.mons(), two=m.length>1, spr=(k,x,y)=>frameOf(matchupImg,k,96,64,x-48,y-32);
    let t=2*(this.n+1), seq=HEART_ANIM[this.meter], k=0; if(this.meter===4) t%=144;
    while(k<seq.length-1&&t>=seq[k][1]) t-=seq[k++][1];
    spr(seq[k][0],96,16);
    const wave=this.look==='happy'?SWIM[((this.n+1)>>2)%16]:0, away=this.look==='away'?1:0;
    if(m.length) spr(8+away,32+this.off+wave,72); if(two) spr(9-away,160-this.off+wave,72);
    spr(this.sub==='press'||!two?7:6,96,132);
    if(m.length) monAt(m[this.left].id,0,92,0,true); if(two) monAt(m[this.right].id,128,92);}};

// ---- marking map ----
// Same rules as the game: a touch within 8 pixels takes a marker, which doubles in size and stays with the finger.
// The blinking mark is where you are (world); the secret places and the roaming Pokémon of the game are left out.
const mapBg=loadImg('map_bg.png'), mapImg=loadImg('map_sprites.png'), mapMarks=loadImg('map_marks.png'), MARKS=[104,120,136,152,168,184].map(x=>[x,152]);
const markingMap={name:'MARKING MAP', at:load('map',MARKS), order:[0,1,2,3,4,5], held:-1, n:0,
  enter(){this.order=[0,1,2,3,4,5]; this.held=-1; this.n=0;}, frame(){this.n++;},
  leave(){this.up();},
  find(x,y){const far=i=>Math.max(Math.abs(this.at[i][0]-x),Math.abs(this.at[i][1]-y));
    const hit=this.order.find(i=>far(i)<=8); if(hit!==undefined) return hit;
    let best=-1; for(const i of this.order) if(far(i)<=16&&(best<0||far(i)<far(best))) best=i; return best;}, // wider than the game, for a finger
  down(x,y){x=Math.floor(x); y=Math.floor(y); const i=this.find(x,y); if(i<0) return;
    this.order=[i,...this.order.filter(j=>j!==i)]; this.at[i]=[Math.max(x,0),Math.max(y,0)]; this.held=i; /* the full screen has some room above the map */ vibrate('light');},
  move(x,y){if(this.held<0) return; x=Math.floor(x); y=Math.floor(y); if(x<0||y<0||x>=GW||y>=GH) this.up(); else this.at[this.held]=[x,y];},
  up(){if(this.held>=0){this.held=-1; save('map',this.at);}},
  draw(){if(!ready(mapBg,mapImg,mapMarks)) return; G.drawImage(mapBg,0,0);
    for(const i of [...this.order].reverse()){const [x,y]=this.at[i]; frameOf(mapImg,i+(i===this.held?6:0),32,32,x-16,y-16);}
    if(this.n%30<15) frameOf(mapMarks,0,16,16,...world.at());}};

// ---- dowsing machine ----
// The radar is the game's: 15 x 14 tiles around you, three sizes of item that show from 8, 24 or 48 pixels away, and a wave
// that repeats while something is close. What is hidden is ours, and it stays in its place: each step brings it one tile
// closer, turning turns the ground, and walking over an item that already showed picks it up. Like a sonar, the screen only
// learns of all that when a wave ends, and only of what is inside the wave. Unlike the game, moving does not stop the waves:
// they stay where the screen was touched, and the ground goes by under them.
const dowBg=loadImg('dowsing_bg.png'), dowImg=loadImg('dowsing_sprites.png');
const WAVE=[0,1,2,3,4,5,6,7,8,9,10,11,11,11,12,12,12,13], REACH=[8,24,48], MOST=5, LOST=11; // items at a time; tiles away where they are forgotten
const dowsing={name:'DOWSING MACHINE', found:load('found',0), n:-1, x:0, y:0, near:false, calm:false, score:0, // calm: something was found since the touch, and the waves stay slow
  items:load('ground',[[-3,4,1],[4,-2,2]]).map(([x,y,r])=>({x,y,r,known:false,seen:null})), // tiles to the right, tiles ahead, size; seen: where the last wave saw it
  store(){save('ground',this.items.map(({x,y,r})=>[x,y,r])); save('found',this.found);},
  view:{x:96,y:85,left:8,right:184,top:8,bottom:152,ahead:6,behind:5}, // the middle, the edges, and the tiles where things are hidden
  spot(i){return [Math.floor(this.view.x+.5+11*i.x),Math.floor(this.view.y+.5-11*i.y)];}, inside([x,y]){const v=this.view; return x>=v.left&&x<v.right&&y>=v.top&&y<v.bottom;},
  forget(){this.n=-1; this.score=0; for(const i of this.items){i.known=false; i.seen=null;}},
  enter(){this.forget();}, leave(){this.forget();},
  rotate(a){const s=Math.sin(a), c=Math.cos(a); for(const i of this.items) [i.x,i.y]=[i.x*c+i.y*s,i.y*c-i.x*s];}, // to the left: everything goes around to the right
  turn(a){this.rotate(a);},
  walk(k){let got=false; const R=n=>Math.floor(Math.random()*n);
    while(k--){this.items=this.items.filter(i=>{i.y--; const d=i.x**2+i.y**2; if(i.known&&d<=2.25){this.found=(this.found+1)%1000; got=true; return false;} return d<LOST**2;});
      if(this.items.length<MOST&&!R(6)){const x=R(13)-6, y=R(this.view.ahead+this.view.behind+1)-this.view.behind; if(x*x+y*y>=9) this.items.push({x,y,r:R(3),known:false,seen:null});}}
    if(got){this.score=45; vibrate('medium');} this.store();},
  tap(x,y){x=Math.floor(x); y=Math.floor(y); if(this.inside([x,y])){this.x=x; this.y=y; this.n=0; this.calm=false; vibrate('light');}},
  scan(){let more=false, fresh=false; this.near=false; // the wave ended: false if there is nothing to go on for
    for(const i of this.items){const p=this.spot(i), d=Math.hypot(p[0]-this.x,p[1]-this.y); i.seen=null; if(!this.inside(p)) continue;
      if(d<=(i.known?48:REACH[i.r])){if(!i.known) fresh=true; i.known=this.near=true; i.seen=p;} if(d<=48) more=true;}
    this.calm||=this.near; if(fresh) vibrate('light'); return more;},
  frame(){if(this.score) this.score--;
    if(this.n<0) return; this.n++;
    if(this.n===18&&!this.scan()) this.n=-1; else if((this.n===18&&!this.calm)||this.n===49) this.n=0;},
  draw(){if(!ready(dowBg,dowImg,digitsImg)) return; G.drawImage(dowBg,0,0); const n=this.n;
    if((n>=18&&n<28)||(n>=38&&n<48)) for(const i of this.items.slice().reverse()) if(i.seen) frameOf(dowImg,14+i.r,128,128,i.seen[0]-64,i.seen[1]-64);
    if(n>=0&&n<18) frameOf(dowImg,WAVE[n],128,128,this.x-64,this.y-64);
    if(this.score) [...String(this.found).padStart(3,'0')].forEach((d,i)=>drawNum(+d,136+16*i,8));}};

// ---- link searcher ----
// Screens, times and the "don't move" rule of the game. It looked for other consoles; here it says what the watch is linked to.
const linkText=loadImg('link_text.png'), linkNum=loadImg('link_num.png'), linkImg=loadImg('link_sprites.png');
const link={name:'LINK SEARCHER', sub:'intro', n:0, values:[1,83,0,0], shown:[],
  to(sub){this.sub=sub; this.n=0; vibrate(sub==='error'?'medium':'light');},
  enter(){this.sub='intro'; this.n=0;}, leave(){this.sub='intro';},
  walk(){if(apps[cur]!==this) return; if(this.sub==='search') this.to('error'); else if(this.sub==='status') this.to('intro');},
  tap(){if(this.sub==='intro') this.to('search'); else if(this.sub!=='search') this.to('intro');},
  frame(){this.n++;
    if(this.sub==='search'&&this.n===61){this.shown=[...this.values]; this.to('status');}
    else if(this.sub==='status'&&this.n%30===0&&this.shown.some((v,i)=>v!==this.values[i])){this.shown=[...this.values]; this.to('status');}},
  draw(){if(!ready(linkText,linkNum,linkImg)) return; const s=this.sub, spr=(k,y)=>frameOf(linkImg,k,128,48,32,y-24);
    G.drawImage(linkText,0,160*['intro','search','status','error'].indexOf(s),192,160,0,0,192,160);
    if(s==='status'){const t=2*this.n%60; spr(t<20?0:1+Math.floor((t-20)/8),134);
      this.shown.forEach((v,i)=>[...(v===null?'--':String(v).padStart(2,'0'))].forEach((d,k,a)=>
        G.drawImage(linkNum,8*(d==='-'?10:+d),0,8,16,160+6*(k+2-a.length),32+16*i,8,16)));}
    else spr(8,134);
    if((s==='search'||s==='error')&&2*this.n%32<16) spr(s==='search'?6:7,86);}};

// ---- settings (not in the game: ours, after the last app) ----
const settingsBg=loadImg('settings_bg.png'), settingsText=loadImg('settings_text.png');
// values in the order of the text sheet, the first one is the default
const SETTINGS=[{key:'case',values:['pink','blue'],y:76},{key:'vibration',values:['on','off'],y:116},
  {key:'screen',values:['vertical','horizontal','full'],y:36},{key:'buttons',values:['show','touch','hide'],y:76}];
// the lines, from the top; the full screen has no casing: there the second one is about the red buttons
const settingRows=()=>[SETTINGS[2],SETTINGS[settings.screen==='full'?3:0],SETTINGS[1]], textRow=s=>SETTINGS.slice(0,SETTINGS.indexOf(s)).reduce((n,{values})=>n+values.length,0);
const settings={name:'SETTINGS',
  ...Object.fromEntries(SETTINGS.map(({key,values})=>{const v=load('settings',{})[key]; return [key,values.includes(v)?v:v==='alarms'?'off':values[0]];})),
  btn:makeButtons([36,76,116].flatMap(y=>[[74,y,98,y+32],[162,y,186,y+32],[98,y,162,y+32]])), // <, > and the box between them
  leave(){this.btn.reset();},
  down(x,y){this.btn.down(x,y);}, move(x,y){this.btn.move(x,y);},
  up(ok){const b=this.btn; b.up(ok);
    if(b.state==='tap'){const {key,values:v}=settingRows()[b.id/3|0]; this[key]=v[(v.indexOf(this[key])+(b.id%3===0?v.length-1:1))%v.length];
      save('settings',Object.fromEntries(SETTINGS.map(({key})=>[key,this[key]]))); if(key==='vibration') vibrate('light');} // only felt when it was turned on
    b.state=null;},
  draw(){if(!ready(settingsBg,settingsText,moveImg)) return; G.drawImage(settingsBg,0,0);
    settingRows().forEach((s,i)=>{const {key,values,y}=s;
      if(key==='buttons'){G.fillStyle=C.lcd; G.fillRect(8,y+8,64,16); G.drawImage(settingsText,11,160,42,16,8,y+8,42,16);} // its name, over CASE
      G.drawImage(settingsText,0,16*(textRow(s)+values.indexOf(this[key])),64,16,98,y+8,64,16);
      for(const k of [0,1]) frameOf(moveImg,2*k+(this.btn.held===3*i+k?1:0),24,32,74+88*k,y);});}};

// ---- what the game keeps in its save ----
// Where you are, the party's friendship, the day care and the Poké Radar chain. Your steps are the steps of the game, with
// its own numbers. The data is in world.js, made by journey.py.
const RATES=[20,20,10,10,10,10,5,5,4,4,1,1], EGG_SCORE=20; // % of each Pokémon of the grass; % of finding an egg every 256 steps
const dice=n=>Math.floor(Math.random()*n); // 0 to n-1
const world=Object.assign({leg:0,step:0,beat:0,care:0,cycle:0,pair:0,egg:0,left:0,charge:0,chain:0,count:0, best:[0,0,0],
  friend:WORLD.team.map(p=>p.friend), history:[...WORLD.history], gained:{}},load('story',{}),{
  store(){save('story',Object.fromEntries(Object.entries(this).filter(([,v])=>typeof v!=='function')));},
  at(){const [x,y]=WORLD.path[this.leg]; return [6*x+2,6*y-30];}, // where a mark of 16 x 16 goes on the map
  points:(kind,n)=>kind===0?n**3:kind===3?Math.floor(6*n**3/5)-15*n*n+100*n-140:Math.floor((kind===4?4*n**3:5*n**3)/(kind===4?5:4)),
  level(id){const kind=WORLD.growth[id]; let n=WORLD.level; const have=this.points(kind,n)+(this.gained[id]||0);
    while(n<100&&this.points(kind,n+1)<=have) n++; return n;},
  hatch(){this.history=[...this.history,WORLD.care[this.pair].baby].slice(-12); this.egg=0; this.pair=(this.pair+1)%WORLD.care.length; vibrate('medium');},
  radar(){ // it charges in 50 steps, and each time the chain may break
    if(this.chain){if(dice(100)<88){this.count=Math.min(this.count+1,999); return;} // the best patch, winning the battle
      this.best=[...this.best,this.count].sort((a,b)=>b-a).slice(0,3);
      this.chain=this.count=0; return;}
    const area=WORLD.areas[WORLD.path[this.leg][3]-1]; let roll=dice(100), k=0; if(!area) return; // no tall grass here
    while(roll>=RATES[k]) roll-=RATES[k++]; this.chain=area[k]; this.count=1;},
  walk(n){while(n>0){const leg=WORLD.path[this.leg], care=WORLD.care[this.pair]; // to the next thing that happens
      const k=Math.min(n,leg[2]-this.step,128-this.beat,256-this.care,255-this.cycle,50-this.charge); n-=k;
      this.step+=k; for(const [c,m] of [['beat',128],['care',256],['cycle',255],['charge',50]]) this[c]=(this[c]+k)%m;
      for(const id of care.pair) this.gained[id]=(this.gained[id]||0)+k;
      if(this.step===leg[2]){this.leg=(this.leg+1)%WORLD.path.length; this.step=0;}
      if(!this.beat) this.friend=this.friend.map(v=>v<255&&!dice(2)?v+1:v);
      if(!this.care&&!this.egg&&dice(100)<EGG_SCORE){this.egg=1; this.left=care.cycles;}
      else if(!this.cycle&&this.egg){if(this.left) this.left--; else this.hatch();}
      if(!this.charge) this.radar();}
    this.store();}});
// the DS's mosaic: what was drawn so far, in squares of size + 1
function mosaic(size,s=1){if(!size) return; const {width:w,height:h}=G.canvas, im=G.getImageData(0,0,w,h), a=new Int32Array(im.data.buffer), b=a.slice(), c=(size+1)*s, at=v=>Math.max(Math.floor((v+16*s)/c)*c-16*s,0);
  for(let y=0;y<h;y++) for(let x=0;x<w;x++) a[y*w+x]=b[at(y)*w+at(x)]; G.putImageData(im,0,0);}

// ---- pokémon list ----
// Touching one makes it jump; a touch elsewhere reads the party again. Nobody battles here, so the bars are always full.
const partyBg=loadImg('party_bg.png'), partyItem=loadImg('party_item.png');
const pokemonList={name:'POKéMON LIST', jump:null, place:i=>[16+96*(i%2),48*(i>>1)-12],
  find(x,y){return WORLD.team.findIndex((p,i)=>{const [a,b]=this.place(i); return x>=a+8&&x<a+56&&y>=b+24&&y<b+56;});},
  enter(){this.jump=null;},
  tap(x,y){const i=this.find(x,y); if(i>=0&&!this.jump) this.jump={slot:i,off:2,n:0,done:0,shown:0}; vibrate('light');},
  frame(){const j=this.jump; if(!j) return; if(j.done===8){this.jump=null; return;}
    if(!j.n){j.shown=j.off; j.off*=-1; j.n=1; j.done=Math.min(j.done+1,8);} else j.n--;},
  draw(){if(!ready(partyBg,partyItem,icons)) return; G.drawImage(partyBg,0,0);
    WORLD.team.forEach((p,i)=>{const [x,y]=this.place(i); monAt(p.id,x,y+(this.jump?.slot===i?this.jump.shown:0)); if(p.item) G.drawImage(partyItem,x+52,y+45);});}};

// ---- friendship checker ----
// The party walks around and bumps into each other. Hold a finger near one and it comes, faster and with more hearts the
// more it likes you, or runs away if it does not. Two taps on the empty screen make them all jump.
const heartsImg=loadImg('friend_hearts.png'), shadowImg=loadImg('friend_shadow.png');
const TIERS=[1,35,70,150,200,255], SPEED=[1,1.5,1.75,2], EDGE=[-26,201,-38,167], NEAR=[16,12]; // the game holds one from 8 pixels away
const unit=(x,y)=>{const d=Math.sqrt(x*x+y*y); return d?[x/d,y/d,d]:[0,0,0];};
const friends={name:'FRIENDSHIP CHECKER', mons:WORLD.team.map(p=>({id:p.id})), n:0, held:false, let:false, tapped:false, touched:-1, before:-1, sub:'idle', count:0, onmon:false,
  wander(m){[m.vx,m.vy]=unit(dice(64)-32,dice(64)-32);},
  act(m,what){m.act=what; m.up=m.clock=0;},
  near(m,d){return (this.x-m.x)**2+(this.y-m.y)**2<d*d;},
  go(m,way){const [x,y]=unit(this.x-m.x,this.y-m.y); m.vx=way*x*SPEED[m.much]; m.vy=way*y*SPEED[m.much];},
  think:{
    wander(m,i){if(!this.held){const [x,y,v]=unit(m.vx,m.vy); if(v>3){m.vx=x*v*.96; m.vy=y*v*.96;}}
      else if(this.touched<0&&this.near(m,48)){this.act(m,m.hates?'flee':'come'); this.think[m.act].call(this,m,i);}
      else if(this.touched===i&&this.near(m,NEAR[1])) this.act(m,m.hates?'sulk':'like');},
    come(m,i){if(!(this.held&&this.near(m,64))) this.act(m,'wander'); else if(this.touched<0||this.touched===i){if(this.near(m,NEAR[1])) this.act(m,'like'); else this.go(m,1);}},
    flee(m){if(this.held&&this.near(m,64)) this.go(m,-1); else this.act(m,'wander');},
    like(m){if(this.held&&this.near(m,NEAR[1])) m.vx=m.vy=0; else this.act(m,this.held&&this.near(m,64)?'come':'wander');},
    sulk(m){if(this.held&&this.near(m,NEAR[1])) m.vx=m.vy=0; else if(this.held&&this.near(m,64)) this.act(m,'flee');
      else{if(!this.held&&!m.vx&&!m.vy) this.wander(m); this.act(m,'wander');}},
    jump(m){m.vx=m.vy=0; m.clock=Math.min(m.clock+8,184); m.up=20*Math.sin(Math.min(m.clock,180)*(Math.PI/180)); if(m.clock>180){this.wander(m); this.act(m,'wander');}}},
  bump(a,b){ // b was hit by a, which stands still under the finger
    if((!b.vx&&!b.vy)||b.bumped){const [x,y]=unit(b.x-a.x,b.y-a.y); b.vx=x*1.6; b.vy=y*1.6; b.bumped=true;} else{b.vx*=-1; b.vy*=-1;} b.cool=20;},
  travel(){let left=1; const M=this.mons, [L,R,T,B]=EDGE; // one frame, stopping at each collision
    for(let k=0;k<12;k++){let t=left, what=null, a, b; const first=(when,...o)=>{if(when<t){t=when; [what,a,b]=o;}};
      for(const m of M){const x=m.x+m.vx*left, y=m.y+m.vy*left;
        if(x<L&&m.vx<0) first((L-m.x)/m.vx,'side',m); if(x>R&&m.vx>0) first((R-m.x)/m.vx,'side',m);
        if(y<T&&m.vy<0) first((T-m.y)/m.vy,'end',m); if(y>B&&m.vy>0) first((B-m.y)/m.vy,'end',m);}
      for(let j=1;j<M.length;j++) for(let i=0;i<j;i++){const p=M[i], q=M[j];
        const [x,y,d]=unit(p.x+p.vx*left-q.x-q.vx*left,p.y+p.vy*left-q.y-q.vy*left), close=(p.vx-q.vx)*x+(p.vy-q.vy)*y;
        if(d<32&&close<0) first(left-(32-d)/-close,'two',p,q);}
      t=Math.max(t,0); for(const m of M){m.x+=m.vx*t; m.y+=m.vy*t;}
      if(!what) return;
      if(what==='side'){a.vx*=-1; a.bumped=false;} else if(what==='end'){a.vy*=-1; a.bumped=false;}
      else if(a.act==='like') this.bump(a,b); else if(b.act==='like') this.bump(b,a);
      else{const [x,y]=unit(a.x-b.x,a.y-b.y), close=(a.vx-b.vx)*x+(a.vy-b.vy)*y;
        a.vx-=close*x; a.vy-=close*y; b.vx+=close*x; b.vy+=close*y; a.cool=b.cool=20; a.bumped=b.bumped=false;}
      left-=t; if(left<=0) return;}},
  enter(){this.mons.forEach((m,i)=>{let tier=0; while(tier<6&&world.friend[i]>=TIERS[tier]) tier++;
      Object.assign(m,{hates:tier<3,likes:tier>3,much:Math.abs(tier-3),x:32+128*(i%2),y:28+48*(i>>1),cool:0,bumped:false}); this.act(m,'wander'); this.wander(m); m.right=m.vx>0;});
    Object.assign(this,{n:0,held:false,let:false,tapped:false,touched:-1,before:-1,sub:'idle',count:0});},
  leave(){this.held=this.let=false;},
  down(x,y){this.x=Math.floor(x); this.y=Math.floor(y); this.held=this.tapped=true; this.let=false;},
  move(x,y){if(this.held){this.x=Math.floor(x); this.y=Math.floor(y);}},
  up(){this.let=true;}, // a quick tap still counts for one frame
  taps(){this.count++; const on=this.touched>=0, to=(sub,n=this.count)=>{this.sub=sub; this.count=n;}, first=()=>{this.onmon=on; to('first',0);};
    if(this.sub==='idle'){if(this.tapped) first();}
    else if(this.sub==='first'){if(this.held){if(this.count>6) to('long');} else to(this.onmon?'idle':'between',0);}
    else if(this.sub==='long'){if(!this.held) to('idle');}
    else if(this.sub==='between'){if(!this.tapped){if(this.count>8) to('idle');} else if(on) first(); // 6 in the game
      else{to('jump'); for(const m of this.mons){this.act(m,'jump'); m.cool=0;} vibrate('medium');}}
    else to(this.mons.some(m=>m.act==='jump')?'jump':'idle');},
  frame(){this.n++; this.touched=this.held?this.mons.findIndex(m=>this.near(m,NEAR[0])):-1;
    if(this.touched>=0&&this.touched!==this.before) vibrate('light'); this.before=this.touched; // its cry, in the game
    this.taps();
    this.mons.forEach((m,i)=>{if(m.cool>0) m.cool--; else this.think[m.act].call(this,m,i); if(m.act!=='jump') m.clock++;});
    if(this.sub!=='jump'){this.travel(); for(const m of this.mons) if(m.act!=='like'&&m.act!=='sulk') m.right=m.vx>0;}
    this.tapped=false; if(this.let) this.held=this.let=false;},
  draw(){if(!ready(heartsImg,shadowImg,icons,icons2)) return; const f=Math.floor;
    for(const m of this.mons) if(m.act==='jump'&&m.clock<=140) G.drawImage(shadowImg,f(m.x)-16,f(m.y)+10);
    for(const m of this.mons) monAt(m.id,f(m.x)-32,f(m.y-m.up)-32,f(this.n/10)%2,m.right);
    for(const m of this.mons) if(m.act==='like'&&m.likes){const k=f(m.clock/15)%(m.much+1); if(k<m.much) frameOf(heartsImg,k,72,40,f(m.x)-36,f(m.y)-32);}}};

// ---- berry searcher ----
// Where you are and the places that have berries, which here are always ripe. A touch looks again.
const berryBg=loadImg('berry_bg.png');
const berrySearcher={name:'BERRY SEARCHER', n:0, look:-1,
  enter(){this.n=0; this.look=-1;},
  tap(){if(this.look<0){this.look=0; vibrate('light');}},
  frame(){this.n++; if(this.look>=0&&++this.look===19) this.look=-1;},
  draw(){if(!ready(berryBg,mapMarks)) return; berryMap(); if(berryHere()) frameOf(mapMarks,0,16,16,...world.at());}};
const berrySize=()=>{const l=berrySearcher.look; return l<0?0:l<2?6:6-Math.floor((l-1)/3);}, berryHere=()=>berrySize()<3&&berrySearcher.n%30<15;
function berryMap(){G.drawImage(berryBg,0,0); for(const [x,y] of WORLD.berries) frameOf(mapMarks,1,16,16,6*x+2,6*y-30); mosaic(berrySize());}

// ---- day-care checker ----
// The pair in the day care, their levels, and the egg. A touch looks again. Each step is one point of experience.
const careBg=loadImg('daycare_bg.png'), careNum=loadImg('daycare_num.png');
const daycare={name:'DAY-CARE CHECKER', n:0, look:-1, seen:null,
  read(){const {pair,sexes}=WORLD.care[world.pair]; this.seen={egg:world.egg,mons:pair.map((id,i)=>[id,world.level(id),sexes[i]])};},
  enter(){this.n=0; this.look=-1; this.read();},
  tap(){if(this.look<0){this.look=0; vibrate('light');}},
  frame(){this.n++; if(this.look>=0){this.look++; if(this.look===1) this.read(); else if(this.look===41) this.look=-1;}},
  draw(){if(!ready(careBg,careNum,icons,icons2)) return; G.drawImage(careBg,0,0); const l=this.look, size=l<0?0:l<2?10:10-Math.floor((l-1)/4);
    mosaic(size); if(size>3) return;
    this.seen.mons.forEach(([id,level,sex],i)=>{monAt(id,i?120:8,80,Math.floor(this.n/10)%2,!i);
      [...String(level).padStart(3)].forEach((d,k)=>{if(d!==' ') frameOf(careNum,+d,16,16,104*i+24+16*k,16);});
      if(sex==='m'||sex==='f') frameOf(careNum,sex==='f'?11:10,16,16,104*i+72,16);});
    if(this.seen.egg) monAt(EGG,64,88);}};

// ---- pokémon history ----
// The last 12 Pokémon obtained, the oldest first. It starts full, in the order of the story; then comes what hatches.
const historyBg=loadImg('history_bg.png');
const pokemonHistory={name:'POKéMON HISTORY',
  tap(x,y){const c=Math.floor((x-8)/40), r=Math.floor((y-14)/48); if(c>=0&&c<4&&r>=0&&r<3) vibrate('light');}, // its cry, in the game
  draw(){if(!ready(historyBg,icons)) return; G.drawImage(historyBg,0,0); world.history.forEach((id,i)=>monAt(id,40*(i%4),48*(i>>2)));}};

// ---- trainer counter ----
// Despite the name, the Poké Radar chain that is going on and the three longest ones. On the podium are the first three of
// the party, not the species of each chain as in the game. A touch makes one of them jump.
const podiumBg=loadImg('trainer_bg.png'), chainNum=loadImg('trainer_num.png');
const PODIUM=[[48,-16,124,16],[64,32,80,120],[128,48,144,136],[0,56,16,144]]; // icon, number: now, 1st, 2nd, 3rd
const trainerCounter={name:'TRAINER COUNTER', jump:0, n:0,
  enter(){this.jump=0;},
  tap(x,y){if(this.jump) return; const i=[1,2,3].find(i=>{const [a,b]=PODIUM[i]; return x>=a+8&&x<a+56&&y>=b+14&&y<b+50;}); if(i){this.jump=i; this.n=0; vibrate('light');}},
  frame(){if(this.jump&&++this.n>16) this.jump=0;},
  draw(){if(!ready(podiumBg,chainNum,icons,icons2)) return; G.drawImage(podiumBg,0,0);
    const all=[world.chain?[world.chain,world.count]:null,...world.best.map((n,i)=>[WORLD.team[i].id,n])];
    for(const i of [0,1,2,3]) if(all[i]) [...String(all[i][1]).padStart(3)].forEach((d,k)=>{if(d!==' ') frameOf(chainNum,+d,8,16,PODIUM[i][2]+8*k,PODIUM[i][3]);});
    for(const i of [3,2,1,0]) if(all[i]){const up=this.jump===i&&i?Math.floor(24*Math.sin(11.25*this.n*(Math.PI/180))):0; monAt(all[i][0],PODIUM[i][0],PODIUM[i][1]-up,up>0?Math.floor(this.n/10):0);}}};

// ---- apps ----
// same order as the game; "no" is the app's number there (the gaps are apps we do not have)
const digital={name:'DIGITAL WATCH', draw:watch, backlight:true};
const apps=[[1,digital],[2,calculator],[3,memo],[4,pedometer],[5,pokemonList],[6,friends],[7,dowsing],[8,berrySearcher],[9,daycare],[10,pokemonHistory],[11,counter],[12,analog],[13,markingMap],[14,link],[15,coin],[16,moveTester],[17,calendar],
  [18,dotArtist],[19,roulette],[20,trainerCounter],[21,timer],[22,colorChanger],[23,matchup],[24,stopwatch],[25,alarm],[26,settings]]
  .map(([no,app])=>Object.assign(app,{no}));
let cur=0;

// ---- clock source ----
// ?t=21:18 freezes the time (to compare screens)
const t0=/^([01]\d|2[0-3]):([0-5]\d)$/.exec(new URLSearchParams(location.search).get('t')||'');
let frozen=t0?{h:+t0[1],m:+t0[2]}:null;
function getDate(){return new Date(Date.now());}
function getTime(){
  if(frozen) return frozen;
  const d=getDate(); return {h:d.getHours(),m:d.getMinutes()};
}

function watch(){
  const {h,m}=getTime();
  const bg=C===LIT?watchBgLit:watchBg;
  if(bg.complete&&bg.naturalWidth) G.drawImage(bg,0,0);
  // same tiles as the game
  drawDigit(1,5,h/10|0);  drawDigit(6,5,h%10);
  drawDigit(13,5,m/10|0); drawDigit(18,5,m%10);
}
// ---- render ----
function draw(){
  layout(); if(P.casing&&!ready(caseImg[P.casing+settings.case])) X.clearRect(0,0,P.W,P.H); // the one of the page's style is behind
  else{X.fillStyle=BLACK; X.fillRect(0,0,P.W,P.H);}
  // screen on the DS grid, scaled without smoothing
  C=pressed&&apps[cur].backlight?LIT:NORMAL;
  if(P===LAYOUTS.full){P.draw(); return;}
  G.fillStyle=C.lcd; G.fillRect(0,0,GW,GH);
  apps[cur].draw(); change.draw(); recolor();
  X.imageSmoothingEnabled=false;
  X.drawImage(LC,P.x,P.y,P.w,P.h);
  nav.draw();
}
// unlike the game, the timer and the alarm come to the front when they go off
function alertFrom(app){change.alert=apps.indexOf(app);}

// Changing apps, with the game's timing (one step per frame): a curtain closes from the top and the
// bottom, the app changes behind it, and it opens from the middle. Pressing again before it opens
// shows the app number, and from then on each press skips one more app.
const CURTAIN='#313131', digitsInv=loadImg('digits_inv.png'); // curtain color from the game file
const change={phase:'idle', n:0, to:0, dir:0, more:false, alert:null,
  shown(){return this.phase==='idle'?cur:this.to;}, // the app the dots should point at
  skip(dir){this.to=(this.to+dir+apps.length)%apps.length;},
  begin(){release(false); this.phase='close'; this.n=0; this.to=cur; this.more=false;},
  press(dir){if(this.phase!=='load'&&this.phase!=='open') vibrate('light');
    if(this.phase==='idle'){this.begin(); this.dir=dir;}
    else if(this.phase==='close'){this.more=true; this.dir=dir;}
    else if(this.phase==='wait'){this.phase='pick'; this.n=30;}
    else if(this.phase==='pick'){this.skip(dir); this.n=30;}},
  jump(i){ // straight to an app (dots and alerts)
    if(this.phase==='idle'){if(i===cur) return; this.begin();}
    if(this.phase==='load'||this.phase==='open') return;
    this.to=i; this.dir=0;},
  frame(){
    if(this.phase==='idle'){
      const a=this.alert; this.alert=null; if(a===null||a===cur) return;
      apps[cur].keep=true; // an alert is not a choice: nothing starts over
      this.jump(a);
    }
    this.n+=this.phase==='close'||this.phase==='open'?1:-1;
    if(this.phase==='close'&&this.n===7){this.skip(this.dir); this.phase=this.more?'pick':'wait'; this.n=this.more?30:4;}
    else if((this.phase==='wait'&&this.n===0)||(this.phase==='pick'&&this.n<0)){this.phase='load'; this.n=6;}
    else if(this.phase==='load'&&this.n===3){apps[cur].leave?.(); cur=this.to; apps[cur].enter?.();}
    else if(this.phase==='load'&&this.n===0){this.phase='open'; this.n=1;}
    else if(this.phase==='open'&&this.n===6) this.phase='idle';},
  closed(){return this.phase==='idle'?0:this.phase==='close'?Math.min(16*this.n,80):this.phase==='open'?Math.max(80-24*this.n,0):80;}, // how far, from 0 to 80
  draw(w=GW,h=GH){if(this.phase==='idle') return;
    const c=Math.round(this.closed()*h/160);
    G.fillStyle=CURTAIN; G.fillRect(0,0,w,c); G.fillRect(0,h-c,w,c);
    if(this.phase==='pick'){const no=apps[this.to].no;
      frameOf(digitsInv,no/10|0,16,32,w-40,8); frameOf(digitsInv,no%10,16,32,w-24,8);}}};

// ---- previous / next buttons ----
// The game's two red buttons. Standing up they lie below the screen, flat side towards it, cut by the edge of the device as
// they are by the edge of the DS, and the casing is rearranged; lying down everything is where the game has
// it. The touch area is the whole strip between the screen and the edge.
const caseImg={}, navImg=loadImg('buttons.png'), navWide=loadImg('buttons_wide.png');
for(const {casing} of Object.values(LAYOUTS)) for(const color of ['pink','blue']) caseImg[casing+color]=loadImg(`${casing}_${color}.png`);
const nav={held:-1, look:0, n:0, seen:0, // look: 0 up, 1 half down (refused), 2 down; seen: frames that the hidden ones still show
  at(e){const x=e.offsetX, y=e.offsetY; if(x<0||x>=P.W||y<0||y>=P.H) return -1; if(P===LAYOUTS.full) return y<P.h-8?-1:x<P.W/2?0:1;
    if(P===LAYOUTS.vertical) return y<P.y+P.h+16?-1:x<P.W/2?0:1; return x<P.x+P.w+12?-1:y<P.H/2?0:1;},
  down(i){this.held=i; this.n=0; this.seen=12; this.look=change.phase==='load'||change.phase==='open'?1:2;}, // refused while an app opens
  up(ok){if(this.held<0) return; const go=ok&&this.look===2&&this.n<7; const i=this.held; this.held=-1; this.look=0;
    if(go) change.press(i?1:-1);}, // sliding off also counts, like in the game
  frame(){if(this.held<0&&this.seen) this.seen--; if(this.held===0&&this.look===2&&this.n<7&&++this.n===7) change.press(-1);}, // "previous" does not wait for the release
  draw(){const c=caseImg[P.casing+settings.case], up=P===LAYOUTS.vertical, img=up?navImg:navWide, [w,h]=up?[64,32]:[32,64], [x,y]=P.nav;
    if(!ready(c)) return; X.drawImage(c,0,0,P.W,P.H); if(!ready(img)) return;
    for(const i of [0,1]){const look=this.held===i?32*this.look:0; X.drawImage(img,up?64*i:look,up?look:64*i,w,h,x+(up?128*i:0),y+(up?0:128*i),2*w,2*h);}}};

// ---- input ----
addEventListener('keydown',e=>{
  if(/INPUT|SELECT/.test(e.target.tagName)) return;
  if(e.key==='ArrowRight'||e.key==='ArrowLeft'){if(!e.repeat&&!touching&&nav.held<0) nav.down(e.key==='ArrowRight'?1:0);}
  else if(change.phase==='idle'&&apps[cur].key?.(e)) e.preventDefault();});
addEventListener('keyup',e=>{if(e.key==='ArrowRight'||e.key==='ArrowLeft') nav.up(true); else apps[cur].keyup?.();});
addEventListener('blur',()=>nav.up(false));
const toGrid=e=>P===LAYOUTS.full?P.at(e.offsetX/2,e.offsetY/2):[(e.offsetX-P.x)*GW/P.w,(e.offsetY-P.y)*GH/P.h];
let touching=false, start=[0,0];
// Where the finger may slide. A swipe that starts anywhere else belongs to the system of the band, so it does nothing here.
for(const a of [friends,markingMap,dotArtist]) a.drag=()=>true;
memo.drag=(x,y)=>x<160&&y>=0; roulette.drag=(x,y)=>inCircle(x,y,80,80,76); colorChanger.drag=(x,y)=>y>=112;
const swiped=e=>!start[3]&&Math.max(Math.abs(e.offsetX-start[0]),Math.abs(e.offsetY-start[1]))>16;
const onScreen=e=>e.offsetX>=P.x&&e.offsetX<P.x+P.w&&e.offsetY>=P.y&&e.offsetY<P.y+P.h;
// where the pointer is, in band pixels, whatever the size of the canvas on the page
const onBand=e=>{const r=CV.getBoundingClientRect(); return {button:e.button,buttons:e.buttons,pointerId:e.pointerId,offsetX:(e.clientX-r.left)*P.W/r.width,offsetY:(e.clientY-r.top)*P.H/r.height};};
CV.addEventListener('pointerdown',e=>{e=onBand(e); if(e.button||touching||nav.held>=0) return;
  if(nav.at(e)>=0){CV.setPointerCapture(e.pointerId); nav.down(nav.at(e)); return;}
  if(change.phase!=='idle'||!onScreen(e)||P.open>e.offsetY) return;
  const rings=a=>a===timer?timer.state==='RING':a===alarm&&alarm.ringing(), loud=[timer,alarm].filter(rings);
  if(loud.length&&!rings(apps[cur])){loud.forEach(a=>a.hush()); return;} // ringing behind another app: this touch only hushes it
  touching=pressed=true; start=[e.offsetX,e.offsetY,toGrid(e),apps[cur].drag?.(...toGrid(e))];
  CV.setPointerCapture(e.pointerId);
  apps[cur].down?.(...toGrid(e));});
CV.addEventListener('pointermove',e=>{e=onBand(e); if(nav.held>=0&&nav.at(e)!==nav.held&&e.buttons) nav.up(true);
  if(!touching) return;
  if(swiped(e)){release(false); return;}
  if(!onScreen(e)) pressed=false; // the light goes out when the finger leaves the screen
  apps[cur].move?.(...toGrid(e));});
function release(ok){if(!touching)return; touching=pressed=false; apps[cur].up?.(ok); if(ok) apps[cur].tap?.(...start[2]);} // tap: where the finger came down
CV.addEventListener('pointerup',e=>{e=onBand(e); nav.up(true); release(!swiped(e));});
for(const t of ['pointercancel','lostpointercapture']) CV.addEventListener(t,()=>{nav.up(false); release(false);});
