// Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
// https://github.com/luizbizzio/miketch
// Finds the art and then starts the simulator. The art is in art/, made by rom/extract.py and rom/journey.py. Without that
// folder, the page asks for a copy of the game (rom/open.js) and keeps what it takes from it in this browser (IndexedDB).
{ // the page as it was left, while the rest comes
  const {case:color,screen='vertical'}=document.documentElement.dataset, scr=document.getElementById('scr');
  for(const [key,value] of [['case',color],['screen',screen]]) document.querySelector(`#${key} [value=${value}]`).checked=true;
  if(screen==='horizontal'){document.body.classList.add('lying'); [scr.width,scr.height]=[480,336];}
  const app=decodeURIComponent(location.hash.slice(1)); // the name and the tip of that app come with page.js
  if(app&&app!=='digital-watch') for(const id of ['no','now','tip']) document.getElementById(id).textContent='\u00a0';}
const ART={files:null};
const artURL=name=>ART.files?.[name]??'art/'+name;
const artStore=(mode,what)=>new Promise((done,fail)=>{const o=indexedDB.open('miketch',1);
  o.onupgradeneeded=()=>o.result.createObjectStore('art'); o.onerror=()=>fail(o.error);
  o.onsuccess=()=>{const t=o.result.transaction('art',mode), r=what(t.objectStore('art')); t.oncomplete=()=>{o.result.close(); done(r.result);}; t.onabort=t.onerror=()=>{o.result.close(); fail(t.error);};};});
const once=src=>new Promise((done,fail)=>{const s=document.createElement('script'); s.src=src; s.onload=done; s.onerror=()=>fail(Error('missing '+src)); document.body.append(s);});
const pause=ms=>new Promise(r=>setTimeout(r,ms));
const script=async src=>{for(const ms of [300,1000,3000]) try{return await once(src);}catch{await pause(ms);} return once(src);}; // a bad connection may lose one of them
// without the art this one is missing for good: no point in insisting
const look=async src=>{try{return await once(src);}catch(e){const r=await fetch(src,{method:'HEAD'}).catch(()=>null); if(r?.status===404) throw e; return script(src);}};
(async()=>{
  try{await (location.protocol==='file:'?once:look)('art/hands.js'); if(typeof HANDS==='undefined') throw Error('not the art'); // some servers answer a missing file with the page itself
    // every picture in one file (see bundle() in rom/extract.py): they all come, or else each one is asked for by itself
    await script('art/pictures.js').then(()=>{ART.files=PICTURES;}).catch(()=>{});}
  catch{const files=await artStore('readonly',s=>s.get('files')).catch(()=>null);
    if(!files){document.body.classList.add('empty'); document.getElementById('copy').hidden=false; return script('rom/open.js');}
    ART.files=Object.fromEntries(Object.entries(files).map(([n,b])=>[n,URL.createObjectURL(b)])); await script(artURL('hands.js'));}
  for(const src of [artURL('data.js'),artURL('world.js'),'app.js','full.js','page.js']) await script(src); // they came together (index.html), and run in this order
})().catch(e=>{document.getElementById('tip').textContent='The simulator did not start ('+e.message+'). Reload the page to try again.';});
