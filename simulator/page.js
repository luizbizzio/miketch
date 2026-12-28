// Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
// https://github.com/luizbizzio/miketch
// The page around the band: case and screen, the shelf of apps and steps.
const $=id=>document.getElementById(id);

// ---- case and screen: the same Settings as on the band ----
for(const key of ['case','screen']) $(key).addEventListener('change',e=>{settings[key]=e.target.value;
  save('settings',Object.fromEntries(SETTINGS.map(({key})=>[key,settings[key]])));});
function syncSettings(){for(const key of ['case','screen']){const i=document.querySelector(`#${key} [value=${settings[key]}]`); if(!i.checked) i.checked=true;}
  const root=document.documentElement; if(root.dataset.case!==settings.case){root.dataset.case=settings.case; document.querySelector('[name=theme-color]').content=settings.case==='blue'?'#60a0ec':'#ff7e98';}
  root.dataset.screen=settings.screen; document.body.classList.toggle('lying',settings.screen==='horizontal');}

// ---- the shelf: every app in small, as it is right now ----
const TIPS=new Map([[digital,'Tells the time. Hold the screen to light it up.'],[calculator,'Adds up. Your keyboard works too.'],[memo,'Draw with a finger. The pencil and the eraser are on the side.'],
  [pedometer,'Counts your steps. Walk with the button under the band.'],[pokemonList,'Your party of six. Tap one and it jumps.'],[friends,'Hold a finger on the screen and your Pokémon come to it. The ones who like you bring hearts.'],
  [dowsing,'Touch the radar to send a wave. Something is buried nearby: walk over it to pick it up.'],[berrySearcher,'Where the berries are ripe. You are the blinking square.'],[daycare,'The two Pokémon in the day care. Keep walking and an egg may turn up.'],
  [pokemonHistory,'The last twelve Pokémon you got.'],[counter,'Counts whatever you like, one tap at a time.'],[analog,'The same time, with hands. Hold it to light it up.'],[markingMap,'Sinnoh. Drag the six markers anywhere.'],
  [link,'Finds out what the band is connected to. Stay still while it listens.'],[coin,'Heads or tails? Tap the coin.'],[moveTester,'Pick a type and who takes the hit, and see how much it hurts.'],[calendar,'Tap the days you want to remember.'],
  [dotArtist,'Tap or drag: every dot has four shades.'],[roulette,'Draw your own wheel, then press play and stop.'],[trainerCounter,'Your longest Poké Radar chains, on a podium.'],[timer,'Set the minutes and it goes off when they are over, whatever app you are in.'],
  [colorChanger,'Slide to give the screen another color.'],[matchup,'How well two Pokémon get along. Press the button between them.'],[stopwatch,'Tap to start and stop. Hold it if you dare.'],[alarm,'Set the time and switch it on. It rings over any app.'],[settings,'Screen, case and vibration, as on the band. In Full, it can hide the red buttons.']]);
const title=a=>a.name.toLowerCase().replace(/(^|[ -])\w/g,c=>c.toUpperCase());
const number=a=>a===settings?'':String(a.no).padStart(2,'0'); // Settings is not one of the 25 of the game
const shelf=apps.map((a,i)=>{const b=document.createElement('button'), c=document.createElement('canvas'); b.type='button'; b.title=(number(a)+' '+title(a)).trim(); b.setAttribute('aria-label',title(a)); c.width=GW; c.height=GH;
  b.append(c); b.addEventListener('click',()=>change.jump(i)); $('pages').append(b); return {b,g:c.getContext('2d',{willReadFrequently:true})};});
function picture(i){const own=G, light=C, a=apps[i]; G=shelf[i].g; C=NORMAL; G.setTransform(1,0,0,1,0,0); G.fillStyle=C.lcd; G.fillRect(0,0,GW,GH);
  if(a===friends&&a.mons[0].x===undefined||a===daycare&&!a.seen) a.enter(); a.draw(); recolor(); G=own; C=light;}
let shown=-1, painted=-1, beat=0;
// Every app has its own address: #dowsing-machine
const slug=a=>a.name.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/[^a-z0-9]+/g,'-');
const asked=()=>apps.findIndex(a=>'#'+slug(a)===location.hash.toLowerCase());
let written=0; // the first one needs no address
if(asked()>0){written=cur=asked(); layout(); apps[cur].enter?.();} // the page opens on that app
addEventListener('hashchange',()=>{if(asked()>=0) change.jump(asked());});
function syncShelf(){const now=change.shown();
  if(now!==shown){shelf[shown]?.b.removeAttribute('aria-current'); shown=now; shelf[now].b.setAttribute('aria-current','true'); $('now').textContent=title(apps[now]); $('no').textContent=number(apps[now]); $('tip').textContent=TIPS.get(apps[now]);
    const p=$('pages'), b=shelf[now].b; if(p.scrollWidth>p.clientWidth) p.scrollLeft=b.offsetLeft-(p.clientWidth-b.offsetWidth)/2; // on a phone the shelf slides
    CV.style.touchAction=apps[now].drag?'none':'pan-y'; // where nothing is dragged, a finger on the band can move the page
    $('walk').hidden=![pedometer,friends,dowsing,berrySearcher,daycare,pokemonHistory,markingMap,link,trainerCounter].includes(apps[now]); $('turns').hidden=apps[now]!==dowsing;}
  if(change.phase==='idle'&&cur!==written){written=cur; history.replaceState(null,'','#'+slug(apps[cur]));}
  if(painted!==colorChanger.theme&&allArt()){painted=colorChanger.theme; apps.forEach((_,i)=>picture(i));}
  else if(painted<0){if(beat++%15===0) apps.forEach((_,i)=>picture(i));} // each one as soon as its pictures are here
  else if(++beat%15===0) picture(beat%30?cur:beat/30%apps.length);} // the open one often, the others in turns
const allArt=()=>ready(...IMAGES);

// ---- steps ----
const walkBtn=$('walkBtn'); let walking=0;
const stopWalking=()=>{clearInterval(walking); walking=0;};
walkBtn.addEventListener('pointerdown',e=>{if(e.button) return; stopWalking(); pedometer.walk(); walking=setInterval(()=>pedometer.walk(),8*FRAME);}); // one step every 8 frames
for(const t of ['pointerup','pointerleave','pointercancel','blur']) walkBtn.addEventListener(t,stopWalking);
walkBtn.addEventListener('keydown',e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault(); pedometer.walk();}});
for(const b of document.querySelectorAll('[data-turn]')) b.addEventListener('click',()=>dowsing.turn(b.dataset.turn*Math.PI/8));
$('walkFar').addEventListener('click',()=>pedometer.walk(500));

// ---- logic and screen both update at the rate of the game, whatever the monitor's ----
let last=performance.now(), awake=0, idle=0;
// Nobody moves in an app without frame() (the Kitchen Timer goes by itself): it is only drawn after something is touched, and now and then for the clock and the steps.
for(const t of ['pointerdown','pointermove','pointerup','pointercancel','keydown','keyup','change','click','hashchange','focus','blur']) addEventListener(t,()=>{awake=15;},{capture:true,passive:true});
const still=()=>!awake&&!apps[cur].frame&&apps[cur]!==timer&&change.phase==='idle'&&change.alert===null&&nav.held<0&&!nav.seen&&!touching&&!walking&&painted===colorChanger.theme;
(function loop(){requestAnimationFrame(loop); // first of all: a mistake in one frame must not stop the next ones
  const now=performance.now(); let n=Math.floor((now-last)/FRAME); last+=n*FRAME; const ticked=n>0;
  for(n=Math.min(n,10);n>0;n--){
    timer.tick(); alarm.frame(); // these two keep working (and vibrating) behind any app
    if(apps[cur]!==alarm) apps[cur].frame?.();
    nav.frame(); change.frame();}
  if(!ticked) return;
  if(!still()||idle%15===0) draw();
  idle=still()?idle+1:0; if(awake) awake--;
  syncSettings(); syncShelf();})();
