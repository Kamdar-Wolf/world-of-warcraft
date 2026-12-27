-- Standalone Lua 5.1 addon. No external API or graphics bridge.
local version = '0.3.0'
local function info(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('|cff82e49aKCT:|r '..msg) end
end
local function trim(s) return (s:gsub('^%s+',''):gsub('%s+$','')) end
local accents={['Á']='á',['Č']='č',['Ď']='ď',['É']='é',['Ě']='ě',['Í']='í',['Ň']='ň',['Ó']='ó',['Ř']='ř',['Š']='š',['Ť']='ť',['Ú']='ú',['Ů']='ů',['Ý']='ý',['Ž']='ž'}
local function lower(s) for a,b in pairs(accents) do s=s:gsub(a,b) end return s:lower() end
local function norm(s) return trim(lower(s):gsub('%s+',' '):gsub('[.!?]+$','')) end
local rows={
 {'hello','ahoj','hallo','cześć'},
 {'hi','ahoj','hallo','cześć'},
 {'good morning','dobré ráno','guten Morgen','dzień dobry'},
 {'good evening','dobrý večer','guten Abend','dobry wieczór'},
 {'thank you','děkuji','danke','dziękuję'},
 {'thanks','díky','danke','dzięki'},
 {'no problem','není zač','kein Problem','nie ma problemu'},
 {'sorry','promiň','Entschuldigung','przepraszam'},
 {'good luck','hodně štěstí','viel Glück','powodzenia'},
 {'well done','dobrá práce','gut gemacht','dobra robota'},
 {'yes','ano','ja','tak'}, {'no','ne','nein','nie'},
 {'wait a moment','počkej chvíli','warte kurz','poczekaj chwilę'},
 {'i am ready','jsem připravený','ich bin bereit','jestem gotowy'},
 {'i am on my way','jsem na cestě','ich bin unterwegs','jestem w drodze'},
 {'i need help','potřebuji pomoc','ich brauche Hilfe','potrzebuję pomocy'},
 {'can you help me','můžeš mi pomoct','kannst du mir helfen','czy możesz mi pomóc'},
 {'can someone help me with this quest','může mi někdo pomoct s tímto questem','kann mir jemand bei dieser Quest helfen','czy ktoś może mi pomóc z tym zadaniem'},
 {'can someone help me','může mi někdo pomoct','kann mir jemand helfen','czy ktoś może mi pomóc'},
 {'where are you','kde jsi','wo bist du','gdzie jesteś'},
 {'where can i buy bigger bags','kde můžu koupit větší batohy','wo kann ich größere Taschen kaufen','gdzie mogę kupić większe torby'},
 {'where is the flight master','kde je flight master','wo ist der Flugmeister','gdzie jest mistrz lotów'},
 {'please invite me','prosím pozvi mě','bitte lade mich ein','proszę zaproś mnie'},
 {'invite me','pozvi mě','lade mich ein','zaproś mnie'},
 {'looking for a group','hledám skupinu','suche eine Gruppe','szukam grupy'},
 {'looking for a group for the dungeon','hledám skupinu do dungeonu','suche eine Gruppe für den Dungeon','szukam grupy do lochu'},
 {'looking for a tank and a healer for the dungeon','hledáme tanka a healera do dungeonu','suchen einen Tank und Heiler für den Dungeon','szukamy tanka i healera do lochu'},
 {'i need a healer for the dungeon','potřebuji healera do dungeonu','ich brauche einen Heiler für den Dungeon','potrzebuję healera do lochu'},
 {'i need a tank for the dungeon','potřebuji tanka do dungeonu','ich brauche einen Tank für den Dungeon','potrzebuję tanka do lochu'},
 {'i can heal','můžu healovat','ich kann heilen','mogę leczyć'},
 {'i can tank','můžu tankovat','ich kann tanken','mogę tankować'},
 {'i am a druid','jsem druid','ich bin Druide','jestem druidem'},
 {'how much does it cost','kolik to stojí','wie viel kostet es','ile to kosztuje'},
 {'where can i find it','kde to najdu','wo kann ich es finden','gdzie to znajdę'},
 {'i do not understand','nerozumím','ich verstehe nicht','nie rozumiem'},
 {'i do not speak english well','neumím dobře anglicky','ich spreche nicht gut Englisch','nie mówię dobrze po angielsku'},
 {'please wait','prosím počkej','bitte warte','proszę poczekaj'},
 {'i have to go','musím jít','ich muss gehen','muszę iść'},
 {'see you later','uvidíme se později','bis später','do zobaczenia'},
 {'congratulations','gratuluji','Glückwunsch','gratulacje'},
 {'what level are you','jaký máš level','welches Level hast du','jaki masz poziom'},
 {'i have a question','mám otázku','ich habe eine Frage','mam pytanie'},
 {'please whisper me','napiš mi soukromou zprávu','bitte flüstere mich an','napisz do mnie prywatnie'},
 {'can i join','můžu se přidat','kann ich mitkommen','czy mogę dołączyć'},
 {'where do we go','kam jdeme','wohin gehen wir','dokąd idziemy'},
 {'i need to repair','potřebuji opravit výbavu','ich muss meine Ausrüstung reparieren','muszę naprawić ekwipunek'},
 {'i am new here','jsem tu nový','ich bin neu hier','jestem tu nowy'},
 {'one more player','ještě jeden hráč','noch ein Spieler','jeszcze jeden gracz'},
 {'i have no gold','nemám zlato','ich habe kein Gold','nie mam złota'},
 {'need more players','potřebujeme další hráče','brauchen mehr Spieler','potrzebujemy więcej graczy'},
 {'group is full','skupina je plná','Gruppe ist voll','grupa jest pełna'},
 {'resurrect me please','prosím o oživení','bitte belebe mich wieder','proszę wskrześ mnie'},
}
local langIndex={en=1,cs=2,de=3,pl=4}
local phrase={en={},cs={},de={},pl={}}
for _,r in ipairs(rows) do
 for lang,i in pairs(langIndex) do phrase[lang][norm(r[i])]=r end
end
local terms={
 ['lfm']='hledáme další hráče', ['lfg']='hledám skupinu', ['lft']='hledám tanka', ['lfh']='hledám healera', ['wts']='prodám', ['wtb']='koupím', ['wtt']='vyměním', ['pst']='napište soukromou zprávu', ['whisper me']='napište mi soukromě',
 ['need healer']='potřebujeme healera', ['need tank']='potřebujeme tanka', ['need dps']='potřebujeme DPS', ['need heal']='potřebujeme healera', ['looking for']='hledáme', ['need']='potřebujeme', ['last spot']='poslední místo', ['spots left']='volných míst', ['last']='poslední', ['spots']='místa', ['spot']='místo', ['healer']='healer', ['healers']='healeři', ['tank']='tank', ['tanks']='tanci', ['dps']='DPS', ['rdps']='DPS na dálku', ['mdps']='DPS na blízko',
 ['icc']='Icecrown Citadel', ['pos']='Pit of Saron', ['fos']='Forge of Souls', ['hor']='Halls of Reflection', ['toc']='Trial of the Crusader', ['togc']='Trial of the Grand Crusader', ['voa']='Vault of Archavon', ['os']='Obsidian Sanctum', ['eoe']='Eye of Eternity', ['naxx']='Naxxramas', ['ulduar']='Ulduar', ['rdf']='náhodný dungeon', ['rhc']='náhodný heroický dungeon', ['hc']='heroická obtížnost', ['nm']='normální obtížnost', ['normal']='normální', ['heroic']='heroický', ['gs']='gear score', ['25m']='25 hráčů', ['10m']='10 hráčů', ['raid']='raid', ['dungeon']='dungeon',
 ['rogue lockpicking service']='služba otevírání zámků roguem', ['lockpicking']='otevírání zámků', ['service']='služba', ['skill']='dovednost', ['bring your lockboxes']='přineste své zamčené truhly', ['fast service']='rychlá služba', ['buy']='kupte', ['get']='získejte', ['free']='zdarma', ['tips appreciated']='spropitné vítáno', ['per stack']='za stack', ['stack']='stack', ['each']='za kus', ['auction house']='aukce', ['cheap']='levně', ['price']='cena', ['gold']='zlato', ['crafting']='výroba', ['enchanting']='očarování', ['enchant']='očarování', ['alchemist']='alchymista', ['portal']='portál', ['summon']='přivolání',
 ['recruiting']='nabíráme', ['guild']='guilda', ['group']='skupina', ['invite']='pozvánka', ['ready']='připraven', ['brb']='hned jsem zpět', ['afk']='mimo klávesnici', ['gtg']='musím jít', ['ty']='děkuji', ['thx']='díky', ['np']='není zač', ['gz']='gratuluji', ['grats']='gratuluji', ['gl']='hodně štěstí', ['gg']='dobrá hra', ['omw']='jsem na cestě', ['sry']='promiň', ['help']='pomoc', ['quest']='quest', ['anyone']='někdo', ['where']='kde', ['when']='kdy', ['please']='prosím', ['join']='přidat se', ['lf']='hledám', ['res']='oživení', ['rez']='oživení', ['buff']='posílení', ['debuff']='negativní efekt', ['full']='plno', ['fresh']='nový', ['run']='běh', ['carry']='provedení', ['boost']='boost', ['lfw']='hledám práci', ['pug']='náhodná skupina', ['roll']='hod kostkou', ['reserved']='rezervováno', ['hr']='pevná rezervace', ['sr']='měkká rezervace', ['ms']='hlavní specializace', ['os roll']='vedlejší specializace', ['rep']='reputace', ['farm']='farmení', ['daily']='denní', ['weekly']='týdenní', ['bgs']='bojiště', ['arena']='aréna', ['pvp']='PvP', ['pve']='PvE', ['lf tank']='hledám tanka', ['lf healer']='hledám healera', ['lf dps']='hledám DPS', ['any tank']='nějaký tank', ['any healer']='nějaký healer', ['enchanter']='enchanter', ['jewelcrafter']='šperkař', ['blacksmith']='kovář', ['tailor']='krejčí', ['leatherworker']='koželuh', ['inscription']='runopisectví', ['engineering']='inženýrství', ['mining']='těžba', ['herbalism']='bylinkářství', ['skinning']='stahování kůží',
}
local keys={}
for k in pairs(terms) do keys[#keys+1]=k end
table.sort(keys,function(a,b) return #a>#b end)
local function partial(s)
 local out,matched,i={},0,1
 local lo=lower(s)
 while i<=#s do
  local a,b=s:find('|c%x%x%x%x%x%x%x%x|H.-|h.-|h|r',i)
  if a~=i then a,b=s:find('|H.-|h.-|h',i) end
  if a==i then out[#out+1]=s:sub(a,b); i=b+1
  else
   local hit=nil
   if i==1 or not lo:sub(i-1,i-1):match('[%w_]') then
    for _,k in ipairs(keys) do
     if lo:sub(i,i+#k-1)==k and not lo:sub(i+#k,i+#k):match('[%w_]') then hit=k; break end
    end
   end
   if hit then out[#out+1]=terms[hit]; if terms[hit]~=s:sub(i,i+#hit-1) then matched=matched+1 end; i=i+#hit
   else out[#out+1]=s:sub(i,i); i=i+1 end
  end
 end
 if matched>0 then return table.concat(out) end
end
local function incoming(s)
 local n=norm(s)
 -- For common fixed phrases, produce a full translation; otherwise mark as glossary.
 if phrase.cs[n] then return nil end
 for _,l in ipairs({'en','de','pl'}) do
  local r=phrase[l][n]; if r then return r[2],true end
 end
 local roles,rest=n:match('^need (healer) for (.+)$')
 if not roles then roles,rest=n:match('^need (tank) for (.+)$') end
 if roles then return 'Potřebujeme '..(roles=='healer' and 'healera' or 'tanka')..' do '..(partial(rest) or rest)..'.',false end
 local role,dung,diff=n:match('^(%a+) (%a+) (%a+)$')
 if (role=='tank' or role=='healer' or role=='dps') and (dung=='pos' or dung=='fos' or dung=='hor' or dung=='icc' or dung=='toc' or dung=='voa') and (diff=='hc' or diff=='nm') then
  return (role=='tank' and 'Tank' or role=='healer' and 'Healer' or 'DPS')..' do '..terms[dung]..', '..terms[diff]..'.',true
 end
 local p=partial(s); if p and p~=s then return p,false end
end
local function outgoing(s,lang)
 local r=phrase.cs[norm(s)]
 if r then local v=r[langIndex[lang]]; if s:match('%?$') then v=v..'?' end; return v end
end
-- Testable translation engine; separate from game initialization.
KCT335TranslateIncoming=incoming
KCT335TranslateOutgoing=outgoing
local function db()
 if type(KCT335DB)~='table' then KCT335DB={} end
 if not langIndex[KCT335DB.lang] or KCT335DB.lang=='cs' then KCT335DB.lang='en' end
 if KCT335DB.enabled==nil then KCT335DB.enabled=true end
 if KCT335DB.channel==nil then KCT335DB.channel='6' end
 return KCT335DB
end
local function filter(self,event,msg,author,language,channelName,target,flags,zoneID,channelID,baseName,...)
 local d=db(); if not d.enabled or type(msg)~='string' then return false end
 local ch=lower(tostring(baseName or '')..' '..tostring(channelName or ''))
 if d.channel~='all' and not ch:find('world',1,true) and tostring(channelID)~=d.channel then return false end
 local ok,t,full=pcall(incoming,msg)
 if not ok or not t then return false end
 -- One message with an embedded newline: original and translation stay together in the native frame.
 return false,msg..'\n|cff82e49a'..(full and 'CZ: ' or 'CZ [částečně]: ')..t..'|r',author,language,channelName,target,flags,zoneID,channelID,baseName,...
end
local installed=false
local function install()
 db()
 if not installed and type(ChatFrame_AddMessageEventFilter)=='function' then
  local ok,err=pcall(ChatFrame_AddMessageEventFilter,'CHAT_MSG_CHANNEL',filter)
  installed=ok
  if not ok then info('Chyba filtru: '..tostring(err)) end
 end
 return installed
end
local function compose(s,lang)
 local d=db(); local t=outgoing(s,lang)
 if not t then info('Tuto větu offline slovník nezná; nic nebylo odesláno. /kct phrases'); return end
 local channel=tonumber(d.channel)
 if not channel and type(GetChannelName)=='function' then channel=tonumber((GetChannelName('World'))) end
 if not channel or channel<1 then info('Nastav číslo World chatu: /kct channel 6'); return end
 if type(ChatFrame_OpenChat)~='function' then info('Chybí ChatFrame_OpenChat.'); return end
 local ok,err=pcall(ChatFrame_OpenChat,'/'..channel..' '..t)
 if not ok then info('Chyba vstupního pole: '..tostring(err)); return end
end
SLASH_KAMDARCT3351='/kct'
SlashCmdList.KAMDARCT335=function(arg)
 local d=db(); local cmd,rest=trim(arg or ''):match('^(%S*)%s*(.*)$'); cmd=lower(cmd or '')
 if cmd=='test' then
  local _,v=pcall(incoming,'need healer for ulduar 25 nm gs 4700')
  local ok=install(); info('0.3.0 | filtr: '..(ok and 'OK' or 'NEDOSTUPNÝ')..' | vstup: '..type(ChatFrame_OpenChat))
  if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('[Test] need healer for ulduar 25 nm gs 4700\n|cff82e49aCZ [částečně]: '..tostring(v)..'|r') end
 elseif cmd=='on' then d.enabled=true; info(install() and 'Zapnuto.' or 'Filtr nedostupný.')
 elseif cmd=='off' then d.enabled=false; info('Vypnuto.')
 elseif cmd=='channel' then if rest=='all' or rest:match('^%d+$') then d.channel=rest; info('Kanál: '..rest) else info('/kct channel 6 | /kct channel all') end
 elseif cmd=='lang' then if langIndex[rest] and rest~='cs' then d.lang=rest; info('Výstupní jazyk: '..rest) else info('/kct lang en | de | pl') end
 elseif cmd=='say' then compose(rest,d.lang)
 elseif cmd=='en' or cmd=='de' or cmd=='pl' then compose(rest,cmd)
 elseif cmd=='phrases' then for _,r in ipairs(rows) do info(r[2]..' -> '..r[langIndex[d.lang]]) end
 else info('/kct test | on | off | channel 6 | lang en/de/pl | say TEXT | phrases') end
end
local f=CreateFrame('Frame')
f:RegisterEvent('PLAYER_LOGIN')
f:SetScript('OnEvent',function()
 info('0.3.0 načten. '..(install() and 'Filtr aktivní.' or 'Filtr nedostupný.')..' /kct test')
end)
if type(IsLoggedIn)=='function' and IsLoggedIn() then install() end
