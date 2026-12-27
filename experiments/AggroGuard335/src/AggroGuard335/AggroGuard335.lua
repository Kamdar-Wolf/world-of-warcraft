-- AggroGuard335 3.1.0-experiment; pouze standardní 2D rozhraní.
local db, elapsed, revision = nil, 0, 0
local overlays, active = {}, {}
local count, red, unknown, drawn = 0,0,0,0
local config, refreshConfig, rulesWindow, refreshRules, openRules
local function call(fn,...) if type(fn)~='function' then return nil end local ok,a,b,c,d,e=pcall(fn,...); if ok then return a,b,c,d,e end end
local function say(t) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('|cffffb040AggroGuard:|r '..t) end end
local function flag(v) return v==true or v==1 end
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
local specs={
 {'meritko','Velikost (px na yard)',5,1,15,.5},
 {'perspektiva','Výška elipsy (%)',45,10,100,5},
 {'posun','Posun dolů (px)',45,-30,180,5},
 {'vodorovne','Vodorovný posun (px)',0,-100,100,5},
 {'vypln','Krytí výplně (%)',10,0,50,5},
 {'obrys','Krytí obrysu (%)',90,10,100,5},
 {'tloustka','Tloušťka obrysu (px)',3,1,8,1},
 {'rezerva','Rezerva (yardy)',0,0,15,1},
}
local bools={{'enabled','Zobrazovat elipsy',true},{'text','Zobrazovat čísla',false},{'stealth','Při Prowl ukázat běžný dosah fialově',false}}
local function defaultRadius(d) return clamp(20+d,5,45) end
local function bucket(d) return clamp(d,-15,25) end
local function diffLabel(d)
 if d==-15 then return '−15 a méně' end
 if d==25 then return '+25 a více' end
 return d>0 and ('+'..d) or tostring(d)
end
local function validNumber(v) return type(v)=='number' and v==v and v~=math.huge and v~=-math.huge end
local function npcKey(name) if type(name)=='string' and name~='' then return name:lower() end end
local function init()
 if type(AggroGuard335DB)~='table' then AggroGuard335DB={} end
 if type(AggroGuard335DB.rings3)~='table' then AggroGuard335DB.rings3={} end
 db=AggroGuard335DB.rings3
 for _,s in ipairs(specs) do local v=db[s[1]]; if type(v)~='number' or v~=v then v=s[3] end; db[s[1]]=clamp(v,s[4],s[5]) end
 for _,s in ipairs(bools) do if type(db[s[1]])~='boolean' then db[s[1]]=s[3] end end
 local old=db.rules; db.rules={}
 if type(old)=='table' then for k,v in pairs(old) do local d=tonumber(k); if validNumber(d) and d==math.floor(d) and d>=-15 and d<=25 and validNumber(v) then db.rules[d]=clamp(v,1,80) end end end
 old=db.npcCorrections; db.npcCorrections={}
 if type(old)=='table' then for k,v in pairs(old) do if type(k)=='string' and validNumber(v) then db.npcCorrections[k]=clamp(v,-30,30) end end end
end
local function hideAll() for _,o in pairs(overlays) do o:Hide() end end
local function legacyPlate(f)
 if not f or type(f.GetRegions)~='function' or type(f.GetChildren)~='function' then return nil end
 local regions={f:GetRegions()}; local recognized=false
 for _,r in ipairs(regions) do
  if r:GetObjectType()=='Texture' then
   local t=r:GetTexture(); if type(t)=='string' then t=t:lower():gsub('/','\\'); if t=='interface\\targetingframe\\ui-targetingframe-flash' or t=='interface\\tooltips\\nameplate-border' then recognized=true end end
  end
 end
 if not recognized then return nil end
 local bar
 for _,ch in ipairs({f:GetChildren()}) do if ch:GetObjectType()=='StatusBar' then bar=ch; break end end
 if not bar then return nil end
 -- Original 3.3.5a region order: flash, borders, icon, glow, name, level, skull...
 local l=regions[8]; local level
 if l and l:GetObjectType()=='FontString' and l:IsShown() then level=tonumber(l:GetText()) end
 if not level then
  local found=0
  for _,r in ipairs(regions) do if r:GetObjectType()=='FontString' and r:IsShown() then local n=tonumber(r:GetText()); if n and n>=1 and n<=100 and n==math.floor(n) then found=found+1; level=n end end end
  if found~=1 then level=nil end
 end
 local r,g,b=bar:GetStatusBarColor()
 local hostile=type(r)=='number' and type(g)=='number' and type(b)=='number' and r>=.7 and g<=.35 and b<=.35
 local name; local nr=regions[7]
 if nr and nr:GetObjectType()=='FontString' and nr:IsShown() then
  local t=nr:GetText(); if type(t)=='string' and t~='' and not tonumber(t) then name=t end
 end
 return bar,hostile,level,name
end
local function token(f)
 local u=f.namePlateUnitToken or f.unitToken
 if not u and f.UnitFrame then u=f.UnitFrame.unit end
 if type(u)=='string' and u:match('^nameplate%d+$') and flag(call(UnitExists,u)) then return u end
end

local function radius(p,m,name)
 if not validNumber(p) or not validNumber(m) or p<1 or m<1 then return nil end
 local d=bucket(math.floor(m-p)); local base=db.rules[d] or defaultRadius(d)
 local key=npcKey(name); local correction=key and db.npcCorrections[key] or 0
 return clamp(base+correction,1,110)
end
local function form()
 local i=call(GetShapeshiftForm); if i==0 then return 'základní' end
 local icon,name=call(GetShapeshiftFormInfo,i); local t=type(icon)=='string' and icon:lower() or ''
 if t:find('catform',1,true) or name=='Cat Form' then return 'kočka' end
 if t:find('bearform',1,true) or name=='Bear Form' or name=='Dire Bear Form' then return 'medvěd' end
 if t:find('wispsplode',1,true) or name=='Travel Form' then return 'cestovní' end
 if name=='Aquatic Form' then return 'vodní' end
 return name or 'neznámá'
end
-- Pouze zabudované bílé textury: bez externích grafických souborů.
local function texture(o,layer)
 local t=o:CreateTexture(nil,layer); t:SetTexture('Interface\\Buttons\\WHITE8X8'); return t
end
local function overlay(f)
 local o=overlays[f]; if o then return o end
 o=CreateFrame('Frame',nil,UIParent); o:EnableMouse(false); o:SetFrameStrata('LOW'); o:SetWidth(1); o:SetHeight(1)
 o.dots={}; o.fill={}; o.text=o:CreateFontString(nil,'OVERLAY','GameFontNormal'); o.text:SetPoint('BOTTOM',o,'CENTER',0,3)
 o:Hide(); overlays[f]=o; return o
end
local function rect(t,o,x,y,w,h,r,g,b,a)
 t:ClearAllPoints(); t:SetPoint('CENTER',o,'CENTER',x,y); t:SetWidth(math.max(1,w)); t:SetHeight(math.max(1,h)); t:SetVertexColor(r,g,b,a); t:Show()
end
local function paint(o,r,stealth)
 local key=revision..':'..r..':'..tostring(stealth)
 if o.key==key then return end; o.key=key
 local rx=(r+db.rezerva)*db.meritko; local ry=rx*db.perspektiva/100
 local cr,cg,cb=1,.12,.12; if stealth then cr,cg,cb=.65,.35,1 end
 -- Přerušovaný obrys vyjadřuje nejistotu; rozestup v UI pixelech.
 local n=clamp(math.ceil(2*math.pi*math.sqrt((rx*rx+ry*ry)/2)/7),24,160)
 for i=1,n do
  local a=(i-1)*2*math.pi/n; local t=o.dots[i] or texture(o,'ARTWORK'); o.dots[i]=t
  rect(t,o,rx*math.cos(a),ry*math.sin(a),db.tloustka,db.tloustka,cr,cg,cb,db.obrys/100)
 end
 for i=n+1,#o.dots do o.dots[i]:Hide() end
 local strips=db.vypln>0 and 24 or 0
 for i=1,strips do
  local y=2*ry*((i-.5)/strips-.5); local w=2*rx*math.sqrt(math.max(0,1-(y/ry)^2))
  local t=o.fill[i] or texture(o,'BACKGROUND'); o.fill[i]=t
  rect(t,o,0,y,w,2*ry/strips,cr,cg,cb,db.vypln/100)
 end
 for i=strips+1,#o.fill do o.fill[i]:Hide() end
 o.text:SetText((stealth and 'Běžný dosah ≈ ' or 'Odhad ≈ ')..r..' yd'..(db.rezerva>0 and (' + '..db.rezerva) or ''))
 if db.text then o.text:Show() else o.text:Hide() end
end
local function scan()
 if not db then return end
 active={}; count,red,unknown,drawn=0,0,0,0
 if not db.enabled or flag(call(UnitIsDeadOrGhost,'player')) then hideAll(); return end
 local p=call(UnitLevel,'player'); local stealth=flag(call(IsStealthed)); local seen={}
 local function process(f,modern)
  if not f or seen[f] or not f:IsVisible() then return end; seen[f]=true
  local bar,hostile,m,name=legacyPlate(f); local u=token(f)
  if modern and not bar then bar=f end
  if u then
   local reaction=call(UnitReaction,u,'player'); hostile=type(reaction)=='number' and reaction<4 and not flag(call(UnitIsPlayer,u)) and not flag(call(UnitIsDeadOrGhost,u)); m=call(UnitLevel,u); name=call(UnitName,u)
  end
  if not bar then return end; count=count+1
  if not hostile then return end; red=red+1
  local r=radius(p,m,name); if not r then unknown=unknown+1; return end
  if stealth and not db.stealth then return end
  local o=overlay(f)
  if o.bar~=bar or o.anchorRevision~=revision then o:ClearAllPoints(); o:SetPoint('CENTER',bar,'BOTTOM',db.vodorovne,-db.posun); o.bar=bar; o.anchorRevision=revision end
  paint(o,r,stealth); o:Show(); active[f]=true; drawn=drawn+1
 end
 if type(C_NamePlate)=='table' then local plates=call(C_NamePlate.GetNamePlates); if type(plates)=='table' then for _,f in pairs(plates) do process(f,true) end end end
 if WorldFrame and WorldFrame.GetChildren then for _,f in ipairs({WorldFrame:GetChildren()}) do process(f,false) end end
 for f,o in pairs(overlays) do if not active[f] then o:Hide() end end
end
local function changed() revision=revision+1; scan(); if refreshConfig then refreshConfig() end; if refreshRules then refreshRules() end end
local function diagnostic()
 scan(); say('Verze 3.1.0-experiment; jmenovky: '..count..'; červené: '..red..'; bez úrovně: '..unknown..'; elipsy: '..drawn)
 say('Forma: '..form()..'; skrytí: '..(flag(call(IsStealthed)) and 'ano' or 'ne'))
 say('Elipsy jsou 2D odhad, ne skutečná hranice útoku.')
end
local function reset() for _,s in ipairs(specs) do db[s[1]]=s[3] end; for _,s in ipairs(bools) do db[s[1]]=s[3] end; db.rules={}; db.npcCorrections={}; changed() end
local function setRule(d,v)
 if not validNumber(d) or d~=math.floor(d) or d < -15 or d > 25 then return false end
 if v=='vychozi' then db.rules[d]=nil; return true end
 local n=tonumber(v); if not validNumber(n) or n<1 or n>80 then return false end
 db.rules[d]=n; return true
end
local function targetNPC()
 if not flag(call(UnitExists,'target')) or flag(call(UnitIsPlayer,'target')) then return nil end
 local reaction=call(UnitReaction,'target','player')
 if type(reaction)~='number' or reaction>=4 then return nil end
 local name=call(UnitName,'target'); return npcKey(name),name
end
local function setNPC(v)
 local key,name=targetNPC(); if not key then say('Nejprve označ nepřátelské NPC.'); return false end
 if v=='vychozi' then db.npcCorrections[key]=nil
 else local n=tonumber(v); if not validNumber(n) or n < -30 or n > 30 then say('Korekce musí být −30 až +30 yd.'); return false end; db.npcCorrections[key]=n end
 say(name..': korekce '..(db.npcCorrections[key] or 0)..' yd.'); return true
end
openRules=function()
 if rulesWindow then rulesWindow:Show(); refreshRules(); return end
 local w=CreateFrame('Frame','AggroGuard335Rules31',UIParent); rulesWindow=w
 w:SetWidth(480); w:SetHeight(465); w:SetPoint('CENTER',UIParent,'CENTER',35,0); w:SetFrameStrata('DIALOG'); w:EnableMouse(true); w:SetMovable(true); w:SetClampedToScreen(true)
 w:SetBackdrop({bgFile='Interface\\Tooltips\\UI-Tooltip-Background',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12,insets={left=3,right=3,top=3,bottom=3}}); w:SetBackdropColor(.05,.05,.06,.98)
 w:RegisterForDrag('LeftButton'); w:SetScript('OnDragStart',function(self) self:StartMoving() end); w:SetScript('OnDragStop',function(self) self:StopMovingOrSizing() end)
 local function label(text,x,y,font)
  local l=w:CreateFontString(nil,'OVERLAY',font or 'GameFontNormal'); l:SetPoint('TOPLEFT',w,'TOPLEFT',x,y); l:SetText(text); return l
 end
 local function button(text,x,y,width,fn)
  local b=CreateFrame('Button',nil,w,'UIPanelButtonTemplate'); b:SetWidth(width); b:SetHeight(22); b:SetPoint('TOPLEFT',w,'TOPLEFT',x,y); b:SetText(text); b:SetScript('OnClick',fn); return b
 end
 label('AggroGuard335 – pravidla poloměru',15,-15,'GameFontNormalLarge')
 label('Rozdíl = úroveň NPC minus tvoje úroveň.',15,-41,'GameFontHighlightSmall')
 local page=1; local rows={}; local pages=5; local pageLabel=label('',205,-65)
 button('Předchozí',15,-60,125,function() page=math.max(1,page-1); refreshRules() end)
 button('Další',340,-60,125,function() page=math.min(pages,page+1); refreshRules() end)
 label('Rozdíl',15,-95); label('Výchozí',130,-95); label('Vlastní (yd)',220,-95)
 for i=1,9 do
  local index=i; local y=-115-(i-1)*25
  local row={}; rows[i]=row
  row.name=label('',15,y-4); row.base=label('',130,y-4); row.value=label('',235,y-4,'GameFontHighlight')
  local function adjust(n) if row.d then setRule(row.d,clamp((db.rules[row.d] or defaultRadius(row.d))+n,1,80)); changed() end end
  row.minus=button('-',194,y,35,function() adjust(-.5) end)
  row.plus=button('+',310,y,35,function() adjust(.5) end)
  row.reset=button('Výchozí',355,y,110,function() if row.d then setRule(row.d,'vychozi'); changed() end end)
 end
 local npcLabel=label('',15,-350,'GameFontHighlightSmall')
 button('NPC −1 yd',15,-375,100,function() local k=targetNPC(); if k then setNPC(clamp((db.npcCorrections[k] or 0)-1,-30,30)); changed() else say('Označ nepřátelské NPC.') end end)
 button('NPC +1 yd',125,-375,100,function() local k=targetNPC(); if k then setNPC(clamp((db.npcCorrections[k] or 0)+1,-30,30)); changed() else say('Označ nepřátelské NPC.') end end)
 button('NPC výchozí',235,-375,125,function() if setNPC('vychozi') then changed() end end)
 label('Korekce platí pro stejný název NPC; elipsa je pouze 2D odhad.',15,-405,'GameFontHighlightSmall')
 button('Zavřít',340,-430,125,function() w:Hide() end)
 refreshRules=function()
  pageLabel:SetText('Strana '..page..' / '..pages)
  for i,row in ipairs(rows) do
   local d=-15+(page-1)*9+i-1; local visible=d<=25; row.d=visible and d or nil
   for _,obj in ipairs({row.name,row.base,row.value,row.minus,row.plus,row.reset}) do if visible then obj:Show() else obj:Hide() end end
   if visible then row.name:SetText(diffLabel(d)); row.base:SetText(tostring(defaultRadius(d))); row.value:SetText(tostring(db.rules[d] or defaultRadius(d))..(db.rules[d] and '*' or '')) end
  end
  local key,name=targetNPC(); npcLabel:SetText(key and (name..' | korekce '..(db.npcCorrections[key] or 0)..' yd') or 'Korekce NPC: označ nepřátelské NPC.')
 end
 refreshRules(); w:Show()
end
local function openConfig()
 if config then config:Show(); refreshConfig(); return end
 config=CreateFrame('Frame','AggroGuard335Config3',UIParent); config:SetWidth(390); config:SetHeight(452); config:SetPoint('CENTER'); config:SetFrameStrata('DIALOG'); config:EnableMouse(true); config:SetMovable(true); config:SetClampedToScreen(true)
 config:SetBackdrop({bgFile='Interface\\Tooltips\\UI-Tooltip-Background',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12,insets={left=3,right=3,top=3,bottom=3}}); config:SetBackdropColor(.05,.05,.06,.98)
 config:RegisterForDrag('LeftButton'); config:SetScript('OnDragStart',function(self) self:StartMoving() end); config:SetScript('OnDragStop',function(self) self:StopMovingOrSizing() end)
 local function label(text,x,y,font)
  local l=config:CreateFontString(nil,'OVERLAY',font or 'GameFontNormal'); l:SetPoint('TOPLEFT',config,'TOPLEFT',x,y); l:SetText(text); return l
 end
 local function button(text,x,y,w,fn)
  local b=CreateFrame('Button',nil,config,'UIPanelButtonTemplate'); b:SetWidth(w); b:SetHeight(22); b:SetPoint('TOPLEFT',config,'TOPLEFT',x,y); b:SetText(text); b:SetScript('OnClick',fn); return b
 end
 label('AggroGuard335 – kalibrace 3.1',15,-15,'GameFontNormalLarge')
 label('Orientační 2D elipsy, nikoli hranice útoku.',15,-41,'GameFontHighlightSmall')
 local values={}; local switches={}
 for i,s in ipairs(specs) do
  local item=s; local y=-64-(i-1)*29; label(item[2],15,y-4)
  local v=label('',250,y-4,'GameFontHighlight'); values[item[1]]=v
  button('−',209,y,35,function() db[item[1]]=clamp(db[item[1]]-item[6],item[4],item[5]); changed() end)
  button('+',330,y,35,function() db[item[1]]=clamp(db[item[1]]+item[6],item[4],item[5]); changed() end)
 end
 for i,s in ipairs(bools) do local item=s; local y=-300-(i-1)*23
  local b=CreateFrame('CheckButton',nil,config,'UICheckButtonTemplate'); b:SetWidth(21); b:SetHeight(21); b:SetPoint('TOPLEFT',config,'TOPLEFT',12,y); switches[item[1]]=b
  label(item[2],36,y-4,'GameFontHighlightSmall'); b:SetScript('OnClick',function(self) db[item[1]]=flag(self:GetChecked()); changed() end)
 end
 button('Pravidla poloměru',15,-380,180,openRules); button('Výchozí',15,-410,95,reset); button('Diagnostika',120,-410,115,diagnostic); button('Zavřít',260,-410,105,function() config:Hide() end)
 refreshConfig=function() for k,v in pairs(values) do v:SetText(tostring(db[k])) end; for k,b in pairs(switches) do b:SetChecked(db[k]) end end
 refreshConfig(); config:Show()
end
local driver=CreateFrame('Frame'); driver:RegisterEvent('PLAYER_LOGIN'); driver:RegisterEvent('PLAYER_ENTERING_WORLD'); driver:RegisterEvent('PLAYER_TARGET_CHANGED')
driver:SetScript('OnEvent',function() if not db then init(); say('3.1.0-experiment načten. /ag nastaveni') end; scan(); if refreshRules and rulesWindow:IsShown() then refreshRules() end end)
driver:SetScript('OnUpdate',function(_,dt) if not db or not db.enabled then return end; elapsed=elapsed+dt; if elapsed>=.15 then elapsed=0; scan() end end)
SLASH_AGGROGUARD3351='/ag'; SLASH_AGGROGUARD3352='/aggroguard'
SlashCmdList.AGGROGUARD335=function(msg)
 if not db then return end
 local cmd,arg=(msg or ''):lower():match('^%s*(%S*)%s*(.-)%s*$'); local n=tonumber(arg)
 if cmd=='nastaveni' or cmd=='config' then openConfig(); return
 elseif cmd=='pravidla' then openRules(); return
 elseif cmd=='pravidlo' then
  local d,v=arg:match('^(%S+)%s+(%S+)$'); if d and setRule(tonumber(d),v) then changed(); say('Pravidlo uloženo.') else say('/ag pravidlo -3 19 | /ag pravidlo -3 vychozi (rozdíl −15 až +25; poloměr 1–80 yd)') end; return
 elseif cmd=='rozsah' then
  local a,b,v=arg:match('^(%S+)%s+(%S+)%s+(%S+)$'); a=tonumber(a); b=tonumber(b); local n=tonumber(v)
  if validNumber(a) and validNumber(b) and a==math.floor(a) and b==math.floor(b) and a>=-15 and b<=25 and a<=b and (v=='vychozi' or (validNumber(n) and n>=1 and n<=80)) then for d=a,b do setRule(d,v) end; changed(); say('Rozsah pravidel uložen.') else say('/ag rozsah -5 -1 18 | /ag rozsah -5 -1 vychozi') end; return
 elseif cmd=='npc' then if setNPC(arg) then changed() end; return
 elseif cmd=='pravidlareset' then db.rules={}; changed(); say('Všechna pravidla úrovní obnovena.'); return
 elseif cmd=='npcreset' then db.npcCorrections={}; changed(); say('Všechny korekce NPC odstraněny.'); return
 elseif cmd=='diagnostika' or cmd=='status' then diagnostic(); return
 elseif cmd=='zap' then db.enabled=true
 elseif cmd=='vyp' then db.enabled=false
 elseif cmd=='text' then db.text=not db.text
 elseif cmd=='prowl' then db.stealth=not db.stealth
 elseif cmd=='reset' then reset(); return
 else
  local found=false; for _,s in ipairs(specs) do if cmd==s[1] and n and n==n then db[cmd]=clamp(n,s[4],s[5]); found=true; break end end
  if not found then say('/ag nastaveni | pravidla | diagnostika | zap | vyp | text | prowl | reset'); say('/ag pravidlo -3 19 | rozsah -5 -1 18 | npc 3 | pravidlareset | npcreset'); say('/ag meritko 5 | perspektiva 45 | posun 45 | vodorovne 0 | vypln 10 | obrys 90 | tloustka 3 | rezerva 0'); return end
 end
 changed()
end
