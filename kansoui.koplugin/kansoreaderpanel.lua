-- SPDX-License-Identifier: GPL-3.0-only
local Device=require("device")
local Screen=Device.screen
local UI=require("ui/uimanager")
local Input=require("ui/widget/container/inputcontainer")
local Geom=require("ui/geometry")
local Range=require("ui/gesturerange")
local BB=require("ffi/blitbuffer")
local Text=require("ui/widget/textwidget")
local Font=require("ui/font")
local Event=require("ui/event")
local log=require("logger")
local Panel=Input:extend{covers_fullscreen=false,stop_events_propagation=true}
local B,W=BB.COLOR_BLACK,BB.COLOR_WHITE
function Panel:init()
    self.dimen=Geom:new{x=0,y=0,w=Screen:getWidth(),h=math.floor(Screen:getHeight()*.49)}
    local all=Geom:new{x=0,y=0,w=Screen:getWidth(),h=Screen:getHeight()}
    self.ges_events={PanelTap={Range:new{ges="tap",range=all}},PanelSwipe={Range:new{ges="swipe",range=all}}}
    self.key_events={Back={{"Back"}}}
    local r=self.reader
    local props=r.doc_props or r.doc_settings:readSetting("doc_props") or {}
    self.title=props.title or r.document.file:match("[^/]+$")
    self.author=props.authors or ""
    local ok,p,n=pcall(function() return r:getCurrentPage(),r.document:getPageCount() end)
    self.page=ok and tonumber(p) or tonumber(r.doc_settings:readSetting("last_page"))
    self.total=ok and tonumber(n) or tonumber(r.doc_settings:readSetting("doc_pages"))
    self.percent=math.max(0,math.min(1,(self.page and self.total and self.total>0 and self.page/self.total) or tonumber(r.doc_settings:readSetting("percent_finished")) or 0))
    local success,img=pcall(function() return r.document:getCoverPageImage() end)
    if success and img then
        local good,scaled=pcall(function() return img:scale(math.floor(self.dimen.w*.19),math.floor(self.dimen.h*.57)) end)
        if good then self.cover=scaled end
    end
end
function Panel:paintTo(bb,x,y)
    local w,h=self.dimen.w,self.dimen.h
    local function X(v) return x+math.floor(v*w/720+.5) end
    local function Y(v) return y+math.floor(v*h/360+.5) end
    local function rect(a,b,c,d,col) bb:paintRect(X(a),Y(b),math.max(1,X(a+c)-X(a)),math.max(1,Y(b+d)-Y(b)),col or B) end
    local function label(s,a,b,c,size,center)
        local face=Font:getFace("cfont",math.max(9,math.floor(size*w/720/(Screen:scaleBySize(100)/100))))
        local t=Text:new{text=tostring(s or ""):gsub("[\r\n]+"," "),face=face,max_width=X(c)-X(0)}
        local dim=t:getSize()
        t:paintTo(bb,X(a)+(center and math.floor((X(c)-X(0)-dim.w)/2) or 0),Y(b)-math.floor(dim.h/2));t:free()
    end
    rect(0,0,720,360,W)
    local tabs={"≡","▣","▤","⚙","⚒","⌕","▥","☰"}
    local names={"Kanso","Indice","Pagina","Opzioni","Strumenti","Cerca","Libreria","Menu"}
    for i=1,8 do
        local a=(i-1)*90
        label(tabs[i],a,19,90,25,true)
        label(names[i],a,43,90,12,true)
    end
    rect(0,58,720,1)
    if self.cover then bb:blitFrom(self.cover,X(20),Y(74),0,0,self.cover:getWidth(),self.cover:getHeight())
    else rect(20,74,137,205,BB.Color8(230));label("KANSO",20,165,137,18,true) end
    label(self.title,190,92,510,24)
    label(self.author,190,132,510,18)
    local pages=self.page and self.total and ("Pagina "..self.page.."/"..self.total.." · ") or ""
    label(pages..math.floor(self.percent*100+.5).."%",190,166,510,18)
    rect(190,193,350,8,BB.Color8(210))
    if self.percent>0 then rect(190,193,350*self.percent,8,B) end
    local icons={"Wi-Fi","Segnal.","Luce","Notte","Sleep","Regola","Home"}
    for i,v in ipairs(icons) do
        local a=190+(i-1)*73
        bb:paintCircle(X(a+32),Y(239),math.floor(w*.039),BB.Color8(225),math.floor(w*.039))
        label(v,a,239,64,13,true)
    end
    label("⌃",20,329,65,28,true)
    local ok,battery=pcall(function() return Device:getPowerDevice():getCapacity() end)
    label(os.date("%H:%M")..(ok and ("  ·  "..battery.."%") or ""),490,329,210,20,true)
    rect(0,359,720,1)
end
function Panel:close()
    if self.owner.readingPanel==self then self.owner.readingPanel=nil;UI:close(self) end
end
function Panel:onCloseWidget()
    if self.owner.readingPanel==self then self.owner.readingPanel=nil end
    if self.cover then self.cover:free();self.cover=nil end
    UI:setDirty(nil,"ui",self.dimen)
end
function Panel:onBack() self:close();return true end
function Panel:onPanelSwipe(_,ges)
    if ges.direction=="north" then self:close() end
    return true
end
function Panel:onPanelTap(_,ges)
    local x=ges.pos.x/self.dimen.w*720
    local y=ges.pos.y/self.dimen.h*360
    local r,owner=self.reader,self.owner
    local action
    if y<58 then
        local tab=math.min(8,math.floor(x/90)+1)
        if tab==1 then return true end
        if tab==7 then action=function() owner:returnToKanso() end
        else
            local index=tab-1
            action=function() r.menu:onShowMenu(index) end
        end
    elseif y>=210 and y<=275 and x>=190 then
        local i=math.floor((x-190)/73)+1
        local events={"ToggleWifi","ToggleBookmark","ShowFlDialog","ToggleNightMode","RequestSuspend","ShowConfigMenu"}
        if i==7 then action=function() owner:returnToKanso() end
        elseif events[i] then action=function() r:handleEvent(Event:new(events[i])) end end
    elseif y<300 then return true end
    self:close()
    if action then
        local ok,err=pcall(action)
        if not ok then log.warn("Kanso panel action",err) end
    end
    return true
end
return Panel
