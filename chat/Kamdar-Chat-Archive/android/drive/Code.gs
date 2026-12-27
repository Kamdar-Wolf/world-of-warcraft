/*
 * Kamdar Chat Archive Android – private Drive write-only endpoint.
 * Deploy as owner, Anyone; token in HTTPS POST body (never URL).
 * No chat or folder data is returned by unauthenticated requests.
 */
const CHUNK=1000;
function digest(s) {
  return Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256,s,Utilities.Charset.UTF_8)
    .map(b=>('0'+((b+256)%256).toString(16)).slice(-2)).join('');
}
function same(a,b){
  if(typeof a!=='string'||typeof b!=='string'||a.length!==b.length)return false;
  let v=0;for(let i=0;i<a.length;i++)v|=a.charCodeAt(i)^b.charCodeAt(i);return v===0;
}
function setup(){
  const p=PropertiesService.getScriptProperties();
  if(!p.getProperty('KCA_FOLDER'))p.setProperty('KCA_FOLDER',DriveApp.createFolder('Kamdar Chat Archive').getId());
  if(p.getProperty('KCA_HASH')){
    console.log('Složka už existuje. Pokud neznáš klíč, spusť rotateToken a nastav nový klíč v telefonu.');
    return;
  }
  rotateToken();
}
function rotateToken(){
  const p=PropertiesService.getScriptProperties();
  if(!p.getProperty('KCA_FOLDER'))throw new Error('Nejdříve spusť setup.');
  const key=(Utilities.getUuid()+Utilities.getUuid()).replace(/-/g,'');
  p.setProperty('KCA_HASH',digest(key));
  console.log('TAJNÝ KLÍČ KCA – vlož jen do aplikace Android: '+key);
}
function result(obj){return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(ContentService.MimeType.JSON);}
function doGet(){return result({ok:false,error:'POST required'});}
function getFolder(parent,name){
  const found=parent.getFoldersByName(name);return found.hasNext()?found.next():parent.createFolder(name);
}
function upsert(folder,name,content,mime){
  const it=folder.getFilesByName(name);
  if(it.hasNext())it.next().setContent(content);
  else folder.createFile(Utilities.newBlob(content,mime,name));
}
function doPost(e){
  try{
    if(!e||!e.postData||e.postData.contents.length>12000000)return result({ok:false,error:'size'});
    const request=JSON.parse(e.postData.contents),p=PropertiesService.getScriptProperties();
    const hash=p.getProperty('KCA_HASH');
    if(!hash||typeof request.key!=='string'||!/^([a-fA-F0-9]{64})$/.test(request.key)||!same(hash,digest(request.key)))return result({ok:false,error:'auth'});
    if(request.v!==1||!(/^[a-f0-9]{32}$/).test(request.device))return result({ok:false,error:'format'});
    if(request.op==='ping')return result({ok:true});
    if(!Number.isSafeInteger(request.chunk)||request.chunk<1||request.chunk>1000000||!Number.isSafeInteger(request.end)||request.end<((request.chunk-1)*CHUNK+1)||request.end>request.chunk*CHUNK)return result({ok:false,error:'format'});
    if(!['txt','html','jsonl'].every(k=>typeof request[k]==='string'&&request[k].length<8000000))return result({ok:false,error:'size'});
    const lock=LockService.getScriptLock();
    if(!lock.tryLock(20000))return result({ok:false,error:'busy'});
    try {
      const root=DriveApp.getFolderById(p.getProperty('KCA_FOLDER'));
      const folder=getFolder(root,'Android-'+request.device);
      const base='Archiv-'+String(request.chunk).padStart(6,'0');
      // Fixed file names and directory; no arbitrary user-supplied Drive path.
      // Idempotent retries replace the same segment.
      upsert(folder,base+'.txt',request.txt,'text/plain');
      upsert(folder,base+'.html',request.html,'text/html');
      upsert(folder,base+'.jsonl',request.jsonl,'application/x-ndjson');
      return result({ok:true,end:request.end,folder:'https://drive.google.com/drive/folders/'+folder.getId()});
    } finally {lock.releaseLock();}
  }catch(err){
    // Never log tokens or messages. Keep the error response generic.
    return result({ok:false,error:'write'});
  }
}
