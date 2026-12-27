const fs=require('fs'),vm=require('vm'),crypto=require('crypto'),assert=require('assert');
const props=new Map(),folders=new Map();let seq=0,created=0,logs=[];
function folder(name){
 const id='id_'+(++seq),files=new Map(),children=new Map();
 const f={id,name,files,children,getId:()=>id,getFoldersByName:n=>({hasNext:()=>children.has(n),next:()=>children.get(n)}),
  createFolder:n=>{const c=folder(n);children.set(n,c);return c;},
  getFilesByName:n=>({hasNext:()=>files.has(n),next:()=>({setContent:content=>{files.get(n).content=content}})}),
  createFile:b=>{created++;files.set(b.name,{content:b.content,mime:b.mime});return {};}};
 folders.set(id,f);return f;
}
const ctx=vm.createContext({console:{log:s=>logs.push(s)},Utilities:{
 DigestAlgorithm:{SHA_256:'sha256'},Charset:{UTF_8:'utf8'},computeDigest:(algo,s)=>[...crypto.createHash(algo).update(s).digest()],getUuid:()=>crypto.randomUUID(),newBlob:(content,mime,name)=>({content,mime,name})},
 PropertiesService:{getScriptProperties:()=>({getProperty:k=>props.get(k)||null,setProperty:(k,v)=>props.set(k,v)})},
 DriveApp:{createFolder:folder,getFolderById:id=>folders.get(id)},
 LockService:{getScriptLock:()=>({tryLock:()=>true,releaseLock(){}})},
 ContentService:{MimeType:{JSON:'json'},createTextOutput:s=>({setMimeType(){return JSON.parse(s)}})}
});
vm.runInContext(fs.readFileSync(require('path').join(__dirname,'../drive/Code.gs'),'utf8'),ctx);
vm.runInContext('setup()',ctx);
const key=logs[0].match(/[a-f0-9]{64}$/)[0];
const call=o=>{ctx.request={postData:{contents:JSON.stringify(o)}};return vm.runInContext('doPost(request)',ctx)};
const device='a'.repeat(32);
assert(!call({v:1,key:'0'.repeat(64),device,op:'ping'}).ok);
assert(call({v:1,key,device,op:'ping'}).ok);
assert(!call({v:1,key,device:'../../invalid',op:'ping'}).ok);
const req={v:1,key,device,chunk:1,end:3,txt:'one',html:'<html>one</html>',jsonl:'KCA1'};
assert(call(req).ok);assert.equal(created,3);assert(call({...req,end:4,txt:'two'}).ok);assert.equal(created,3);
const root=folders.get(props.get('KCA_FOLDER')),sub=root.children.get('Android-'+device);
assert.equal(sub.files.get('Archiv-000001.txt').content,'two');
assert(call({...req,chunk:2,end:1001}).ok);assert.equal(created,6);
assert(!call({...req,chunk:2,end:4}).ok);
vm.runInContext('rotateToken()',ctx);assert(!call(req).ok);
assert.equal(vm.runInContext('doGet()',ctx).error,'POST required');
console.log('Cloud endpoint mock: auth, ping, scoped paths, same-chunk overwrite, separate chunks, token rotation and no unauthenticated read OK.');
