const fs=require('fs'),assert=require('node:assert/strict'),vm=require('node:vm'),{DatabaseSync}=require('node:sqlite'),os=require('os');
const html=fs.readFileSync('release/index.html','utf8');
for(const h of [html,fs.readFileSync('release/apple/AnkiSync/Resources/AnkiSync.html','utf8')])for(const m of h.matchAll(/<script([^>]*)>([\s\S]*?)<\/script>/g))if(!m[1].includes('application/json'))new vm.Script(m[2]);
global.window=global;global.JSZip=require('jszip');global.ankiIsStarDeck=()=>false;
global.initSqlJs=async()=>({Database:class{
 constructor(){this.dir=fs.mkdtempSync(os.tmpdir()+'/anki-');this.path=this.dir+'/c';this.db=new DatabaseSync(this.path)}
 run(q,params=[]){this.db.prepare(q).run(...params)}
 exec(q){return [{values:this.db.prepare(q).all().map(row=>Object.values(row))}]}
 export(){return fs.readFileSync(this.path)}
 close(){this.db.close();fs.rmSync(this.dir,{recursive:true})}
}});
const evalPart=(a,b)=>vm.runInThisContext(html.slice(html.indexOf(a),html.indexOf(b,html.indexOf(a))));
for(const name of ['ankisync-sync-merge-core','ankisync-compact-codec'])vm.runInThisContext(html.split('<script id="'+name+'">')[1].split('</script>')[0]);
evalPart('globalThis.Journal33=', '</script>');evalPart('globalThis.Manual34=', 'window.F31=');
evalPart('async function ankiReadImportLinkedState','const ANKI_SOURCE_FOLDER_KEY');evalPart('async function saveAllDecksToFile','function initSketchCanvas');
global.J=Journal33;global.check=J.check;evalPart('async function archive(file,name)','async function local(a,');
const M=Manual34,dev='device-'+'b'.repeat(32),other='device-'+'c'.repeat(32),key='deck-'+'a'.repeat(16),name='Echo.apkg';
const cards=[{id:'1',front:'question',back:'answer'}];
function build(r,k=key){return saveAllDecksToFile('x',{buildOnly:true,exportFilename:name,manual34:{key:k,receipts:r.receipts,seen:r.seen,deck:{name:'Echo',sourceFileName:name,cards:r.cards}}}).then(x=>x.blob)}
function store(blob){
 const map=new Map();let clock=1;
 const file={async getFile(){return new File([blob],name,{lastModified:clock})},async createWritable(){let draft;return {async write(b){draft=b},async close(){blob=draft;clock++},async abort(){}}}};
 const dir={map,async *keys(){yield*map.keys()},async removeEntry(n){map.delete(n)},async getFileHandle(n,{create}={}){
 if(!map.has(n)&&!create)throw new DOMException('Missing','NotFoundError');
 return {getFile:async()=>new Blob([map.get(n)||'']),createWritable:async()=>{let tmp;return {write:async s=>tmp=s,close:async()=>map.set(n,tmp),abort:async()=>{}}}}
 }};
 return {name,file,dir}
}
const dbMap=new Map();function mockTx(){const tx={objectStore:()=>({put(v,k){dbMap.set(k,v);return {result:k}},get(k){let r={result:dbMap.get(k)};queueMicrotask(()=>r.onsuccess?.());return r}})};queueMicrotask(()=>tx.oncomplete?.());return tx}
async function controller(base,apple){
 const link=store(base);
 const folder={name:'Anki',async *entries(){yield [name,{...link.file,kind:'file'}]},async getDirectoryHandle(){return {async getDirectoryHandle(){return link.dir}}}};
 const els={},nothing=()=>{},element=()=>({classList:{contains:()=>true},dataset:{},replaceChildren:nothing});
 Object.assign(global,{document:{getElementById:k=>els[k]??=element(),createElement:element,addEventListener:nothing},Option:class{},setInterval:nothing,confirm:()=>true,appState:{decks:{},categories:[]},idbDB:{transaction:mockTx},indexedDB:{open:()=>{const r={};queueMicrotask(()=>r.onerror());return r}},
 showDirectoryPicker:async()=>folder,ankiUXWrite:nothing,ankiUXOrderKey:'order',ankiUXDeckOrder:()=>[],switchTab:nothing,renderDecks:nothing,renderCategories:nothing,refreshAnkiImportDeckOptions:nothing,saveLocalState:async()=>{F31.changed();return true}});
 if(apple)global.AnkiNative={chooseFolder:nothing,listFiles:async()=>[name],file34:()=>link.file,link34:(p,key)=>({...link,key})};
 evalPart('window.F31=(()=>{','</script>');
 F31.boot();const msg=()=>els.status31.textContent;
 assert(await els.folder31.onclick(),msg());
 const d=Object.values(appState.decks)[0];
 assert.equal(d.cards.length,1);
 d.cards[0].back='new data';await saveLocalState();assert(await F31.home(),msg());assert.equal(link.dir.map.size,1,msg());
 assert.equal(await M.digest(base),await M.digest(await link.file.getFile()));
 assert(await els.merge31.onclick(),msg());assert.equal(link.dir.map.size,0,msg());
 assert.equal((await archive(await link.file.getFile(),name)).cards[0].back,'new data');
 console.log(apple?'Apple link mock':'Desktop link mock',msg());
}
async function main(){
 const base=await build({cards,seen:{},receipts:{}}),x=store(base),map=x.dir.map;
 const e=J.make(key,dev,{},J.diff(J.fingerprints(cards),[{...cards[0],front:'edit'}]));
 await J.publish(x.dir,e);
 assert.equal((await M.load(x,archive)).cards[0].front,'edit');
 assert.equal(await M.digest(base),await M.digest(await x.file.getFile()));
 const run=(y=x,b=build)=>M.update(y,archive,b,()=>{});
 const conflict=J.make(key,other,{},J.diff(J.fingerprints(cards),[{...cards[0],front:'concurrent'}]));
 await J.publish(x.dir,conflict);await assert.rejects(run(),/Conflicting/);assert.equal(map.size,2);map.delete(J.eventName(conflict));
 const y=store(base);await J.publish(y.dir,e);y.file.createWritable=async()=>{throw Error('disk full')};await assert.rejects(run(y),/disk full/);assert.equal(y.dir.map.size,1);
 const z=store(base);await J.publish(z.dir,e);z.file.replace=async()=>{};await assert.rejects(run(z),/readback/);assert.equal(z.dir.map.size,1);
 const late=J.make(key,other,{[dev]:1},J.diff(J.fingerprints(cards),[{...cards[0],back:'late'}]));
 const remove=x.dir.removeEntry;x.dir.removeEntry=async n=>{await J.publish(x.dir,late);await remove(n)};
 assert.equal((await run()).left,1);assert.equal((await M.load(x,archive)).cards[0].back,'late');
 x.dir.removeEntry=async()=>{throw Error('interrupted')};await assert.rejects(run(),/interrupted/);assert.equal(map.size,1);
 x.dir.removeEntry=remove;assert.equal((await run()).left,0);
 const latest=await archive(await x.file.getFile(),name);assert.deepEqual(latest.cards,[{id:'1',front:'edit',back:'late'}]);
 const offline=store(await x.file.getFile());await J.publish(offline.dir,e);await run(offline);assert.equal(offline.dir.map.size,0);
 const missing=store(base);await J.publish(missing.dir,late);await assert.rejects(run(missing),/Earlier/);
 console.log('PASS manual merge, conflicts, missing prerequisites, failed write/readback, late event, cleanup retry, duplicate');
 const legacy=store(await build({cards:[{...cards[0],front:'edit'}],seen:{[dev]:1},receipts:{}}));
 legacy.dir.map.set('manifest.json',JSON.stringify({key,format:e.format,version:1,kind:'ordinary',cards}));
 await J.publish(legacy.dir,e);await J.publish(legacy.dir,late);
 assert.equal((await run(legacy)).removed,2);
 assert.deepEqual([...legacy.dir.map.keys()],['manifest.json']);
 const missingBase=store(await build({cards:[{...cards[0],front:'edit'}],seen:{[dev]:1},receipts:{}}));
 await J.publish(missingBase.dir,e);assert.equal((await run(missingBase)).held,1);
 const tampered=store(await x.file.getFile());await J.publish(tampered.dir,{...e,createdAt:'different'});
 await assert.rejects(run(tampered),/previously merged/);assert.equal(tampered.dir.map.size,1);
 const two=store(base);await J.publish(two.dir,e);
 const add=J.make(key,other,{},J.diff(J.fingerprints(cards),[...cards,{id:'second',front:'Q',back:'A'}]));
 await J.publish(two.dir,add);
 const before=await M.load(two,archive);assert.equal(before.cards.length,2);assert.equal(before.cards[0].front,'edit');
 const peer={...two,base:null,last:null};await M.load(peer,archive);await run(two);
 const after=await M.load(peer,archive);assert.deepEqual(after.cards,before.cards);assert.equal(after.names.length,0);
 const delayed=J.make(key,other,{[other]:1},J.diff(J.fingerprints(cards),[{...cards[0],back:'offline edit'}]));await J.publish(two.dir,delayed);
 assert.equal((await M.load(peer,archive)).cards[0].back,'offline edit');
 console.log('PASS legacy replay, unverifiable retention, tampering, two writers, peer reload and delayed edit');
 await controller(base,false);await controller(base,true);
 if(process.argv.includes('--real'))for(const f of fs.readdirSync('upload').filter(n=>n.endsWith('.apkg'))){
 const t=store(new Blob([fs.readFileSync('upload/'+f)]));const a=await M.load(t,archive);
 const next=a.cards.slice();next[0]={...next[0],front:next[0].front+' TEST'};
 const change=J.make(t.key,dev,a.seen,J.diff(J.fingerprints(a.cards),next));
 await J.publish(t.dir,change);
 await run(t,r=>build(r,t.key));
 const reread=await archive(await t.file.getFile(),name);
 assert.deepEqual(reread.cards,next);assert.equal(t.dir.map.size,0);
 console.log('PASS',a.cards.length,'cards, change bytes',JSON.stringify(change).length,'apkg bytes',(await t.file.getFile()).size)
 }
}
main().catch(e=>{console.error(e.stack?.slice(-850));process.exitCode=1});
