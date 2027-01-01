local L=require("kanso_i18n")
local T=L.t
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
    if self.home then self.dimen.h=math.floor(Screen:getHeight()*.32);return end
    local okmark,marked=pcall(function() return r.bookmark:isPageBookmarked() end)
    self.bookmarked=okmark and marked or false
    local props=r.doc_props or r.doc_settings:readSetting("doc_props") or {}
    self.title=props.title or r.document.file:match("[^/]+$")
    self.author=props.authors or ""
    local ok,p,n=pcall(function() return r:getCurrentPage(),r.document:getPageCount() end)
    self.page=ok and tonumber(p) or tonumber(r.doc_settings:readSetting("last_page"))
    self.total=ok and tonumber(n) or tonumber(r.doc_settings:readSetting("doc_pages"))
    self.percent=math.max(0,math.min(1,(self.page and self.total and self.total>0 and self.page/self.total) or tonumber(r.doc_settings:readSetting("percent_finished")) or 0))
    local success,img=pcall(function() return r.document:getCoverPageImage() end)
    if success and img then
        local good,scaled=pcall(function() local iw,ih=img:getWidth(),img:getHeight()
            local ratio=math.min(self.dimen.w*.19/iw,self.dimen.h*.57/ih)
            return img:scale(math.max(1,math.floor(iw*ratio)),math.max(1,math.floor(ih*ratio))) end)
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
    if self.home then
        local tabs={"≡","▥","▤","⚙","⚒","⌕","☰"}
        local names={"Rapidi","File","Kanso UI","Opzioni","Strumenti","Cerca","Menu"}
        local logo={"00007f8000","000001f000","0000090c00","0000450300","0006010180","00000100c0","0023810060","000c810030","1930810018","18619f8008","24c398e004","278c983004","4318980802","4030980402","c020980602","804399c201","8046bd6201","80c6996301","8086996101","80ff99ffff","808799e101","808799e101","8087dbe301","80c7ffe201","8040ff0201","4040990402","4020990402","4000990802","2000991004","20009b6004","1000de2008","18007c1018","0c00180830","0600180c60","03001806c0","0180180380","00c0180000","0030180000","000e180000","0001f80000"}
        for i=1,7 do
            if i==3 then
                local size=math.max(1,math.min(X(38)-X(0),Y(52)-Y(0)))
                local lx=X(2.5*720/7)-math.floor(size/2)
                local ly=Y(34)-math.floor(size/2)
                for yy=0,size-1 do
                    local line=logo[math.floor(yy*40/size)+1]
                    for xx=0,size-1 do
                        local col=math.floor(xx*40/size)
                        local n=tonumber(line:sub(math.floor(col/4)+1,math.floor(col/4)+1),16)
                        if math.floor(n/2^(3-col%4))%2==1 then bb:paintRect(lx+xx,ly+yy,1,1,B) end
                    end
                end
            else label(tabs[i],(i-1)*720/7,34,720/7,32,true) end
            label(T(names[i]),(i-1)*720/7,72,720/7,16,true)
        end
        rect(0,94,720,1)
    -- Vector icons: no font glyph or external asset dependency.
    local paths={
        {{{-12,-5},{-7,-9},{0,-11},{7,-9},{12,-5}},{{-8,0},{-4,-3},{0,-4},{4,-3},{8,0}},{{-4,5},{0,2},{4,5}},{{0,9},{0,10}}},
        {{{-7,-11},{7,-11},{7,11},{0,5},{-7,11},{-7,-11}}},
        {{{0,-13},{0,-9}},{{0,9},{0,13}},{{-13,0},{-9,0}},{{9,0},{13,0}},{{-9,-9},{-6,-6}},{{9,9},{6,6}},{{-9,9},{-6,6}},{{9,-9},{6,-6}},{{0,-6},{4,-4},{6,0},{4,4},{0,6},{-4,4},{-6,0},{-4,-4},{0,-6}}},
        {{{3,-12},{-4,-10},{-9,-5},{-10,2},{-6,8},{1,11},{8,8},{11,3},{5,4},{0,1},{-2,-5},{3,-12}}},
        {{{0,-13},{0,-2}},{{-6,-9},{-10,-5},{-11,2},{-7,8},{0,11},{7,8},{11,2},{10,-5},{6,-9}}},
        {{{-12,-8},{12,-8}},{{-12,0},{12,0}},{{-12,8},{12,8}},{{-5,-12},{-5,-4}},{{5,-4},{5,4}},{{-3,4},{-3,12}}},
        {{{-2,-11},{-12,-11},{-12,11},{-2,11}},{{-5,0},{12,0}},{{5,-7},{12,0},{5,7}}}
    }
    local function glyph(i,cx,cy)
        local unit=math.min(w/720,h/360)
        for _,path in ipairs(paths[i]) do
            for j=2,#path do
                local a,b=path[j-1],path[j]
                local steps=math.max(1,math.ceil(math.max(math.abs(b[1]-a[1]),math.abs(b[2]-a[2]))*unit))
                for k=0,steps do
                    local t=k/steps
                    local px=math.floor(X(cx)+(a[1]+(b[1]-a[1])*t)*unit)
                    local py=math.floor(Y(cy)+(a[2]+(b[2]-a[2])*t)*unit)
                    local thick=math.max(1,math.floor(unit*1.7))
                    bb:paintRect(px,py,thick,thick,B)
                end
            end
        end
    end

        for i=1,6 do local cx=60+(i-1)*120;local radius=math.floor(math.min(w/720,h/360)*34);bb:paintCircle(X(cx),Y(185),radius,B,math.max(1,math.floor(w/720*1.5)));glyph(i,cx,185) end
        label("⌃",20,329,65,28,true)
        local ok,battery=pcall(function() return Device:getPowerDevice():getCapacity() end)
        label(os.date("%H:%M")..(ok and ("  ·  "..battery.."%") or ""),490,329,210,20,true)
        rect(0,359,720,1);return
    end
    local tabs={"≡","▣","▤","⚙","⚒","⌕","▥","☰"}
    local names={"Kanso UI","Indice","Pagina","Opzioni","Strumenti","Cerca","Libreria","Menu"}
    for i=1,8 do
        local a=(i-1)*90
        label(tabs[i],a,19,90,25,true)
        label(T(names[i]),a,43,90,12,true)
    end
    rect(0,58,720,1)
    if self.cover then bb:blitFrom(self.cover,X(20)+math.floor((X(137)-X(0)-self.cover:getWidth())/2),Y(74)+math.floor((Y(205)-Y(0)-self.cover:getHeight())/2),0,0,self.cover:getWidth(),self.cover:getHeight())
    else rect(20,74,137,205,BB.Color8(230));label("KANSO",20,165,137,18,true) end
    local title=Text:new{text=self.title,face=Font:getFace("cfont",math.max(9,math.floor(22*w/720/(Screen:scaleBySize(100)/100))))}
    local titleWidth=title:getSize().w;title:free()
    if titleWidth>X(510)-X(0) then
        local first,second="",""
        for word in self.title:gmatch("%S+") do
            local candidate=first=="" and word or first.." "..word
            local test=Text:new{text=candidate,face=Font:getFace("cfont",math.max(9,math.floor(22*w/720/(Screen:scaleBySize(100)/100))))}
            local fits=test:getSize().w<=X(510)-X(0);test:free()
            if second=="" and fits then first=candidate else second=second=="" and word or second.." "..word end
        end
        label(first,190,83,510,22);label(second,190,108,510,22)
    else label(self.title,190,95,510,22) end
    label(self.author,190,132,510,18)
    local pages=self.page and self.total and (T("Pagina").." "..self.page.."/"..self.total.." · ") or ""
    label(pages..math.floor(self.percent*100+.5).."%",190,166,510,18)
    rect(190,193,350,8,BB.Color8(210))
    if self.percent>0 then rect(190,193,350*self.percent,8,B) end
    -- Vector icons: no font glyph or external asset dependency.
    local paths={
        {{{-12,-5},{-7,-9},{0,-11},{7,-9},{12,-5}},{{-8,0},{-4,-3},{0,-4},{4,-3},{8,0}},{{-4,5},{0,2},{4,5}},{{0,9},{0,10}}},
        {{{-7,-11},{7,-11},{7,11},{0,5},{-7,11},{-7,-11}}},
        {{{0,-13},{0,-9}},{{0,9},{0,13}},{{-13,0},{-9,0}},{{9,0},{13,0}},{{-9,-9},{-6,-6}},{{9,9},{6,6}},{{-9,9},{-6,6}},{{9,-9},{6,-6}},{{0,-6},{4,-4},{6,0},{4,4},{0,6},{-4,4},{-6,0},{-4,-4},{0,-6}}},
        {{{3,-12},{-4,-10},{-9,-5},{-10,2},{-6,8},{1,11},{8,8},{11,3},{5,4},{0,1},{-2,-5},{3,-12}}},
        {{{0,-13},{0,-2}},{{-6,-9},{-10,-5},{-11,2},{-7,8},{0,11},{7,8},{11,2},{10,-5},{6,-9}}},
        {{{-12,-8},{12,-8}},{{-12,0},{12,0}},{{-12,8},{12,8}},{{-5,-12},{-5,-4}},{{5,-4},{5,4}},{{-3,4},{-3,12}}},
        {{{-2,-11},{-12,-11},{-12,11},{-2,11}},{{-5,0},{12,0}},{{5,-7},{12,0},{5,7}}}
    }
    local function glyph(i,cx,cy)
        local unit=math.min(w/720,h/360)
        for _,path in ipairs(paths[i]) do
            for j=2,#path do
                local a,b=path[j-1],path[j]
                local steps=math.max(1,math.ceil(math.max(math.abs(b[1]-a[1]),math.abs(b[2]-a[2]))*unit))
                for k=0,steps do
                    local t=k/steps
                    local px=math.floor(X(cx)+(a[1]+(b[1]-a[1])*t)*unit)
                    local py=math.floor(Y(cy)+(a[2]+(b[2]-a[2])*t)*unit)
                    local thick=math.max(1,math.floor(unit*1.7))
                    bb:paintRect(px,py,thick,thick,B)
                end
            end
        end
    end
    for i=1,6 do
        local cx=222+(i-1)*65
        local radius=math.floor(math.min(w/720,h/360)*23)
        bb:paintCircle(X(cx),Y(239),radius,B,math.max(1,math.floor(w/720*1.5)))
        glyph(i,cx,239)
        if i==2 and self.bookmarked then
            local unit=math.min(w/720,h/360)
            for yy=-9,8 do
                local half=yy<=4 and 5 or math.max(0,9-yy)
                bb:paintRect(math.floor(X(cx)-half*unit),math.floor(Y(239)+yy*unit),math.max(1,math.floor(2*half*unit)),math.max(1,math.ceil(unit)),B)
            end
        end
    end
    bb:paintBorder(X(586),Y(216),X(114)-X(0),Y(46)-Y(0),math.max(1,math.floor(w/720*1.5)),B)
    glyph(7,607,239)
    label(T("Esci"),625,239,70,19,true)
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
    UI:setDirty(nil,"flashui",self.dimen)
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
    local action,quickReturn
    if self.home then
        if y<94 then
            local tab=math.min(7,math.floor(x/720*7)+1)
            if tab==1 then return true end
            if tab==3 then action=function() self.home:options() end
            else local indexes={[2]=1,[4]=2,[5]=3,[6]=4,[7]=5};action=function() r.menu:onShowMenu(indexes[tab]) end end
        elseif y>=120 and y<=250 then
            local i=math.min(6,math.floor(x/120)+1)
            local events={"ToggleWifi",nil,"ShowFlDialog","ToggleNightMode","RequestSuspend",nil}
            if i==2 then action=function() self.home:options() end
            elseif i==6 then action=function() self.home:options() end
            elseif events[i] then action=function() r:handleEvent(Event:new(events[i])) end end
        elseif y<300 then return true end
        self:close();if action then local ok,err=pcall(action);if not ok then log.warn("Kanso UI panel",err) end end;return true
    end
    if y<58 then
        local tab=math.min(8,math.floor(x/90)+1)
        if tab==1 then return true end
        if tab==7 then action=function() owner:returnToKanso() end
        else
            local index=tab-1
            action=function() r.menu:onShowMenu(index) end
        end
    elseif y>=210 and y<=275 and x>=190 then
        local i=x>=586 and 7 or math.floor((x-190)/65)+1
        local events={"ToggleWifi","ToggleBookmark","ShowFlDialog","ToggleNightMode","RequestSuspend","ShowConfigMenu"}
        if i==7 then action=function() owner:returnToKanso() end
        elseif events[i] then
            local ev=events[i]
            quickReturn=i~=5
            action=function() r:handleEvent(Event:new(ev)) end
        end
    elseif y<300 then return true end
    self:close()
    if action then
        local ok,err=pcall(action)
        if not ok then log.warn("Kanso panel action",err)
        elseif quickReturn and G_reader_settings:readSetting("kanso_quick_return") ~= false then
            -- Wait for native modal widgets to close; never reopen over another document.
            local document=r.document
            local attempts=0
            local function restore()
                if require("kansodata").disabled or not document or r.document~=document or owner.readingPanel then return end
                attempts=attempts+1
                if UI:getTopmostVisibleWidget()==r then owner:showReadingPanel()
                elseif attempts<1200 then UI:scheduleIn(0.25,restore) end
            end
            UI:nextTick(restore)
        end
    end
    return true
end
return Panel
