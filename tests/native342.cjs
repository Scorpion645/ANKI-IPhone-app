const fs=require('fs'),assert=require('node:assert/strict');
const html=fs.readFileSync(process.argv[2],'utf8');
const code=html.split('<script id="ankisync-ios-native-file-bridge">')[1].split('</script>')[0];
let bytes='33',reads=0;
global.window=global;
window.webkit={messageHandlers:{AnkiNativeBridge:{postMessage({id,action}){
 const send=o=>queueMicrotask(()=>AnkiNative.__deliver({id,...o}));
 if(action==='stat34')return send({kind:'result',ok:true,data:'2-100'});
 assert.equal(action,'readFile');reads++;
 send({kind:'start',name:'test.apkg',size:2});
 send({kind:'chunk',data:btoa(bytes)});send({kind:'complete'});
}}}};
Function(code)();
(async()=>{
 let file=AnkiNative.file34('test.apkg');
 assert.equal(await (await file.getFile()).text(),'33');
 bytes='34';
 assert.equal(await (await file.getFile()).text(),'33');
 assert.equal(await (await file.getFile(true)).text(),'34');
 assert.equal(reads,2);console.log('PASS simulated iOS bridge bypassed unchanged metadata and re-read local file');
})().catch(e=>{console.error(e);process.exitCode=1});
