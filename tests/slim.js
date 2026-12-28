// The files that tools/slim.py makes for the band have to be the same program, line by line. Usage: node tests/slim.js <folder with node_modules>
const fs=require('fs'), os=require('os'), path=require('path'), {execFileSync}=require('child_process');
const {LuaFactory}=require(path.resolve(process.argv[2],'node_modules/wasmoon'));
(async()=>{const to=fs.mkdtempSync(path.join(os.tmpdir(),'slim-')), from=path.join(__dirname,'../face/app/lua'); execFileSync('python',[path.join(__dirname,'../tools/slim.py'),to]);
  const l=await new LuaFactory().createEngine(), same=await l.doString('return function(a,b,n) return string.dump(assert(load(a,"@"..n)))==string.dump(assert(load(b,"@"..n))) end');
  let bad=0, was=0, is=0; for(const f of fs.readdirSync(to)){const [a,b]=[from,to].map(d=>fs.readFileSync(path.join(d,f),'utf8')); was+=a.length; is+=b.length; if(!same(a,b,f)){bad++; console.log('FAIL',f);}}
  fs.rmSync(to,{recursive:true}); console.log(`${fs.readdirSync(from).filter(f=>f.endsWith('.lua')).length} files, ${was} -> ${is} bytes,`,bad?bad+' DIFFERENT':'the same program'); process.exit(bad?1:0);})();
