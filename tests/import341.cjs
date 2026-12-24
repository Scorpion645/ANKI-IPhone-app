const fs=require('fs'),assert=require('node:assert/strict'),vm=require('node:vm'),{DatabaseSync}=require('node:sqlite'),os=require('os');
const html=fs.readFileSync(process.argv[2],'utf8');
global.window=global;global.JSZip=require('jszip');global.ankiIsStarDeck=()=>false;
global.initSqlJs=async()=>({Database:class{
 constructor(bytes){this.dir=fs.mkdtempSync(os.tmpdir()+'/anki-');this.path=this.dir+'/c';if(bytes)fs.writeFileSync(this.path,bytes);this.db=new DatabaseSync(this.path)}
 run(q,params=[]){this.db.prepare(q).run(...params)}
 exec(q){return [{values:this.db.prepare(q).all().map(row=>Object.values(row))}]}
 export(){return fs.readFileSync(this.path)}
 close(){this.db.close();fs.rmSync(this.dir,{recursive:true})}
}});
for(const m of html.matchAll(/<script([^>]*)>([\s\S]*?)<\/script>/g))if(!m[1].includes('application/json'))new vm.Script(m[2]);
const part=(a,b)=>{let i=html.indexOf(a);assert(i>=0);const j=html.indexOf(b,i);assert(j>i);vm.runInThisContext(html.slice(i,j))};
for(const name of ['ankisync-sync-merge-core','ankisync-compact-codec'])vm.runInThisContext(html.split('<script id="'+name+'">')[1].split('</script>')[0]);
part('const ANKI_STAR_DECK_ID =','function ankiStarSourceFor');
part('function ankiStarOriginName','function ankiStarredCopyForSource');
part('function ankiEnsureStarredDeck','function ankiBootstrapIndependentStarredDeck');
part('function ankiStarContentDigest','function ankiApplyPendingStarLinks');
part('function ankiLinkedStateSnapshot','const ANKI_SOURCE_FOLDER_KEY');
part('async function saveAllDecksToFile','function initSketchCanvas');
part('function ankiPortableIdentityFields','function toggleAppTheme');
const noop=()=>{},alerts=[],els={};let ok=true,save=true;
Object.assign(global,{document:{getElementById:id=>els[id]??={style:{},value:'__new__',classList:{add:noop,remove:noop}}},appState:{decks:{}},confirm:()=>ok,alert:m=>alerts.push(m),renderCategories:noop,renderDecks:noop,showToast:noop,switchTab:noop,saveLocalState:async()=>save,FileReader:class{async readAsDataURL(blob){this.onload({target:{result:'data:image/png;base64,'+Buffer.from(await blob.arrayBuffer()).toString('base64')}})}}});
(async()=>{
const id='anki_starred_cards_collection_v1',cards=[{id:'s1',title:'T',front:'question<img src="data:image/png;base64,aGVsbG8=">',back:'answer',starredSourceDeckName:'Echo',reviewData:{reviewCount:3,lastReviewedAt:1700000000000}},{id:'s2',front:'Q2',back:'A2',starredSourceDeckName:'Sleep'}];
ankiEnsureStarredDeck().cards=cards;
const name='Starred.apkg',out=await saveAllDecksToFile(id,{buildOnly:true,exportFilename:name});
const file=new File([out.blob],name);
const run=async()=>{alerts.length=0;await handleAnkiFileUpload({target:{files:[file]}})};
delete appState.decks[id];await run();
if(process.argv[3]==='before'){assert.match(alerts.join(' '),/recoveryArchive/);console.log('Reproduced V34 failure at',els.importPercent.innerText);return}
assert.deepEqual(alerts,[]);const d=appState.decks[id];assert.equal(d.cards.length,2);assert.deepEqual(d.cards[0].reviewData,cards[0].reviewData);assert.match(d.cards[0].front,/aGVsbG8=/);assert(d.cards.every(c=>c.starredIndependent));
d.cards[0].back='preserve';ok=false;await run();assert.equal(appState.decks[id].cards[0].back,'preserve');
ok=true;save=false;await run();assert.equal(appState.decks[id].cards[0].back,'preserve');assert.match(alerts[0],/Could not save/);
save=true;await run();assert.deepEqual(alerts,[]);assert.equal(appState.decks[id].cards[0].back,'answer');
console.log('PASS fresh Starred import, independent groups, media, review data, cancel, failed save rollback, replacement');
})().catch(e=>{console.error(e);process.exitCode=1});
