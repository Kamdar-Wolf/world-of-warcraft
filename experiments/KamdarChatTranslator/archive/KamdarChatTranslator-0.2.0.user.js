// ==UserScript==
// @name         Kamdar Chat Translator - LastHavens
// @namespace    Kamdar-Wolf
// @version      0.2.0
// @description  Kompaktni rucni prekladac pro LastHavens na Androidu
// @match        https://lasthavens.com/play*
// @match        https://*.lasthavens.com/play*
// @grant        GM_xmlhttpRequest
// @grant        GM_setClipboard
// @grant        GM_getValue
// @grant        GM_setValue
// @connect      api.mymemory.translated.net
// @run-at       document-idle
// ==/UserScript==
(() => {
  'use strict';
  if (document.getElementById('kct-compact')) return;
  const languages = {cs:'Čeština',en:'Angličtina',de:'Němčina',ru:'Ruština',pl:'Polština',sk:'Slovenština',uk:'Ukrajinština',fr:'Francouzština',es:'Španělština',it:'Italština',pt:'Portugalština',tr:'Turečtina',ro:'Rumunština',hu:'Maďarština'};
  const host = document.createElement('div');
  host.id = 'kct-compact';
  host.style.cssText = 'position:fixed;left:50%;bottom:8px;transform:translateX(-50%);z-index:2147483647;max-width:95vw;';
  document.body.append(host);
  const root = host.attachShadow({mode:'open'});
  root.innerHTML = `<style>
    *{box-sizing:border-box} :host{font:13px Arial,sans-serif;color:#eee}
    button,select,textarea{font:inherit;color:#eee;background:#222b32;border:1px solid #65717a;border-radius:5px;padding:7px;min-width:0}
    button{cursor:pointer} button:disabled{opacity:.5} #toggle{background:#15232bea;touch-action:none}
    #panel{width:min(330px,94vw);max-height:65dvh;overflow:auto;background:#111a21f5;border:1px solid #56616b;border-radius:8px;padding:9px;margin-bottom:5px;box-shadow:0 3px 14px #0008}
    [hidden]{display:none!important}.row{display:flex;align-items:center;gap:5px;margin:5px 0}.row select{flex:1;width:0}textarea{width:100%;height:65px;resize:vertical;font-size:16px} #out{color:#8de2a5;white-space:pre-wrap;overflow-wrap:anywhere;user-select:text;margin:6px 0}#status{font-size:11px;color:#b8c5ce;white-space:pre-wrap;overflow-wrap:anywhere} #orig{font-size:12px;color:#e4cfaf;white-space:pre-wrap;overflow-wrap:anywhere} #close{margin-left:auto} #toggle{display:block;margin:auto}
    </style><section id="panel" hidden translate="no">
    <div class="row"><b>Překladač</b><button id="close">×</button></div>
    <div class="row"><select id="mode"><option value="in">Příchozí zpráva</option><option value="out">Vlastní zpráva</option></select></div>
    <div class="row"><select id="src" aria-label="Zdrojový jazyk"></select><span>→</span><select id="dst" aria-label="Cílový jazyk"></select></div>
    <textarea id="text" placeholder="Vlož zprávu…" maxlength="500"></textarea>
    <div class="row"><button id="go">Přeložit</button><button id="copy" disabled>Kopírovat</button><button id="clear">Smazat</button></div>
    <div id="orig"></div><div id="out" lang="cs"></div><div id="status">MyMemory · 5 000 znaků/den zdarma. Text se posílá službě MyMemory.</div>
    </section><button id="toggle" translate="no" title="Přetažením přesuneš tlačítko">CZ ⇄</button>`;
  const $ = id => root.getElementById(id);
  for (const id of ['src','dst']) for (const [value,name] of Object.entries(languages)) {
    const o = document.createElement('option'); o.value=value;o.textContent=name;$(id).append(o);
  }
  let result='',busy=false;
  const cache = new Map();
  function invalidate(){result='';$('orig').textContent='';$('out').textContent='';$('copy').disabled=true;}
  function mode(){
    const incoming=$('mode').value==='in';
    $('src').value=incoming?GM_getValue('incoming','en'):'cs';
    $('dst').value=incoming?'cs':GM_getValue('outgoing','en');
    $('src').disabled=!incoming;$('dst').disabled=incoming;
    $('text').placeholder=incoming?'Vlož původní zprávu…':'Napiš českou zprávu…';invalidate();
  }
  $('mode').onchange=mode;mode();
  $('src').onchange=()=>{GM_setValue('incoming',$('src').value);invalidate();};
  $('dst').onchange=()=>{GM_setValue('outgoing',$('dst').value);invalidate();};
  $('text').oninput=invalidate;
  $('clear').onclick=()=>{$('text').value='';invalidate();};
  $('close').onclick=()=>{$('panel').hidden=true;};
  let drag=null,moved=false;
  $('toggle').addEventListener('pointerdown',e=>{const r=host.getBoundingClientRect();drag={x:e.clientX,y:e.clientY,l:r.left,t:r.top};moved=false;$('toggle').setPointerCapture(e.pointerId);});
  $('toggle').addEventListener('pointermove',e=>{if(!drag)return;const dx=e.clientX-drag.x,dy=e.clientY-drag.y;if(Math.abs(dx)+Math.abs(dy)<8&&!moved)return;moved=true;host.style.transform='none';host.style.bottom='auto';host.style.left=Math.max(0,Math.min(innerWidth-host.offsetWidth,drag.l+dx))+'px';host.style.top=Math.max(0,Math.min(innerHeight-host.offsetHeight,drag.t+dy))+'px';});
  $('toggle').addEventListener('pointerup',()=>{drag=null;});
  $('toggle').addEventListener('pointercancel',()=>{drag=null;});
  $('toggle').onclick=()=>{if(moved){moved=false;return;}$('panel').hidden=!$('panel').hidden;if(!$('panel').hidden){const r=host.getBoundingClientRect();if(r.right>innerWidth||r.bottom>innerHeight){host.style.cssText='position:fixed;left:50%;bottom:8px;transform:translateX(-50%);z-index:2147483647;max-width:95vw;';}}};
  for(const name of ['keydown','keyup','keypress','pointerdown','pointerup','click','touchstart','touchend','wheel']) root.addEventListener(name,e=>e.stopPropagation());
  function translate(text,src,dst){
    if(src===dst)return Promise.resolve(text);
    if(new TextEncoder().encode(text).length>500)return Promise.reject(Error('Zkrať zprávu na nejvýše 500 bajtů.'));
    const key=JSON.stringify([src,dst,text]);if(cache.has(key))return Promise.resolve(cache.get(key));
    const url='https://api.mymemory.translated.net/get?'+new URLSearchParams({q:text,langpair:src+'|'+dst,mt:'1'});
    return new Promise((resolve,reject)=>GM_xmlhttpRequest({method:'GET',url,anonymous:true,timeout:20000,onload:r=>{try{if(r.status!==200)throw Error('HTTP '+r.status);const data=JSON.parse(r.responseText);if(Number(data.responseStatus)!==200||!data.responseData?.translatedText)throw Error(data.responseDetails||'Služba překlad odmítla.');const raw=data.responseData.translatedText;const doc=new DOMParser().parseFromString(raw,'text/html');const value=doc.body.textContent||raw;cache.set(key,value);if(cache.size>200)cache.delete(cache.keys().next().value);resolve(value);}catch(e){reject(e);}},onerror:()=>reject(Error('Překladač není dostupný.')),ontimeout:()=>reject(Error('Vypršel čas překladu.'))}));
  }
  $('go').onclick=async()=>{
    const text=$('text').value.trim(),src=$('src').value,dst=$('dst').value;
    if(!text||busy)return;busy=true;invalidate();$('go').disabled=true;$('status').textContent='Překládám…';
    try{const value=await translate(text,src,dst);if(text!==$('text').value.trim()||src!==$('src').value||dst!==$('dst').value){$('status').textContent='Vstup změněn. Přelož znovu.';return;}result=value;$('orig').textContent=text;$('out').textContent='↳ '+value;$('copy').disabled=false;$('status').textContent=new TextEncoder().encode(value).length>255?'Pozor: překlad přesahuje 255 bajtů.':'Překlad hotov.';}
    catch(e){$('status').textContent='Chyba: '+e.message;}finally{busy=false;$('go').disabled=false;}
  };
  $('copy').onclick=()=>{if(!result)return;try{GM_setClipboard(result,'text');$('status').textContent='Zkopírováno. Vlož do chatu ručně.';}catch(e){$('status').textContent='Kopírování selhalo. Označ překlad ručně.';}};
  document.addEventListener('fullscreenchange',()=>{const f=document.fullscreenElement;if(f&&!['CANVAS','VIDEO'].includes(f.tagName))f.append(host);else if(!f)document.body.append(host);});
})();
