-- Explicitly enabled, visible local data strip. No server communication or input automation.
KCAOptical={}
local O=KCAOptical
local W,H=48,16
local profiles={
 mini={cell=2,lo=.055,hi=.38},
 micro={cell=1.5,lo=.055,hi=.26},
 medium={cell=3,lo=.055,hi=.45},
 bright={cell=2,lo=0,hi=1},
 normal={cell=4,lo=0,hi=1},
}
local profile="mini"
local allTiles={}
local moving=false
local CAPACITY=268
local marker={5,3,6,2,4,1}
local marker2={2,4,1,5,3,6}
local frame,tiles,db,encode
local enabled=false
local queue,head,tail={},1,0
local active,part,parts,payload,serial=0,0,0,"",0
local replayAt,replayStop,replayTick=0,1,0
local recentAt,wideAt,urgent,lastBeat=0,0,0,0
local retry, retryHead, retryTail={},1,0
local clock=0
local activeKind=""
local session=0
local timer=0
local heartbeatSerial=0
local initialReplay=false
local function number(n,len)
 local t={}
 for i=len,1,-1 do t[i]=string.char(n%256);n=math.floor(n/256) end
 return table.concat(t)
end
local function hash(s)
 local h=0
 for i=1,#s do h=(h*31+s:byte(i))%65521 end
 return h
end
local function idHash(s)
 local h=2166136261
 for i=1,#s do h=(h*31+s:byte(i))%4294967296 end
 return h
end
local function packet(data,index,total,seq)
 local p="KCA2"..number(session,4)..number(seq,4)..number(index,2)..number(total,2)..number(#data,2)
 local h=number(hash(p..data),2)
 return p..h..data
end
-- 20 byte header + up to 268 bytes in 48 x 16 RGB cells.
local function paint(tile,code,force)
 if tile.kcaCode==code and not force then return end
 tile.kcaCode=code
 local p=profiles[profile]
 local function value(bit) return bit==1 and p.hi or p.lo end
 tile:SetVertexColor(value(math.floor(code/4)%2),value(math.floor(code/2)%2),value(code%2),1)
end
local function layout()
 local cell=profiles[profile].cell
 frame:SetWidth((W+2)*cell);frame:SetHeight((H+3)*cell)
 for _,entry in ipairs(allTiles) do
  local t=entry.t
  t:ClearAllPoints();t:SetWidth(cell);t:SetHeight(cell)
  t:SetPoint("TOPLEFT",frame,"TOPLEFT",entry.x*cell,-entry.y*cell)
  paint(t,t.kcaCode or 0,true)
 end
end
local function place()
 frame:ClearAllPoints()
 local p=db.opticalPos
 if type(p)=="table" and type(p.x)=="number" and type(p.y)=="number" then
  frame:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",p.x,p.y)
 else frame:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",6,6) end
end
local function lock()
 moving=false;frame:EnableMouse(false)
end
local function render(bytes)
 local bitCount,acc=0,0
 local j=1
 for y=1,H do
  for x=1,W do
   while bitCount<3 do acc=acc*256+(bytes:byte(j) or 0); j=j+1;bitCount=bitCount+8 end
   bitCount=bitCount-3
   local c=math.floor(acc/2^bitCount)
   acc=acc%2^bitCount
   paint(tiles[y][x],c)
  end
 end
end
local function makeFrame()
 if frame then return end
 frame=CreateFrame("Frame","KamdarChatArchiveOptical",UIParent)
 frame:SetFrameStrata("TOOLTIP");frame:SetFrameLevel(100)
 frame:SetClampedToScreen(true);frame:SetMovable(true);frame:EnableMouse(false)
 frame:RegisterForDrag("LeftButton")
 frame:SetScript("OnDragStart",function(self) if moving then self:StartMoving() end end)
 frame:SetScript("OnDragStop",function(self)
  self:StopMovingOrSizing()
  local x,y=self:GetLeft(),self:GetBottom()
  if type(x)=="number" and type(y)=="number" then db.opticalPos={x=x,y=y} end
  lock()
 end)
 local function tile(x,y,c)
  local t=frame:CreateTexture(nil,"OVERLAY")
  t:SetTexture(1,1,1,1)
  allTiles[#allTiles+1]={t=t,x=x,y=y}
  paint(t,c);return t
 end
 for y=0,H+2 do
  tile(0,y,y%2==0 and 0 or 7)
  tile(W+1,y,y%2==0 and 7 or 0)
 end
 for x=1,W do
  tile(x,0,marker[math.floor((x-1)/8)+1])
  tile(x,1,marker2[math.floor((x-1)/8)+1])
  tile(x,H+2,0)
 end
 tiles={}
 for y=1,H do
  tiles[y]={}
  for x=1,W do tiles[y][x]=tile(x,y+1,0) end
 end
 layout();place();frame:Hide()
end
local function add(row)
 if not row then return end
 tail=tail+1;queue[tail]=row
 -- Memory history still contains these rows if the outgoing queue is overloaded.
 if tail-head>20000 then queue[head]=nil;head=head+1 end
end
local function remember(row)
 retryTail=retryTail+1;retry[retryTail]=row
 if retryTail-retryHead>2000 then retry[retryHead]=nil;retryHead=retryHead+1 end
end
local function takeRetry()
 if retryHead>retryTail then return nil end
 local r=retry[retryHead];retry[retryHead]=nil;retryHead=retryHead+1
 if retryHead>retryTail then retry={};retryHead=1;retryTail=0 end
 return r
end
local function takeNew()
 if head>tail then return nil end
 local r=queue[head];queue[head]=nil;head=head+1
 if head>tail then queue={};head=1;tail=0 end
 remember(r);return r
end
local function nextRow()
 replayTick=replayTick+1
 -- Always prefer fresh traffic, reserving some capacity for retransmission.
 if head<=tail and (replayTick%5~=0 or retryHead>retryTail) then return takeNew(),"new" end
 if retryHead<=retryTail then return takeRetry(),"retry" end
 if head<=tail then return takeNew(),"new" end
 -- Explicit replay has priority over background history.
 if replayAt>=replayStop then
  local r=db.rows[replayAt];replayAt=replayAt-1
  if r then return r,"replay" end
 end
 local n=#db.rows
 if n==0 then return nil,"heartbeat" end
 -- Recent messages are repeated newest first. A slower sweep recovers older
 -- gaps too, including when a client was obscured for a longer period.
 if replayTick%6==0 then
  wideAt=wideAt-1;if wideAt<1 or wideAt>n then wideAt=n end
  return db.rows[wideAt],"history"
 end
 recentAt=recentAt-1
 if recentAt<math.max(1,n-59) or recentAt>n then recentAt=n end
 return db.rows[recentAt],"history"
end
local function tick()
 if not active or part>=parts then
  local row,kind
  if clock-lastBeat>=3 then kind="heartbeat" else row,kind=nextRow() end
  activeKind=kind or "heartbeat"
  if not row then
   lastBeat=clock
   payload='{"kca":"heartbeat","pending":'..math.max(0,tail-head+1)..',"retry":'..math.max(0,retryTail-retryHead+1)..',"count":'..#db.rows..',"latest":'..(db.seq or 0)..'}'
   heartbeatSerial=(heartbeatSerial+1)%2147483648;serial=2147483648+heartbeatSerial
  else
   payload=encode(row)
   serial=(tonumber((row.id or ""):match("/(%d+)$")) or idHash(row.id or payload))%2147483648
  end
  parts=math.max(1,math.ceil(#payload/CAPACITY));part=0;active=true
 end
 local chunk=payload:sub(part*CAPACITY+1,(part+1)*CAPACITY)
 render(packet(chunk,part,parts,serial));part=part+1
end
function O.init(database,serializer)
 db=database;encode=serializer
 session=(time()+math.floor((GetTime and GetTime() or 0)*1000))%4294967296
 profile=profiles[db.opticalProfile] and db.opticalProfile or "mini"
 db.opticalProfile=profile
 if db.optical then O.set(true) end
end
function O.set(on)
 if not db then return false end
 enabled=on and true or false;db.optical=enabled
 if not enabled then if frame then frame:Hide() end;return false end
 makeFrame();layout();place();lock();frame:Show()
 queue={};head=1;tail=0;retry={};retryHead=1;retryTail=0;active=false;timer=0
 clock=0;lastBeat=-3;recentAt=#db.rows+1;wideAt=#db.rows+1
 replayAt=0;replayStop=1;initialReplay=false
 frame:SetScript("OnUpdate",function(_,elapsed)
  timer=timer+elapsed;clock=clock+elapsed
  if initialReplay and replayAt<replayStop then initialReplay=false end
  local fast=initialReplay or head<=tail or retryHead<=retryTail or (active and part<parts)
  local interval=fast and .26 or .50
  if timer>=interval then timer=0;tick() end
 end)
 tick()
 return true
end
function O.enqueue(row)
 if enabled then add(row) end
end
function O.replay(limit)
 if not enabled then return false end
 replayAt=#db.rows;replayStop=math.max(1,#db.rows-(limit or #db.rows)+1);initialReplay=true;return true
end
function O.pending() return math.max(0,tail-head+1) end
function O.isEnabled() return enabled end
function O.getProfile() return profile end
function O.profile(name)
 name=string.lower(tostring(name or ""))
 if not profiles[name] then return false end
 profile=name;db.opticalProfile=profile
 if frame then layout() end
 return true
end
function O.move()
 if not enabled or not frame then return nil end
 moving=not moving
 frame:EnableMouse(moving)
 return moving
end
function O.resetPos()
 db.opticalPos=nil
 if frame then place();lock() end
 return true
end
