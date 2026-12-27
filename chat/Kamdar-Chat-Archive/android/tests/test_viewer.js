const fs=require('fs');const vm=require('vm');
const html=fs.readFileSync(require('path').join(__dirname,'../app/src/main/assets/viewer.html'),'utf8');
const src=html.match(/<script>([\s\S]*?)<\/script>/)[1];
class E{
 constructor(tag){this.tagName=tag;this.children=[];this.style={setProperty(){}};this.dataset={};this.value='';this.checked=false;this.scrollTop=0;this.scrollLeft=0;this.scrollHeight=500;this.textContent='';this.className='';this.parentElement=null;this.classList={toggle:(c,on)=>{let a=this.className.split(/\s+/).filter(Boolean).filter(x=>x!==c);if(on)a.push(c);this.className=a.join(' ');}}}
 append(...xs){for(const x of xs){x.parentElement=this;this.children.push(x)}}
 replaceChildren(...xs){this.children=[];this.append(...xs)}
 setAttribute(name,val){this[name]=val}
 addEventListener(name,fn){this['on'+name]=fn}
 get options(){return this.children}
 querySelectorAll(sel){const cls=sel.slice(1);return this.children.flatMap(x=>[...(x.className.split(' ').includes(cls)?[x]:[]),...x.querySelectorAll(sel)])}
 contains(target){return target===this||this.children.some(e=>e.contains(target))}
}
const map={};for(const m of html.matchAll(/<([a-z0-9]+)[^>]*\bid="([^"]+)"/g))map[m[2]]=new E(m[1]);
const rows=[];for(let i=0;i<220;i++)rows.push({id:'g'+i,seq:i+1,time:'2026-12-27 00:01:00',category:'GUILD',channel:'Guild',author:'A',message:'text G '+i,color:'#40ff40',level:'52'});
for(let i=0;i<230;i++)rows.push({id:'p'+i,seq:221+i,time:'2026-12-27 00:02:00',category:'PARTY',channel:'Party',author:'B',message:'text P '+i,color:'#aaaaff'});
rows.push({id:'w',seq:451,time:'2026-12-27 00:03:00',category:'CHANNEL',channel:'world',author:'C',message:'world message',color:'#ffc0c0'});
map.data.textContent=JSON.stringify(rows);
const pager=new E('div');pager.append(map.prev,map.page,map.next);
const store={};
const doc={getElementById:id=>{if(!map[id])throw Error('Missing id '+id);return map[id]},createElement:t=>new E(t),body:new E('body'),documentElement:new E('html'),addEventListener(){}};
function Option(t,v){const e=new E('option');e.textContent=t;e.value=v;return e}
const ctx=vm.createContext({document:doc,console,Option,location:{protocol:'file:',hostname:'',href:'file:///demo.html'},localStorage:{getItem:k=>store[k]||null,setItem:(k,v)=>store[k]=v},navigator:{},URL,URLSearchParams,Blob,setTimeout,clearTimeout});
vm.runInContext(src,ctx);
function check(expr){if(!vm.runInContext(expr,ctx))throw Error('Failed '+expr)}
check('filtered.length===451');
vm.runInContext('toggleChannel("Guild");toggleChannel("Party")',ctx);check('chosenChannels.size===2 && filtered.length===450 && filtered.every(r=>r.channel!=="world")');
vm.runInContext('setMode("split")',ctx);check('mode==="split" && $("rows").children.length===2 && $("range").textContent==="2 panelů"');
check('$("rows").querySelectorAll(".channel-scroll").length===2');
check('channelPages.get("Guild")===1 && channelPages.get("Party")===1');
vm.runInContext('$("rows").children[0].children[2].children[0].onclick()',ctx);check('channelPages.get("Guild")===0 && channelPages.get("Party")===1 && !$("follow").checked');
vm.runInContext('$("search").value="text P 1";update(true)',ctx);check('filtered.every(r=>r.channel==="Party") && $("rows").children.length===2');
vm.runInContext('$("clear").onclick(); setMode("mix")',ctx);check('filtered.length===451 && chosenChannels.size===0 && mode==="mix"');
vm.runInContext('toggleChannel("Guild");toggleChannel("world");setMode("split")',ctx);check('JSON.parse(localStorage.getItem("kca-view-v2")).channels.join(",")==="Guild,world"');
console.log("Multi-channel viewer state, selection, split panes, independent pagination, persistence, filtering and reset OK");
vm.runInContext('setAllChannels();setMode("mix");toggleChannel("Guild");toggleChannel("Party");$("groupName").value="Moje";$("groupSave").onclick()',ctx);
check('groups.length===1 && groups[0].channels.length===2 && JSON.parse(localStorage.getItem("kca-groups-v1"))[0].name==="Moje"');
vm.runInContext('setAllChannels();$("groupSelect").value="Moje";$("groupLoad").onclick()',ctx);
check('chosenChannels.size===2 && filtered.length===450');
vm.runInContext('toggleBookmark("g0");$("bookmarksOnly").onclick()',ctx);
check('filtered.length===1 && filtered[0].id==="g0" && JSON.parse(localStorage.getItem("kca-bookmarks-v1"))[0]==="g0"');
check('$("rows").children[0].className.includes("bookmarked")');
check('armoryURL("Kamdar")==="https://lasthavens.com/armory/character?name=Kamdar"');
check('message(rows[0]).children[2].children.some(x=>x.href==="https://lasthavens.com/armory/character?name=A")');
check('!isPlayer({category:"SYSTEM",author:"KCA"})');
vm.runInContext('$("keywords").value="text G";$("keywords").oninput();$("highlightKeywords").checked=true;$("highlightKeywords").onchange()',ctx);
check('keywordMatch(rows[0]) && $("rows").querySelectorAll(".keyword").length===1');
vm.runInContext('$("tabStats").onclick();$("statsFiltered").checked=true;drawStats()',ctx);
check('$("statsGrid").children.length===5 && $("statsSummary").textContent.startsWith("1 zpráv")');
vm.runInContext('$("bookmarksOnly").onclick();$("groupSelect").value="Moje";$("groupDelete").onclick()',ctx);
check('groups.length===0 && JSON.parse(localStorage.getItem("kca-groups-v1")).length===0');
console.log("Armory, named groups, bookmarks, keyword highlighting, stats OK");
vm.runInContext('$("tabStyle").onclick()',ctx);
check('activeTab==="style" && $("chatPane").hidden && !$("style").hidden && $("stats").hidden');
vm.runInContext('$("tabImport").onclick()',ctx);check('activeTab==="import" && !$("import").hidden && $("style").hidden');
vm.runInContext('$("focus").onclick()',ctx);check('chatOnly && activeTab==="chat" && document.body.className.includes("chat-only") && $("import").hidden');
vm.runInContext('$("onlyExit").onclick()',ctx);check('!chatOnly && !document.body.className.includes("chat-only")');
check('importPayload("<html><script id=\\"data\\">"+JSON.stringify(rows.slice(0,2))+"</script></html>").split("\\n").length===3');
console.log("Tabs, chat-only exit, HTML history parser OK");
