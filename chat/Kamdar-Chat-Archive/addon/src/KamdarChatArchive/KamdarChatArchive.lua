-- Kamdar Chat Archive 1.3.0 / WoW 3.3.5a
local f = CreateFrame("Frame")
local db, win, textBox, pager, pos
local started=false
local PAGE, LIMIT = 150, 20000
local types = {
    SAY="Say", EMOTE="Emote", TEXT_EMOTE="Text Emote", YELL="Yell",
    GUILD="Guild", OFFICER="Officer", GUILD_ACHIEVEMENT="Guild achievement",
    ACHIEVEMENT="Achievement", WHISPER="Whisper", WHISPER_INFORM="Whisper (sent)",
    PARTY="Party", PARTY_LEADER="Party leader", RAID="Raid", RAID_LEADER="Raid leader",
    RAID_WARNING="Raid warning", BATTLEGROUND="Battleground", BATTLEGROUND_LEADER="Battleground leader",
    CHANNEL="Global channels", SYSTEM="System", SKILL="Skill-ups", LOOT="Item loot", MONEY="Money loot",
    COMBAT_XP_GAIN="Experience", COMBAT_HONOR_GAIN="Honor", COMBAT_FACTION_CHANGE="Reputation",
    MONSTER_SAY="Creature say", MONSTER_EMOTE="Creature emote", MONSTER_YELL="Creature yell",
    MONSTER_WHISPER="Creature whisper", MONSTER_PARTY="Creature party",
    RAID_BOSS_EMOTE="Boss emote", RAID_BOSS_WHISPER="Boss whisper",
    BG_SYSTEM_HORDE="PvP Horde", BG_SYSTEM_ALLIANCE="PvP Alliance", BG_SYSTEM_NEUTRAL="PvP neutral",
    BN_WHISPER="Real ID whisper", BN_WHISPER_INFORM="Real ID whisper (sent)",
    BN_CONVERSATION="Real ID conversation", BN_INLINE_TOAST_ALERT="Battle.net alerts",
    CHANNEL_NOTICE="Channel notice", CHANNEL_NOTICE_USER="Channel user notice",
    TRADESKILLS="Tradeskills", OPENING="Opening", PET_INFO="Pet info", COMBAT_MISC_INFO="Misc info",
    IGNORED="Ignored", AFK="AFK", DND="DND", TARGETICONS="Target icons",
}
local defaults = {SAY=true,EMOTE=true,TEXT_EMOTE=true,YELL=true,GUILD=true,OFFICER=true,
    GUILD_ACHIEVEMENT=true,ACHIEVEMENT=true,PARTY=true,PARTY_LEADER=true,RAID=true,RAID_LEADER=true,
    RAID_WARNING=true,BATTLEGROUND=true,BATTLEGROUND_LEADER=true,CHANNEL=true,SYSTEM=true,SKILL=true,
    MONSTER_WHISPER=true,BG_SYSTEM_HORDE=true,BG_SYSTEM_ALLIANCE=true,BG_SYSTEM_NEUTRAL=true}
local function note(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff70d9bf[KCA]|r "..msg)
end
local function hex(r,g,b)
    if type(r)~="number" or type(g)~="number" or type(b)~="number" then return "" end
    return string.format("#%02x%02x%02x",math.floor(math.max(0,math.min(1,r))*255+.5),math.floor(math.max(0,math.min(1,g))*255+.5),math.floor(math.max(0,math.min(1,b))*255+.5))
end
local function color(t)
    return t and hex(t.r,t.g,t.b) or ""
end
local function quote(v)
    local s=tostring(v or "")
    s=s:gsub('[%z\1-\31\\"|]',function(c)
        if c=='"' then return '\\"' end
        if c=='\\' then return '\\\\' end
        return string.format("\\u%04x",string.byte(c))
    end)
    return '"'..s..'"'
end
local fields={"id","time","category","channel","author","message","color","authorColor","character","realm","language","target","level"}
local function json(row)
    local a={}
    for _,k in ipairs(fields) do a[#a+1]=quote(k)..":"..quote(row[k]) end
    return "{"..table.concat(a,",").."}"
end
-- Compact wire representation, independent of the human-readable manual export.
local wireKeys={id="i",time="t",category="c",channel="h",author="a",message="m",color="o",authorColor="u",character="p",realm="r",language="l",target="g",level="v"}
local function wireJson(row)
    local a={'"kca":"row3"'}
    for _,k in ipairs(fields) do
        if row[k]~=nil and row[k]~="" then
            local val=tostring(row[k]):gsub('[%z\1-\31\\"]',function(c)
                if c=='"' then return '\\"' end
                if c=='\\' then return '\\\\' end
                return string.format("\\u%04x",string.byte(c))
            end)
            a[#a+1]='"'..wireKeys[k]..'":"'..val..'"'
        end
    end
    return "{"..table.concat(a,",").."}"
end
local levelCache,levelTime={},0
local function playerLevel(author)
    if not author or author=="" then return "" end
    local name=author:match("^([^-]+)") or author
    if UnitName and UnitLevel and name==UnitName("player") then
        local n=UnitLevel("player");return n and n>0 and tostring(n) or ""
    end
    if GetNumGuildMembers and GetGuildRosterInfo then
        local now=GetTime and GetTime() or time()
        if now>=levelTime then
            levelCache={};levelTime=now+30
            local ok,count=pcall(GetNumGuildMembers)
            if ok and type(count)=="number" then
                for i=1,count do
                    local rosterName,_,_,lvl=GetGuildRosterInfo(i)
                    if rosterName and lvl then levelCache[rosterName]=tostring(lvl) end
                end
            end
        end
        return levelCache[author] or levelCache[name] or ""
    end
    return ""
end
local function nativeLog(on)
    if type(LoggingChat)~="function" then note("LoggingChat neni dostupne."); return end
    local ok,err=pcall(LoggingChat,on)
    if not ok then note("LoggingChat: "..tostring(err)); return end
    local yes,state=pcall(LoggingChat)
    note("Herni log: "..((yes and state and state~=0) and "zapnut" or "vypnut")..".")
end
local function refresh()
    local rows=db.rows
    local max=math.max(1,#rows-PAGE+1)
    pos=math.max(1,math.min(pos or max,max))
    local last=math.min(#rows,pos+PAGE-1)
    local a={"KCA1"}
    for i=pos,last do a[#a+1]=json(rows[i]) end
    textBox:SetText(table.concat(a,"\n"))
    textBox:SetCursorPosition(0)
    pager:SetText(string.format("%d–%d / %d | V pameti: %s",#rows>0 and pos or 0,last,#rows,db.enabled and "ANO" or "NE"))
end
local function button(parent,label,w,x,y,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetWidth(w); b:SetHeight(25); b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); b:SetText(label)
    b:SetScript("OnClick",fn); return b
end
local function open()
    if not win then
        win=CreateFrame("Frame","KamdarChatArchiveWindow",UIParent)
        win:SetWidth(690); win:SetHeight(460); win:SetPoint("CENTER"); win:SetFrameStrata("DIALOG")
        win:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=32,edgeSize=16,insets={left=4,right=4,top=4,bottom=4}})
        win:SetBackdropColor(.06,.09,.13,1); win:EnableMouse(true); win:SetMovable(true)
        win:RegisterForDrag("LeftButton"); win:SetScript("OnDragStart",win.StartMoving); win:SetScript("OnDragStop",win.StopMovingOrSizing)
        local title=win:CreateFontString(nil,"OVERLAY","GameFontNormalLarge"); title:SetPoint("TOPLEFT",18,-14); title:SetText("Kamdar Chat Archive")
        local hint=win:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); hint:SetPoint("TOPLEFT",18,-40); hint:SetText("Oznac vse, Ctrl+C a vloz do lokalniho archivu. /kca help")
        local scroll=CreateFrame("ScrollFrame","KCAExportScroll",win,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",18,-66); scroll:SetPoint("BOTTOMRIGHT",-38,68)
        textBox=CreateFrame("EditBox",nil,scroll); textBox:SetMultiLine(true); textBox:SetAutoFocus(false)
        textBox:SetFontObject(ChatFontNormal); textBox:SetWidth(630); textBox:SetTextInsets(4,4,4,4)
        textBox:SetMaxLetters(0); scroll:SetScrollChild(textBox)
        textBox:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        pager=win:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); pager:SetPoint("BOTTOMLEFT",18,12)
        button(win,"Predchozi",100,18,-398,function() pos=pos-PAGE; refresh() end)
        button(win,"Dalsi",80,123,-398,function() pos=pos+PAGE; refresh() end)
        button(win,"Nejnovejsi",100,208,-398,function() pos=#db.rows-PAGE+1; refresh() end)
        button(win,"Oznacit vse",115,313,-398,function() textBox:SetFocus(); textBox:HighlightText() end)
        button(win,"Zavrit",78,594,-10,function() win:Hide() end)
        tinsert(UISpecialFrames,"KamdarChatArchiveWindow")
    end
    pos=#db.rows-PAGE+1; refresh(); win:Show()
end
local function settings()
    note("Kategorie: /kca toggle KATEGORIE (napr. WHISPER, CHANNEL)")
    local a={}
    for k in pairs(types) do a[#a+1]=k end
    table.sort(a)
    for i=1,#a,5 do
        local b={}
        for j=i,math.min(i+4,#a) do
            local k=a[j]; b[#b+1]=(db.types[k] and "|cff6de49a+" or "|cffff7777-")..k.."|r"
        end
        note(table.concat(b,"  "))
    end
end
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent",function(self,event,...)
    if event=="ADDON_LOADED" then
        if (...)~="KamdarChatArchive" then return end
        KamdarChatArchiveDB=KamdarChatArchiveDB or {}
        db=KamdarChatArchiveDB
        db.rows=db.rows or {}; db.types=db.types or {}; db.seq=db.seq or 0
        if db.enabled==nil then db.enabled=true end
        if db.native==nil then db.native=false end
        if KCAOptical then KCAOptical.init(db,wireJson) end
        for k in pairs(types) do if db.types[k]==nil then db.types[k]=defaults[k] or false end end
        for k in pairs(types) do pcall(self.RegisterEvent,self,"CHAT_MSG_"..k) end
        self:RegisterEvent("PLAYER_ENTERING_WORLD"); self:UnregisterEvent("ADDON_LOADED")
        return
    elseif event=="PLAYER_ENTERING_WORLD" then
        if not started then
            started=true
            if db.native then nativeLog(true) end
            note("Pripraven. /kca (export), /kca help (nastaveni)")
        end
        return
    end
    if not db or not db.enabled then return end
    local t=event:match("^CHAT_MSG_(.+)$")
    if not t or not db.types[t] then return end
    local msg,author,lang,channel, target,flags,zoneID,channelNum,baseName,_,lineID,guid=...
    if type(msg)~="string" then return end
    local realm=GetRealmName() or ""
    local char=UnitName("player") or ""
    local info=ChatTypeInfo and (t=="CHANNEL" and ChatTypeInfo["CHANNEL"..tostring(channelNum or "")] or ChatTypeInfo[t])
    local classColor=""
    if guid and guid~="" and type(GetPlayerInfoByGUID)=="function" then
        local ok,_,class=pcall(GetPlayerInfoByGUID,guid)
        if ok and class and RAID_CLASS_COLORS then classColor=color(RAID_CLASS_COLORS[class]) end
    end
    db.seq=db.seq+1
    db.rows[#db.rows+1]={
        id=realm.."/"..char.."/"..tostring(time()).."/"..tostring(db.seq),
        time=date("%Y-%m-%d %H:%M:%S"),category=t,
        channel=t=="CHANNEL" and ((channel and channel~="" and channel) or baseName or "Channel") or types[t],
        author=author or "",message=msg,color=color(info),authorColor=classColor,
        character=char,realm=realm,language=lang or "",target=target or "",level=playerLevel(author)
    }
    if KCAOptical then KCAOptical.enqueue(db.rows[#db.rows]) end
    if #db.rows>LIMIT then
        local keep={}; for i=1001,#db.rows do keep[#keep+1]=db.rows[i] end; db.rows=keep
    end
end)
SLASH_KAMDARCHATARCHIVE1="/kca"
SlashCmdList["KAMDARCHATARCHIVE"]=function(input)
    if not db then return end
    local cmd,arg=input:match("^%s*(%S*)%s*(.-)%s*$"); cmd=cmd:lower(); arg=arg:upper()
    if cmd=="" or cmd=="export" then open()
    elseif cmd=="on" then db.enabled=true; note("Zachytavani addonu zapnuto.")
    elseif cmd=="off" then db.enabled=false; note("Zachytavani addonu vypnuto. Herni log je samostatny.")
    elseif cmd=="native" then db.native=not db.native; nativeLog(db.native)
    elseif cmd=="channels" then settings()
    elseif cmd=="toggle" and types[arg] then db.types[arg]=not db.types[arg]; note(arg..": "..(db.types[arg] and "ANO" or "NE"))
    elseif cmd=="bridge" and KCAOptical then
        if arg~="" then
            if KCAOptical.profile(arg) then
                if not KCAOptical.isEnabled() then KCAOptical.set(true) end
                note("Opticky profil: "..KCAOptical.getProfile()..". Kod musi zustat viditelny.")
            else note("Profily: /kca bridge mini | micro | medium | bright | normal") end
        else
            local on=KCAOptical.set(not KCAOptical.isEnabled())
            note("Opticky prenos: "..(on and ("ZAPNUT – "..KCAOptical.getProfile()) or "VYPNUT"))
        end
    elseif cmd=="move" and KCAOptical then
        local state=KCAOptical.move()
        if state==nil then note("Nejdrive /kca bridge mini") else
            note(state and "Pretahni kod mysi. Po pusteni se poloha ulozi a kod uzamkne." or "Kod uzamcen.") end
    elseif cmd=="resetpos" and KCAOptical then
        KCAOptical.resetPos();note("Pruh presunut dolu vlevo.")
    elseif cmd=="replay" and KCAOptical then
        note(KCAOptical.replay(arg=="RECENT" and 300 or nil) and "Opakuji historii v prenosu (od nejnovejsich)." or "Nejdrive /kca bridge")
    elseif cmd=="test" then
        db.seq=db.seq+1
        local row={id=(GetRealmName() or "").."/"..(UnitName("player") or "").."/"..tostring(time()).."/"..db.seq,time=date("%Y-%m-%d %H:%M:%S"),category="SYSTEM",channel="KCA",author="KCA",message="Test lokalniho prenosu",color="#ffff80",character=UnitName("player") or "",realm=GetRealmName() or ""}
        db.rows[#db.rows+1]=row
        if KCAOptical then KCAOptical.enqueue(row) end
        note("Test ulozen do addonu; v lokalnim archivu se objevi pri funkcnim prenosu.")
    elseif cmd=="status" then note("Zaznamy: "..#db.rows.."; addon "..(db.enabled and "ON" or "OFF").."; opticky prenos "..(KCAOptical and KCAOptical.isEnabled() and ("ON/"..KCAOptical.getProfile()) or "OFF").."; herni log "..(db.native and "ON" or "OFF").."; fronta "..(KCAOptical and KCAOptical.pending() or 0))
    else note("/kca export | on | off | bridge mini/micro/medium/bright/normal | move | resetpos | replay [recent] | test | native | channels | toggle KATEGORIE | status") end
end
