// Miketch. Copyright (C) 2026 Luiz Bizzio. License: GNU GPL version 3 (SPDX: GPL-3.0-only), without any warranty.
// https://github.com/luizbizzio/miketch
// Only when this page has no art/: takes it from a copy of the game, with the same Python that a computer would run, inside the browser.
const $=id=>document.getElementById(id);
const PYODIDE='https://cdn.jsdelivr.net/pyodide/v0.29.3/full/';
$('open').addEventListener('click',()=>$('rom').click());
$('rom').addEventListener('change',async e=>{const file=e.target.files[0]; e.target.value=''; if(!file) return;
  const say=t=>{$('say').textContent=t;}; $('open').disabled=true;
  try{
    say('Getting the tools ready. The first time takes a little longer.');
    const {loadPyodide}=await import(PYODIDE+'pyodide.mjs'), py=await loadPyodide({indexURL:PYODIDE}); await py.loadPackage('pillow',{messageCallback(){}});
    for(const f of ['extract.py','journey.py']) py.FS.writeFile('/home/pyodide/'+f,await (await fetch('rom/'+f)).text());
    say('Reading your copy...'); await new Promise(r=>setTimeout(r,50));
    py.FS.writeFile('/copy',new Uint8Array(await file.arrayBuffer()));
    py.runPython("import sys; sys.argv=['extract.py','/copy']; import extract; extract.OUT='/art'; extract.main()");
    say('Walking through its world...'); await new Promise(r=>setTimeout(r,50));
    py.runPython("import journey; journey.OUT='/art'; journey.main()");
    const files={}; for(const n of py.FS.readdir('/art')) if(n[0]!=='.'&&n!=='pictures.js') files[n]=new Blob([py.FS.readFile('/art/'+n)],{type:n.endsWith('.png')?'image/png':'text/javascript'});
    await artStore('readwrite',s=>s.put(files,'files')); location.reload();
  }catch(err){console.error(err); $('open').disabled=false;
    say(/ROM|SystemExit|zip/i.test(err.message)?'That is not the version Miketch knows: Platinum, USA, Rev 1. Try another file.':'Your copy could not be read. Check your connection and try again.');}});
