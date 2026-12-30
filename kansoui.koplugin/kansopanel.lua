-- SPDX-License-Identifier: GPL-3.0-only
local Device=require("device")
local Screen=Device.screen
local UI=require("ui/uimanager")
local Input=require("ui/widget/container/inputcontainer")
local Geom=require("ui/geometry")
local Range=require("ui/gesturerange")
local Event=require("ui/event")
local D=require("kansodata")
local log=require("logger")
local P=Input:extend{modal=true,covers_fullscreen=false,stop_events_propagation=true}
local function round(v) return math.floor(v+.5) end
local function optional(f,...)
    local ok,v=pcall(f,...)
    if ok then return v end
end

function P:init()
    self.dimen=Geom:new{x=0,y=0,w=Screen:getWidth(),h=Screen:getHeight()}
    -- Full-screen hit area; paint only the upper sheet, leaving the book visible.
    self.region=Geom:new{x=0,y=0,w=self.dimen.w,h=math.ceil(self.dimen.h*605/930)}
    self.ges_events={}
    for _,g in ipairs({"tap","swipe"}) do
        self.ges_events["KansoPanel"..g]={Range:new{ges=g,range=self.dimen}}
    end
    self.key_events={Back={{"Back"}}}
    local reader=self.owner.ui
    local props=reader.doc_props or {}
    self.title=props.title or reader.document.file:match("[^/]+$") or "Lettura"
    self.author=props.authors or ""
    local bit=reader.bookinfoit
    if bit and bit.getCached then
        local r=optional(bit.getCached,bit,reader.document.file)
        if type(r)=="table" then
            if (r.comic_identity_url or r.author_source) and r.display_title and r.display_title~="" then self.title=r.display_title end
            if r.author_source and r.author and r.author~="" and self.author=="" then self.author=r.author end
        end
    end
    local position=D.live(reader)
    self.page1,self.page2=D.lines(position.p,position.n,position.q,position.m,position.approx)
    self.progress=position.p and position.n and math.max(0,math.min(1,position.p/position.n)) or 0
    self.cover=optional(function()
        local cache=require("kansocovers").shared()
        local w=math.floor(self.dimen.w*.26)
        return cache:load(reader.document.file,w,math.floor(w*1.35))
    end)
    local wifi=optional(function() return require("ui/network/manager"):isWifiOn() end)
    local wifiLabel=wifi==nil and "Wi-Fi" or (wifi and "Wi-Fi ON" or "Wi-Fi OFF")
    self.buttons={
        {wifiLabel,"ToggleWifi",Device:hasWifiToggle()},
        {"Segnalibro","ToggleBookmark",true},
        {"Luce","ShowFlDialog",Device:hasFrontlight()},
        {"Notte","ToggleNightMode",true},
        {"Vai a pagina","ShowGotoDialog",true},
        {"BookInfo IT","BookInfo",true},
        {"Refresh","Refresh",true},
        {"Menu KOReader","NativeMenu",true},
        {"Impost. lettura","NativeConfig",true},
        {"Home Kanso","Home",true},
        {"Continua","Continue",true},
    }
end

function P:dismiss(action)
    if self.closed then return true end
    UI:close(self,"ui",self.region)
    if action and action~="Continue" then
        local owner=self.owner
        UI:nextTick(function()
            if owner.ui.document then owner:panelAction(action) end
        end)
    end
    return true
end
function P:onBack() return self:dismiss() end
function P:onKansoPaneltap(_,g)
    if not g or not g.pos then return true end
    local x,y=g.pos.x*720/self.dimen.w,g.pos.y*930/self.dimen.h
    if y>605 or (y<64 and x>640) then return self:dismiss() end
    for _,hit in ipairs(self.hits or {}) do
        if x>=hit.x and x<hit.x+hit.w and y>=hit.y and y<hit.y+hit.h then
            if hit.button[3] then return self:dismiss(hit.button[2]) end
            return true
        end
    end
    return true
end
function P:onKansoPanelswipe(_,g)
    if g and g.direction=="north" then return self:dismiss() end
    return true
end
-- Keep the physical key mapping entirely with KOReader, including user inversion.
function P:onKeyPress(key)
    for _,name in ipairs({"RPgFwd","LPgFwd","PgFwd","RPgBack","LPgBack","PgBack"}) do
        if key:match({name}) then
            self:dismiss()
            if self.owner.ui.document then self.owner.ui:handleEvent(Event:new("KeyPress",key)) end
            return true
        end
    end
    return Input.onKeyPress(self,key)
end
function P:onSetDimensions() if not self.closed then self:dismiss() end end
function P:onSuspend() if not self.closed then self:dismiss() end end
function P:onCloseWidget()
    self.closed=true
    if self.cover then self.cover:free();self.cover=nil end
    if self.owner.panel==self then self.owner.panel=nil end
end
function P:paintTo(bb,x,y)
    local ok,err=pcall(self.draw,self,bb,x,y)
    if not ok and not self.failed then
        self.failed=true
        log.warn("Kanso panel",err)
        UI:nextTick(function() if not self.closed then self:dismiss() end end)
    end
end
function P:draw(bb,x,y)
    local BB=require("ffi/blitbuffer")
    local Font=require("ui/font")
    local Text=require("ui/widget/textwidget")
    local a,b=self.dimen.w/720,self.dimen.h/930
    local unit=Screen:scaleBySize(100)/100
    local scale=math.min(a,b)
    local black,white=BB.COLOR_BLACK,BB.COLOR_WHITE
    local function X(n) return x+round(n*a) end
    local function Y(n) return y+round(n*b) end
    local function rect(u,v,w,h,c)
        if w>0 and h>0 then bb:paintRect(X(u),Y(v),math.max(1,X(u+w)-X(u)),math.max(1,Y(v+h)-Y(v)),c or black) end
    end
    local function box(u,v,w,h,c)
        bb:paintBorder(X(u),Y(v),round(w*a),round(h*b),math.max(1,round(scale*1.3)),c or black)
    end
    local function label(str,u,v,w,size,center,ink,face)
        local f=Font:getFace(face or "NotoSerif-Bold.ttf",math.max(7,round(size*scale/unit))) or Font:getFace("tfont",size)
        local widget=Text:new{text=tostring(str or ""):gsub("[\r\n]+"," "),face=f,max_width=round(w*a),fgcolor=ink or black}
        local d=widget:getSize()
        widget:paintTo(bb,X(u)+(center and math.floor((round(w*a)-d.w)/2) or 0),Y(v)-math.floor(d.h/2))
        widget:free()
    end
    rect(0,0,720,605,white)
    rect(310,9,100,5,BB.Color8(150))
    label("KANSO  ·  LETTURA",26,40,360,22)
    local charge=optional(function() return Device:getPowerDevice():getCapacity() end)
    local light=optional(function() local p=Device:getPowerDevice();return round(p:frontlightIntensity()*100/math.max(1,p.fl_max)) end)
    local status=(light and "Luce "..light.."%   " or "")..(charge and "Bat. "..charge.."%" or "")
    label(status,397,40,236,16,false,black,"cfont")
    label("×",650,40,42,30,true)
    rect(24,62,672,1)
    if self.cover then
        local w,h=round(124*a),round(162*b)
        local c=self.cover
        local use=c
        if c:getWidth()~=w or c:getHeight()~=h then use=c:scale(w,h) end
        bb:blitFrom(use,X(28),Y(81),0,0,w,h)
        if use~=c then use:free() end
    else
        rect(28,81,124,162,BB.Color8(238))
        box(37,90,106,144)
        label("KANSO",38,157,104,19,true)
        label("LETTURA",38,185,104,13,true,black,"cfont")
    end
    box(28,81,124,162)
    label(self.title,174,100,510,25)
    label(self.author~="" and self.author or "Autore non indicato",174,135,510,18,false,black,"NotoSerif-Italic.ttf")
    label(self.page1,174,170,510,19)
    if self.page2 then label(self.page2,174,195,510,17,false,black,"cfont") end
    box(174,217,420,17);rect(177,220,414*self.progress,11)
    label(round(100*self.progress).."%",606,225,78,20,true)
    rect(24,261,672,1)
    self.hits={}
    for i,button in ipairs(self.buttons) do
        local j=i-1
        local u,v,w,h
        if i<=9 then u=25+(j%3)*225;v=279+math.floor(j/3)*68;w=220;h=58
        elseif i==10 then u,v,w,h=25,492,330,69
        else u,v,w,h=365,492,330,69 end
        self.hits[#self.hits+1]={x=u,y=v,w=w,h=h,button=button}
        local primary=i==10
        local ink=button[3] and black or BB.Color8(175)
        if primary then rect(u,v,w,h,black) else box(u,v,w,h,ink) end
        label(button[1],u+6,v+h/2,w-12,i<=9 and 19 or 24,true,primary and white or ink)
    end
    label("Scorri verso l’alto o tocca fuori per continuare",25,584,670,15,true,black,"cfont")
    rect(0,602,720,3,BB.Color8(100))
end
return P
