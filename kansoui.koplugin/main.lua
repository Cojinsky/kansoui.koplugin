local Nav=require("kansonav")
local L=require("kanso_i18n")
local T=L.t
-- SPDX-License-Identifier: GPL-3.0-only
local Device=require("device")
local Screen=Device.screen
local UI=require("ui/uimanager")
local Input=require("ui/widget/container/inputcontainer")
local Widget=require("ui/widget/container/widgetcontainer")
local Geom=require("ui/geometry")
local Range=require("ui/gesturerange")
local Info=require("ui/widget/infomessage")
local Dialog=require("ui/widget/buttondialog")
local BL=require("ui/widget/booklist")
local lfs=require("libs/libkoreader-lfs")
local log=require("logger")
local D=require("kansodata")
local draw=require("kansodraw")
local S=G_reader_settings
local K=Widget:extend{name="kansoui",is_doc_only=false}
local Home=Input:extend{covers_fullscreen=true,stop_events_propagation=true}
local function note(s) UI:show(Info:new{text=T(s)}) end
local function safe(f)
    local ok,e=pcall(f)
    if not ok then log.warn("Kanso",e); note("Operazione non disponibile. Controlla il plugin o il file selezionato.") end
end
local function menu(title,items)
    local dialog,rows=nil,{}
    for _,row in ipairs(items) do
        local cb=row[2]
        rows[#rows+1]={{text=row[1],callback=function() UI:close(dialog); safe(cb) end}}
    end
    dialog=Dialog:new{title=title,buttons=rows}
    UI:show(dialog)
end
local function exists(f,mode) return f and lfs.attributes(f,"mode")==mode end
function K:onDispatcherRegisterActions()
    require("dispatcher"):registerAction("kansoui_home",{category="none",event="KansoHome",title="Kanso UI · Home",filemanager=true})
end
function K:init()
    if self.ui.document then
        self.ui.menu:registerToMainMenu(self)
        self:installReaderMenus()
        return
    end
    self:onDispatcherRegisterActions()
    self.ui.menu:registerToMainMenu(self)
    local returning=D.returnHome
    D.returnHome=nil
    if not D.disabled and (returning or S:isTrue("kanso_auto")) then
        self.ui:registerPostInitCallback(function()
            UI:nextTick(function()
                if not D.disabled and require("apps/filemanager/filemanager").instance==self.ui and UI:getTopmostVisibleWidget()==self.ui then self:onKansoHome() end
            end)
        end)
    end
end
function K:onSaveSettings()
    if self.ui.document and self.ui.doc_settings then
        local ok,err=pcall(D.snapshot,self.ui)
        if not ok then log.warn("Kanso position",err) end
    end
end
function K:onCloseDocument()
    self:onSaveSettings()
    if D.disabled or not self.ui.document or S:isTrue("kanso_no_return") then return end
    D.returnHome=true
    UI:nextTick(function()
        if D.disabled or not D.returnHome then return end
        D.returnHome=nil
        local fm=require("apps/filemanager/filemanager").instance
        if fm and fm.kansoui and UI:getTopmostVisibleWidget()==fm then fm.kansoui:onKansoHome() end
    end)
end
local Event=require("ui/event")
function K:closeReaderMenus()
    if self.ui.menu and self.ui.menu.onCloseReaderMenu then self.ui.menu:onCloseReaderMenu() end
    self.ui:handleEvent(Event:new("CloseConfigMenu"))
end
function K:installReaderMenus()
    local native=self.ui.menu
    if not native or not native.onSwipeShowMenu then return end
    if D.disabled or self.nativeHooks then return end
    local owner=self
    self.nativeHooks={menu=native, values={onSwipeShowMenu=native.onSwipeShowMenu,onTapShowMenu=native.onTapShowMenu,onPressMenu=native.onPressMenu}}
    native.onSwipeShowMenu=function(n,ges)
        if ges and ges.direction=="south" then
            owner.ui:handleEvent(Event:new("HandledAsSwipe"))
            owner:showReadingPanel()
            return true
        end
    end
    native.onTapShowMenu=function()
        owner:showReadingPanel()
        return true
    end
    native.onPressMenu=function()
        owner:showReadingPanel()
        return true
    end
end
function K:restoreReaderMenus()
    local hooks=self.nativeHooks
    if not hooks then return end
    for _,key in ipairs({"onSwipeShowMenu","onTapShowMenu","onPressMenu"}) do
        hooks.menu[key]=hooks.values[key]
    end
    self.nativeHooks=nil
end
function K:closeKanso()
    D.disabled=true
    D.returnHome=nil
    if self.readingPanel then self.readingPanel:close() end
    self:restoreReaderMenus()
    if self.home then
        local native=self.ui.menu
        if native and native.onCloseFileManagerMenu then native:onCloseFileManagerMenu() end
        UI:close(self.home)
    end
end
function K:returnToKanso()
    local reader=self.ui
    if not reader.document or not reader.showFileManager then return end
    local file=reader.document.file
    self:closeReaderMenus()
    local suspended=false
    local ok,err=xpcall(function()
        if UI.setSuspendRepaints and (not UI.getSuspendRepaints or not UI:getSuspendRepaints()) then
            UI:setSuspendRepaints(true,3)
            suspended=true
        end
        self:onSaveSettings()
        reader:onClose(false)
        D.returnHome=true
        reader:showFileManager(file)
        local fm=require("apps/filemanager/filemanager").instance
        if fm and fm.kansoui then
            D.returnHome=nil
            fm.kansoui:onKansoHome()
        end
    end,debug.traceback)
    if suspended then UI:setSuspendRepaints(false) end
    UI:setDirty(nil,"flashui")
    if not ok then D.returnHome=nil;log.warn("Kanso return",err);note("Ritorno alla Home non riuscito.") end
end
function K:showReadingPanel()
    if D.disabled or self.readingPanel or not self.ui.document then return true end
    self:closeReaderMenus()
    local Panel=require("kansoreaderpanel")
    local panel=Panel:new{owner=self,reader=self.ui}
    self.readingPanel=panel
    UI:show(panel)
    UI:setDirty(panel,"flashui",panel.dimen)
    return true
end
function K:addToMainMenu(items)
    if self.ui.document then
        items.kansoui={text="Kanso UI · Lettura",sorting_hint="tools",callback=function()
            UI:nextTick(function() D.disabled=nil;self:installReaderMenus();self:showReadingPanel() end)
        end}
        return
    end
    items.kansoui={text="Kanso UI · Home",sorting_hint="tools",callback=function()
        UI:nextTick(function() self:onKansoHome() end)
    end}
end
local function kansoIcon()
    local dir=require("datastorage"):getDataDir().."/icons"
    lfs.mkdir(dir)
    local f=io.open(dir.."/kansoui.menu.svg","w")
    if f then f:write([=[<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><g fill="none" stroke="black" stroke-width="4"><path d="M7 25 Q24 25 30 43 M12 18 Q32 19 36 43 M31 29 Q40 12 53 12 M36 43 Q42 23 58 20 M5 48 Q32 38 59 48"/></g><circle cx="55" cy="56" r="3"/></svg>]=]);f:close() end
end
function K:onKansoHome()
    if self.ui.document or self.home then return end
    D.disabled=nil
    safe(function()
        local w=Home:new{owner=self,fm=self.ui}
        self.home=w
        UI:show(w)
        UI:nextTick(function()
            if not w.closed and self.home==w then w:queue() end
        end)
        w:startClock()
    end)
    return true
end
function Home:init()
    self.dimen=Geom:new{x=0,y=0,w=Screen:getWidth(),h=Screen:getHeight()}
    self.ges_events={}
    for _,g in ipairs({"tap","hold","swipe"}) do
        self.ges_events["Kanso"..g]={Range:new{ges=g,range=self.dimen}}
    end
    self.key_events={Back={{"Back"}},Next={{"RPgFwd"},{"LPgFwd"},{"PgFwd"}},Prev={{"RPgBack"},{"LPgBack"},{"PgBack"}}}
    D.coverCache=D.coverCache or {}
    D.coverAge=D.coverAge or {}
    self.cache=D.coverCache
    self.coverAge=D.coverAge
    self.coverClock=D.coverClock or 0
    self.quotes={}
    local f=io.open(self.owner.path.."/citazioni.txt","r")
    if f then
        for line in f:lines() do
            if line:find("%S") then self.quotes[#self.quotes+1]=line:gsub("\r","") end
        end
        f:close()
    end
    if #self.quotes==0 then self.quotes={"Un altro capitolo e poi spengo la luce."} end
    self.originalQuotes=self.quotes
    local custom=S:readSetting("kanso_quote_custom")
    if type(custom)=="table" and #custom>0 then self.quotes=custom end
    self:quoteNext()
    self:reload()
end
function Home:quoteNext()
    local i=(S:readSetting("kanso_quote",0)%#self.quotes)+1
    local q=self.quotes[i]
    self.quote,self.quoteAuthor=q:match("^(.-) | (.+)$")
    if not self.quote then self.quote=q;self.quoteAuthor=nil end
    S:saveSetting("kanso_quote",i)
end
-- Strip the publisher suffix only after a volume number. Keep the actual path.
local function displayStem(name)
    local stem=name:gsub("%.[^%.]+$",""):gsub("_"," "):gsub("%s+"," ")
    local core=stem:match("^(.-%s%d%d?%d?)%s+[Bb][Aa][Oo]%f[%A]")
    return core or (stem:gsub("%s+%[[Aa]%d+%]$",""):gsub("%s+RCS %d%d%d%d %d%d %d%d c2c$",""):gsub("%s+RCS %d%d%d%d %d%d %d%d$",""))
end

function Home:loadBook(item)
    item.title=displayStem(item.name)
    item.line1="Da iniziare"
    item.r,item.line2,item.pages,item.completed=nil,nil,nil,false
    if item.dir then item.title=item.name;return end
    pcall(function()
        if BL.hasBookBeenOpened(item.path) then
            local s=BL.getDocSettings(item.path)
            local props=s:readSetting("doc_props") or {}
            if props.title and props.title~="" then item.title=props.title end
            item.author=props.authors
            item.r,item.line1,item.line2,item.pages=D.read(s)
            local summary=s:readSetting("summary")
            item.completed=type(summary)=="table" and summary.status=="complete"
        end
    end)
    local title,author=require("kansotitles").resolve(item.name,item.title,self.fm.bookinfoit,item.path)
    item.title=title
    if author then item.author=author end
end
function Home:updateWifi()
    pcall(function()
        if Device:hasWifiToggle() then self.wifi=require("ui/network/manager"):isWifiOn() or false end
    end)
end
function Home:startClock()
    if self.clockTick then UI:unschedule(self.clockTick) end
    self.clockTick=function()
        if self.closed or self.sleeping then return end
        if UI:getTopmostVisibleWidget()==self then
            self:updateWifi()
            local d=self.dimen
            UI:setDirty(self,"ui",Geom:new{x=0,y=0,w=d.w,h=math.ceil(d.h*0.065)})
        end
        UI:scheduleIn(60-tonumber(os.date("%S")),self.clockTick)
    end
    UI:scheduleIn(60-tonumber(os.date("%S")),self.clockTick)
    if self.wifiTick then UI:unschedule(self.wifiTick) end
    self.wifiTick=function()
        if self.closed or self.sleeping then return end
        if UI:getTopmostVisibleWidget()==self then
            local old=self.wifi
            self:updateWifi()
            if old~=self.wifi then
                local d=self.dimen
                UI:setDirty(self,"ui",Geom:new{x=0,y=0,w=d.w,h=math.ceil(d.h*.065)})
            end
        end
        UI:scheduleIn(1,self.wifiTick)
    end
    UI:scheduleIn(1,self.wifiTick)
end
function Home:onSuspend()
    self.sleeping=true
    if self.wifiTick then UI:unschedule(self.wifiTick) end
    if self.clockTick then UI:unschedule(self.clockTick) end
    if not self.closed and UI:getTopmostVisibleWidget()==self then UI:setDirty(self,"ui") end
end
function Home:onResume()
    if not self.closed then
        self.sleeping=false
        self:startClock()
        self:updateWifi()
        UI:setDirty(self,"ui")
    end
end
local function sortShelves(shelves,path)
    local orders=S:readSetting("kanso_shelf_orders",{})
    local rank={}
    for i,name in ipairs(orders[path] or {}) do rank[name]=i end
    local defaults={libri=1,manga=2,fumetti=3,comics=4,pdf=5}
    table.sort(shelves,function(a,b)
        local x,y=a.name:lower(),b.name:lower()
        local i,j=rank[a.name],rank[b.name]
        if i or j then return i~=nil and (j==nil or i<j) end
        local p,q=defaults[x] or 6,defaults[y] or 6
        if p~=q then return p<q end
        if x==y then return a.name<b.name end
        return x<y
    end)
end

function Home:showOrder(title,rows,save)
    local parent=self.dockPanel
    local panel=Nav.child(parent,{id=6,title=title,rows=rows,ordering=true,save=save})
    self.dockPanel=panel
    self:refreshPanel()
end
function Home:sortShelves()
    if #self.shelves<2 then return note("Servono almeno due scaffali da riordinare.") end
    local rows,root={},self.root
    for i,shelf in ipairs(self.shelves) do rows[i]={shelf.name} end
    self:showOrder("Ordina scaffali",rows,function()
        local orders=S:readSetting("kanso_shelf_orders",{})
        local names={}
        for i,row in ipairs(rows) do names[i]=row[1] end
        orders[root]=names
        S:saveSetting("kanso_shelf_orders",orders);S:flush()
        if not self.closed and self.root==root then self:reload() end
    end)
end

function Home:reload()
    self.dockPanel=nil
    self.library=nil
    self.historyView=nil
    self:updateWifi()
    local path=S:readSetting("kanso_root") or S:readSetting("home_dir")
    if not S:readSetting("kanso_root") and exists("/mnt/us/libri","directory") and (not path or path=="/mnt/us" or path=="/mnt/us/documents") then path="/mnt/us/libri" end
    if not exists(path,"directory") then
        path=self.fm.file_chooser.path
    end
    self.root=path
    self.shelves=D.list(lfs,path,true)
    local seen={}
    for _,v in ipairs(self.shelves) do seen[v.path]=true end
    for _,p in ipairs(S:readSetting("kanso_extra_roots",{})) do if p~=path and not seen[p] and exists(p,"directory") then self.shelves[#self.shelves+1]={path=p,name=p:match("[^/]+$"),dir=true};seen[p]=true end end
    sortShelves(self.shelves,path)
    local wanted=S:readSetting("kanso_shelf","Manga")
    self.tab=1
    for i,v in ipairs(self.shelves) do if v.name==wanted then self.tab=i end end
    if self.hero and self.hero.kansoBook then self.hero.kansoBook.buffer:free();self.hero.kansoBook=nil end
    self.hero=nil
    local last=S:readSetting("lastfile")
    if exists(last,"file") then
        self.hero={path=last,name=last:match("[^/]+$")}
        self:loadBook(self.hero)
        if not self.hero.author and D.safeAutoCover(last) then
            pcall(function()
                local props=self.fm.bookinfo:getDocProps(last,nil,true)
                self.hero.author=props.authors
                if props.title and props.title~="" then self.hero.title=require("kansotitles").resolve(self.hero.name,props.title,self.fm.bookinfoit,last) end
            end)
        end
    end
    self:selectTab(self.tab)
end
-- Series are virtual. Never change names, paths or KOReader sidecars.
local function volumeName(name)
    local stem=displayStem(name)
    stem=stem:gsub("%s*%(%d%d%d%d%)%s*$",""):gsub("(%d+)%s+[Dd][Ii]%s+%d+$","%1")
    local title,num=stem:match("^(.-)[ .%-#]+(%d+)%s*$")
    if not title then title,num=stem:match("^(.-)%s+[Vv][Oo][Ll]%.?(%d+)$") end
    if not title then title,num=stem:match("^(.-)%s*%[(%d+)%]$") end
    if not title then title,num=stem:match("^(.-)%s*%((%d+)%)$") end
    if not title then title,num=stem:match("^(.-)%s+[Vv]%.?(%d+)$") end
    if not title then
        local prefix,n=stem:match("^(.-)[ .%-]+(%d+)%s*%-%s*(.+)$")
        if prefix then title,num=prefix,n end
    end
    if not title or #num>3 then return end
    title=title:gsub("[ .%-]+$",""):gsub("%s+[Vv][Oo][Ll][Uu][Mm][Ee]$","")
        :gsub("%s+[Vv][Oo][Ll]$",""):gsub("%s+[Nn]$",""):gsub("[ .%-]+$","")
    if title~="" then return title,tonumber(num) end
end

local function volumeLess(a,b)
    if a.number and b.number and a.number~=b.number then return a.number<b.number end
    if (a.number==nil)~=(b.number==nil) then return a.number~=nil end
    return a.name<b.name
end

local function groupSeries(files)
    local groups,keys,out={},{},{}
    for _,v in ipairs(files) do
        if not v.dir then
            local title,n=volumeName(v.name)
            if title then
                local key=title:lower()
                local g=groups[key] or {title=title,volumes={},numbers={}}
                groups[key],keys[v]=g,key
                if g.numbers[n] then g.ambiguous=true end
                g.numbers[n],v.number=true,n
                table.insert(g.volumes,v)
            end
        end
    end
    for _,v in ipairs(files) do
        local g=groups[keys[v]]
        if not g or g.ambiguous or #g.volumes<2 then
            table.insert(out,v)
        elseif not g.added then
            table.sort(g.volumes,volumeLess)
            table.insert(out,{title=g.title,name=g.title,volumes=g.volumes})
            g.added=true
        end
    end
    return out
end

local function folderSeries(v)
    if not v.dir or v.volumes then return end
    local files,ok=D.list(lfs,v.path,false)
    if not ok or #files==0 then return end
    for _,file in ipairs(files) do
        if file.dir then return end -- preserve access to nested folders
        local _,number=volumeName(file.name)
        local issue=displayStem(file.name):match("^.-%s+(%d%d?%d?)%s+%S")
        file.number=number or tonumber(issue) or tonumber(file.name:match("^(%d%d?%d?)%D"))
    end
    table.sort(files,volumeLess)
    v.volumes=files
end

-- Keep the shelf and its page intact behind a modal layer.
function Home:enterSeries(v)
    local total=#v.volumes
    if total==0 then return end
    local rows=math.min(3,math.ceil(total/3))
    local height=90+rows*218+70
    self.popup={group=v,page=0,pages=math.ceil(total/9),
        x=108,y=(930-height)/2,w=504,h=height}
    self:seriesPage(1)
end

function Home:seriesPage(n)
    local p=self.popup
    if not p or n==p.page or n<1 or n>p.pages then return end
    p.page,p.cells=n,{}
    for i=0,8 do
        local index=(n-1)*9+i+1
        local src=p.group.volumes[index]
        if not src then break end
        local book={name=src.name,path=src.path}
        self:loadBook(book)
        local title=book.title
        p.cells[i+1]={x=p.x+21+158*(i%3),y=p.y+90+218*math.floor(i/3),
            w=146,h=201,book=book,title=title}
    end
    self:refresh(true)
end

function Home:leaveSeries()
    self.popup=nil
    self:refresh(true)
end

function Home:seriesTouch(x,y,hold)
    local p=self.popup
    local dx,dy=x-p.x,y-p.y
    if dx<0 or dx>=p.w or dy<0 or dy>=p.h or (dx>=p.w-74 and dy<80) then
        self:leaveSeries()
    elseif dy>=p.h-70 then
        if dx<155 then self:seriesPage(p.page-1)
        elseif dx>p.w-155 then self:seriesPage(p.page+1) end
    else
        for _,cell in ipairs(p.cells) do
            if x>=cell.x and x<cell.x+cell.w and y>=cell.y and y<cell.y+cell.h then
                if not hold then self.popup=nil end
                self:open(cell.book,hold)
                return
            end
        end
    end
end

-- Read only visible series, in short cancellable batches.
function Home:countSeries(rev)
    local pending={}
    for _,v in ipairs(self.visible) do
        if v.volumes and v.finished==nil then pending[#pending+1]=v end
    end
    local k,idx,done,unknown=1,1,0,false
    local function step()
        if self.closed or rev~=self.rev then return end
        for _=1,8 do
            local v=pending[k]
            if not v then break end
            local ok,status=pcall(BL.getBookStatus,v.volumes[idx].path)
            if not ok or not status then unknown=true
            elseif status=="complete" then done=done+1 end
            idx=idx+1
            if idx>#v.volumes then
                v.finished=unknown and "?" or done
                k,idx,done,unknown=k+1,1,0,false
            end
        end
        if pending[k] then UI:scheduleIn(.04,step) else self:backgroundDone(rev,"counts") end
    end
    if #pending>0 then UI:scheduleIn(.03,step) else self:backgroundDone(rev,"counts",true) end
end
function Home:selectTab(i)
    self.popup=nil
    self.tab=i
    local tab=self.shelves[i]
    self.folder=tab and tab.path or self.root
    if tab then S:saveSetting("kanso_shelf",tab.name) end
    self.items,self.ok=D.list(lfs,self.folder,false)
    self.items=groupSeries(self.items)
    self:page(1)
end
function Home:page(n,letter)
    self.selectedLetter=letter
    local per=self.historyView and 9 or (self.library and 6 or 4)
    self.pages=math.max(1,math.ceil(#self.items/per))
    self.num=(n-1)%self.pages+1
    self.visible={}
    for j=1,per do
        local v=self.items[(self.num-1)*per+j]
        if v then
            folderSeries(v)
            if v.volumes then
                v.title=v.name
                v.cover=v.volumes[1]
                v.cover.title=v.title
            else
                self:loadBook(v)
            end
            if self.library then v.title=require("kansolibrary").cleanTitle(v.title or v.name) end
            self.visible[j]=v
        end
    end
    self:refresh(true)
end
function Home:refresh(clean)
    if self.owner.home==self then
        self.cleanRevision=clean and ((self.rev or 0)+1) or nil
        if clean then self:doubleRefresh() else UI:setDirty(self,"ui") end
        self:queue()
    end
end
-- Independent, coalesced partial updates; never wait for series counts.
function Home:backgroundPaint(rev,kind)
    if self.closed or rev~=self.rev then return end
    self.paintPending=self.paintPending or {}
    if self.paintPending[kind]==rev then return end
    self.paintPending[kind]=rev
    UI:scheduleIn(.12,function()
        if self.closed or rev~=self.rev then return end
        self.paintPending[kind]=nil
        if self.sleeping or self.dockPanel or self.topQuick or UI:getTopmostVisibleWidget()~=self then return end
        local d=self.dimen
        local y=self.library and 100/930 or (kind=="counts" and 550/930 or 150/930)
        local bottom=835/930
        if self.popup then y=math.min(y,self.popup.y/930);bottom=math.max(bottom,(self.popup.y+self.popup.h+8)/930) end
        UI:setDirty(self,"flashui",Geom:new{x=0,y=math.floor(d.h*y),w=d.w,h=math.ceil(d.h*(bottom-y))})
    end)
end
function Home:backgroundDone(rev,kind,unchanged)
    if self.closed or rev~=self.rev then return end
    if not unchanged then self:backgroundPaint(rev,kind) end
end
function Home:queue()
    self.rev=(self.rev or 0)+1
    local rev=self.rev
    self.coverBatchChanged=false
    local todo,keep={},{}
    local function add(v)
        if not v or v.dir or keep[v.path] then return end
        keep[v.path]=true
        if self.cache[v.path]==nil and D.safeAutoCover(v.path) then todo[#todo+1]=v.path end
    end
    add(self.hero)
    if self.popup then
        for _,cell in ipairs(self.popup.cells) do add(cell.book) end
    end
    for _,v in ipairs(self.visible) do add(v.cover or v) end
    if self.historyView then
        local nextPage=self.num%self.pages+1
        for i=(nextPage-1)*9+1,math.min(nextPage*9,#self.items) do add(self.items[i]) end
    end
    -- Start counts only after visible cover extraction completes.
    -- Retain a bounded working set across tabs; never evict visible covers.
    self.coverAge=self.coverAge or {}
    self.coverClock=(self.coverClock or 0)+1
    D.coverClock=self.coverClock
    for path in pairs(keep) do self.coverAge[path]=self.coverClock end
    local function trim()
        local count,oldest,age=0,nil,math.huge
        for path in pairs(self.cache) do
            count=count+1
            if not keep[path] and (self.coverAge[path] or 0)<age then
                oldest,age=path,self.coverAge[path] or 0
            end
        end
        if count>24 and oldest then
            local b=self.cache[oldest];if b then b:free() end
            self.cache[oldest]=nil;self.coverAge[oldest]=nil
            return true
        end
    end
    while trim() do end
    if S:isTrue("kanso_text") then self:countSeries(rev);return end
    local function finish()
        if self.cleanRevision==rev and self.coverBatchChanged then
            self:backgroundPaint(rev,"covers")
        end
        self:countSeries(rev)
        if self.historyView then return end
        -- Warm at most one additional volume per idle shelf, without repainting.
        if self.popup then return end
        local candidate
        for _,v in ipairs(self.visible) do
            if v.volumes then
                for i=2,#v.volumes do
                    local path=v.volumes[i].path
                    if not keep[path] and self.cache[path]==nil and D.safeAutoCover(path) then candidate=path;break end
                end
            end
            if candidate then break end
        end
        if not candidate then return end
        UI:scheduleIn(2,function()
            if self.closed or self.sleeping or rev~=self.rev or UI:getTopmostVisibleWidget()~=self or self.cache[candidate]~=nil then return end
            local ok,b=pcall(function()
                local w=math.floor(self.dimen.w*.26)
                return require("kansocovercache").get(candidate,w,math.floor(w*1.35),function() return self.fm.bookinfo:getCoverImage(nil,candidate) end)
            end)
            if ok and b then self.cache[candidate]=b;self.coverAge[candidate]=self.coverClock;while trim() do end end
        end)
    end
    local function batch()
        if self.closed or rev~=self.rev then return end
        local path=table.remove(todo,1)
        if not path then finish();return end
        if self.cache[path]==nil then
            local ok,b=pcall(function()
                local w=math.floor(self.dimen.w*0.26)
                return require("kansocovercache").get(path,w,math.floor(w*1.35),function()
                    return self.fm.bookinfo:getCoverImage(nil,path)
                end)
            end)
            self.cache[path]=ok and b or nil
            if ok and b then
                self.coverBatchChanged=true
                if self.cleanRevision~=rev then self:backgroundPaint(rev,"covers") end
            else log.warn("Kanso cover unavailable",path,b) end
            while trim() do end
        end
        if #todo>0 then UI:scheduleIn(0.03,batch) else finish() end
    end
    if #todo>0 then UI:scheduleIn(0.03,batch) else finish() end
end
function Home:onCloseWidget()
    self.closed=true
    if self.wifiTick then UI:unschedule(self.wifiTick);self.wifiTick=nil end
    if self.clockTick then UI:unschedule(self.clockTick);self.clockTick=nil end
    if self.owner.home==self then self.owner.home=nil end
    if self.hero and self.hero.kansoBook then self.hero.kansoBook.buffer:free();self.hero.kansoBook=nil end
    UI:setDirty(nil,"ui")
end
function Home:onBack()
    if self.topQuick and not self.dockPanel then self.topQuick=nil;self:refreshPanel();return true end
    if self.dockPanel then self:closeDockPanel() elseif self.popup then self:leaveSeries() elseif self.library then self:reload() else UI:close(self) end
    return true
end
function Home:onHome() return self:onBack() end
function Home:onSetDimensions() if not self.closed then UI:close(self) end end
function Home:turn(delta)
    if self.dockPanel or self.topQuick then return true end
    if self.popup then self:seriesPage(self.popup.page+delta)
    else self:page(self.num+delta) end
    return true
end
function Home:onNext() return self:turn(1) end
function Home:onPrev() return self:turn(-1) end
function Home:browse(path)
    self:onBack()
    if exists(path,"directory") then self.fm.file_chooser:changeToPath(path) end
end
function Home:open(v,info)
    if not v then self:showLibrary();return end
    if v.volumes then self:enterSeries(v);return end
    if v.dir then self:browse(v.path);return end
    if not exists(v.path,"file") then self:reload();return end
    if info then
        local bit=self.fm.bookinfoit
        if bit and bit.open then bit:open(v.path) else self.fm.bookinfo:show(v.path) end
    else
        local path=v.path
        UI:close(self)
        UI:nextTick(function()
            local Reader=require("apps/reader/readerui")
            Reader:showReader(path)
            local function clean(attempt)
                local reader=Reader.instance
                if reader and reader.document and UI:getTopmostVisibleWidget()==reader then
                    pcall(require("kansofonts").apply,reader)
                    UI:setDirty("all","full")
                    -- Avoid a delayed full refresh during the first physical page turns.
                elseif attempt<20 then
                    UI:scheduleIn(.25,function() clean(attempt+1) end)
                end
            end
            UI:nextTick(function() clean(1) end)
        end)
    end
end
function Home:showHistory()
    self.dockPanel=nil;self.popup=nil;self.library=true;self.historyView=true
    self.items={};self.libraryIndex=nil
    local seen={}
    for _,entry in ipairs(require("readhistory").hist or {}) do
        local path=entry.file
        if path and not seen[path] and exists(path,"file") then
            seen[path]=true
            self.items[#self.items+1]={path=path,name=path:match("[^/]+$")}
        end
    end
    self:page(1)
end
function Home:showLibrary()
    self.historyView=nil
    -- Kanso UI first: all library entry points share this integrated view.
    self.dockPanel=nil
    self.popup=nil
    self.library=true
    local lib=require("kansolibrary")
    self.items=lib.collect(D,lfs,self.root)
    local seen={}
    for _,v in ipairs(self.items) do seen[v.path]=true end
    for _,path in ipairs(S:readSetting("kanso_extra_roots",{})) do
        if exists(path,"directory") then for _,v in ipairs(lib.collect(D,lfs,path)) do if not seen[v.path] then self.items[#self.items+1]=v;seen[v.path]=true end end end
    end
    for _,v in ipairs(self.items) do self:loadBook(v) end
    self.libraryIndex=lib.index(self.items)
    self:page(1)
end
function Home:doubleRefresh()
    self.flashSequence=(self.flashSequence or 0)+1
    local seq=self.flashSequence
    UI:setDirty(self,"full")
    UI:scheduleIn(.35,function()
        if self.closed or self.flashSequence~=seq or self.sleeping or UI:getTopmostVisibleWidget()~=self then return end
        UI:setDirty(self,"full")
    end)
end
function Home:refreshPanel()
    self.touchRegions={}
    self.panelPainted=nil
    self:doubleRefresh()
end
function Home:closeDockPanel()
    local panel=self.dockPanel
    if panel and panel.dropdown then panel.dropdown=nil else self.dockPanel=Nav.parent(panel) end
    self:refreshPanel()
end
function Home:showDockPanel(id,title,rows)
    self.popup=nil
    self.dockPanel={id=id,title=title,rows=rows}
    self:refreshPanel()
end
function Home:statsPanel()
    self:showDockPanel(5,"Statistiche",{{"Statistiche di lettura",function()
        if self.fm.statistics then self.fm.statistics:onShowTimeRange() else note("Attiva Statistiche di lettura in KOReader.") end
    end}})
end
function Home:rss()
    local rss=self.fm.newsdownloader or self.fm.news_downloader
    if not rss then note("Attiva News Downloader nel gestore plugin di KOReader e riavvia.");return end
    rss:lazyInitialization()
    self:showDockPanel(3,"RSS · Notizie",{
        {"Leggi gli articoli scaricati",function() self:browse(rss.download_dir) end},
        {"Aggiorna i feed",function() require("ui/network/manager"):runWhenOnline(function() rss:loadConfigAndProcessFeedsWithUI() end) end},
        {"Gestisci le fonti",function() require("ui/trapper"):wrap(function() rss:viewFeedList() end) end}})
end
function Home:transfer()
    local rows={{"Apri la libreria",function() self:showLibrary() end}}
    if self.fm.calibre then rows[#rows+1]={"Connetti a Calibre",function() self:onBack();self.fm.calibre:onStartWirelessConnection() end} end
    local ls=self.fm.localsend
    if ls and ls.onToggleLocalSend then
        rows[#rows+1]={"LocalSend · Attiva / disattiva ricezione",function() self:onBack();ls:onToggleLocalSend() end}
    end
    if ls and ls.onShowLocalSendFileSendFlow then
        rows[#rows+1]={"LocalSend · Invia file",function() self:onBack();ls:onShowLocalSendFileSendFlow() end}
    end
    local kf=self.fm.kindlefetch or self.fm.KindleFetch
    if kf and kf.onKindleFetch then
        rows[#rows+1]={"KindleFetch · Cerca",function() self:onBack();kf:onKindleFetch() end}
    end
    rows[#rows+1]={"Torna a KOReader",function() self:onBack() end}
    self:showDockPanel(4,"Trasferisci",rows)
end
function Home:chooseOption(row,after)
    local chooser=require("kansuchoice")
    chooser.show(UI,Dialog,row.choice,function(value)
        row.choice.set(value)
        S:flush()
        if self.closed then return end
        if after then after() end
    end)
end
function Home:folderRefresh(parent,library)
    self.rev=(self.rev or 0)+1
    log.info("Kanso folder refresh",S:readSetting("kanso_root"))
    self:reload()
    if library then self:showLibrary() end
    if parent and parent.folderManager then
        self.dockPanel=Nav.parent(parent)
        self:manageFolders()
    else
        self.dockPanel=parent
        self:refreshPanel()
    end
end
function Home:folderInput(title,value,callback)
    local dialog
    dialog=require("ui/widget/inputdialog"):new{title=T(title),input=value or "",buttons={{{text=T("Annulla"),callback=function() UI:close(dialog) end},{text=T("Salva"),callback=function()
        local name=dialog:getInputText()
        UI:close(dialog)
        if name=="" or name=="." or name==".." or name:find("/",1,true) or name:find("%c") or name:match("^%.") then note("Nome cartella non valido");return end
        safe(function() callback(name) end)
    end}}}}
    UI:show(dialog);dialog:onShowKeyboard()
end
function Home:folderPanel(path,page,parent,mode)
    parent=parent or self.dockPanel
    mode=mode or "root"
    local library=self.library
    if not exists(path,"directory") then note("Cartella non accessibile");return end
    local dirs=D.list(lfs,path,true)
    local count=math.max(1,math.ceil(#dirs/7))
    page=math.max(1,math.min(page or 1,count))
    local rows={{path,function() end,raw=true}}
    local up=path:gsub("/+$",""):match("^(.*)/[^/]+$")
    if up and path~="/mnt/us" then if up=="" then up="/" end;rows[#rows+1]={"Cartella superiore",function() self:folderPanel(up,1,parent,mode) end,up=true} end
    for i=(page-1)*7+1,math.min(page*7,#dirs) do
        local v=dirs[i]
        local target=v.path
        rows[#rows+1]={v.name,function() self:folderPanel(target,1,parent,mode) end,raw=true}
    end
    self.dockPanel=Nav.child(parent,{id=library and 2 or 6,title=mode=="add" and "Aggiungi cartella" or "Cartella degli scaffali",rows=rows,folder=true,page=page,pages=count,turnPage=function(delta) self:folderPanel(path,page+delta,parent,mode) end,save=function()
        if not exists(path,"directory") then note("Cartella non accessibile");return end
        if mode=="add" then
            local extra=S:readSetting("kanso_extra_roots",{})
            if path==self.root then return end
            for _,p in ipairs(extra) do if p==path then return end end
            extra[#extra+1]=path;S:saveSetting("kanso_extra_roots",extra)
        else S:saveSetting("kanso_root",path) end
        S:flush();self:folderRefresh(parent,library)
    end})
    self:refreshPanel()
end
function Home:manageFolders()
    local parent=self.dockPanel
    local library=self.library
    local rows={{"Cartella principale: "..self.root,function() self:folderPanel(self.root,1,self.dockPanel) end,raw=true},
        {"Crea cartella",function() self:folderInput("Crea cartella","",function(name)
            local target=self.root:gsub("/+$","").."/"..name
            if lfs.attributes(target) or not lfs.mkdir(target) then note("Impossibile creare la cartella");return end
            self:folderRefresh(parent,library);self:manageFolders()
        end) end},
        {"Aggiungi cartella",function() self:folderPanel(self.root,1,self.dockPanel,"add") end},
        {"Ordina scaffali",function() self:sortShelves() end},
        {"Rimuovi cartella aggiuntiva",function()
            local current=self.dockPanel
            local list={}
            for _,p in ipairs(S:readSetting("kanso_extra_roots",{})) do
                local path=p
                list[#list+1]={path,function()
                    local extra={}
                    for _,v in ipairs(S:readSetting("kanso_extra_roots",{})) do if v~=path then extra[#extra+1]=v end end
                    S:saveSetting("kanso_extra_roots",extra);S:flush()
                    self:folderRefresh(parent,library);self:manageFolders()
                end,raw=true}
            end
            if #list==0 then note("Nessuna cartella aggiuntiva");return end
            self.dockPanel=Nav.child(current,{id=2,title="Rimuovi cartella aggiuntiva",rows=list,folder=true})
            self:refreshPanel()
        end}}
    self.dockPanel=Nav.child(parent,{id=2,title="Gestione cartelle",rows=rows,folder=true,folderManager=true})
    self:refreshPanel()
end
function Home:quoteSearch()
    local parent=self.dockPanel
    local lang=S:readSetting("kanso_quote_language","it")
    local function show()
        local rows={require("kansuchoice").row("Lingua citazioni",lang,{{"it","Italiano"},{"en","English"}},function(v) lang=v;S:saveSetting("kanso_quote_language",v) end),
            {"Cerca autore o argomento…",function()
                local dialog
                dialog=require("ui/widget/inputdialog"):new{title=T("Cerca autore o argomento…"),input="",buttons={{{text=T("Annulla"),callback=function() UI:close(dialog) end},{text=T("Cerca"),callback=function()
                    local query=dialog:getInputText():lower();UI:close(dialog)
                    local found=require("kansoquotes").search(query,lang)
                    if #found==0 then note("Nessuna citazione locale trovata.");return end
                    S:saveSetting("kanso_quote_custom",found);S:flush();self.quotes=found;self:quoteNext();self.dockPanel=parent;self:refreshPanel()
                end}}}};UI:show(dialog);dialog:onShowKeyboard()
            end}, {"Ripristina citazioni originali",function() S:delSetting("kanso_quote_custom");S:flush();self.quotes=self.originalQuotes;self:quoteNext();self.dockPanel=parent;self:refreshPanel() end}}
        self.dockPanel=Nav.child(parent,{id=6,title="Ricerca citazioni",rows=rows,quoteSearch=true,rebuild=show});self:refreshPanel()
    end
    show()
end
function Home:fontPanel()
    local parent=self.dockPanel
    local fonts=require("kansofonts")
    local function picker(kind,title,root,page)
        local list=fonts.list()
        local pages=math.max(1,math.ceil(#list/8))
        page=math.max(1,math.min(page or 1,pages))
        local opts={}
        for i=(page-1)*8+1,math.min(page*8,#list) do opts[#opts+1]={list[i],list[i]} end
        local key=kind=="ui" and "kanso_ui_font" or "kanso_read_font"
        local function rebuild() picker(kind,title,root,page) end
        local rows={require("kansuchoice").row(title,S:readSetting(key,"Predefinito"),opts,function(v) fonts.select(kind,v) end)}
        self.dockPanel=Nav.child(root,{id=6,title=title,rows=rows,quoteSearch=true,rebuild=rebuild,pager=true,page=page,pages=pages,turnPage=function(delta) picker(kind,title,root,page+delta) end})
        self:refreshPanel()
    end
    local root
    root=Nav.child(parent,{id=6,title="Font",quoteSearch=true,rows={
        {"Font di sistema Kanso UI",function() picker("ui","Font di sistema Kanso UI",root,1) end},
        {"Font di lettura",function() picker("read","Font di lettura",root,1) end}
    }})
    self.dockPanel=root;self:refreshPanel()
end
function Home:optionRows()
    local function yesno(title,k,invert)
        local active=S:isTrue(k)
        if k=="kanso_smart_titles_disabled" then active=S:readSetting("kanso_smart_titles",true)==false end
        if invert then active=not active end
        return require("kansuchoice").row(title,active and "Sì" or "No",{{"Sì","Sì"},{"No","No"}},function(value)
            local enabled=value=="Sì"
            if invert then enabled=not enabled end
            if k=="kanso_smart_titles_disabled" then S:saveSetting("kanso_smart_titles",not enabled) else S:saveSetting(k,enabled) end
            if k=="kanso_text" then self:refresh() end
        end)
    end
    return {
        {"Chiudi Kanso UI",function() self.owner:closeKanso() end},
        require("kansuchoice").row("Lingua",S:readSetting("kanso_language","it")=="en" and "English" or "Italiano",{{"Italiano","Italiano"},{"English","English"}},function(value) S:saveSetting("kanso_language",value=="English" and "en" or "it") end),
        {"Font",function() self:fontPanel() end},
        yesno("Normalizzazione titoli","kanso_smart_titles_disabled",true),
        require("kansuchoice").row("Priorità BookInfo IT",S:readSetting("kanso_title_bookinfo",true) and "Sì" or "No",{{"Sì","Sì"},{"No","No"}},function(value) S:saveSetting("kanso_title_bookinfo",value=="Sì") end),
        {"Aggiorna titoli",function() self:reload() end},
        {"Nome nel saluto",function()
            local d
            d=require("ui/widget/inputdialog"):new{title=T("Il tuo nome"),input=S:readSetting("kanso_name",""),
                buttons={{{text=T("Annulla"),callback=function() UI:close(d) end},
                    {text=T("Salva"),callback=function()
                        local name=d:getInputText()
                        if name:find("%S") then S:saveSetting("kanso_name",name) end
                        UI:close(d);self:refresh()
                    end}}}}
            UI:show(d);d:onShowKeyboard()
        end},
        {"Cartella degli scaffali",function() self:folderPanel(self.root) end},
        yesno("Avvio nel gestore file","kanso_auto"),
        yesno("Home alla chiusura del libro","kanso_no_return",true),
        yesno("Solo testo","kanso_text"),
        {"Ricerca citazioni…",function() self:quoteSearch() end},
        {"Citazioni preferite",function()
            local t={}
            for q in pairs(S:readSetting("kanso_stars",{})) do t[#t+1]=q end
            table.sort(t);note(#t>0 and table.concat(t,"\n\n") or "Tocca il segnalibro per salvare una frase.")
        end},
        {"Ordina scaffali",function() self:sortShelves() end},
        require("kansuchoice").row("Progressi Libreria",S:readSetting("kanso_library_progress","Pagine"),
            {{"Pagine","Pagine"},{"Barra","Barra"},{"Percentuale","Percentuale"}},
            function(value) S:saveSetting("kanso_library_progress",value) end),
        require("kansuchoice").row("Numero massimo icone Dock",tostring(require("kansolibrary").dockLimit()),
            {{"3","3"},{"4","4"},{"5","5"},{"6","6"},{"7","7"}},function(value) S:saveSetting("kanso_dock_limit",tonumber(value)) end),
        {"Ordina Dock…",function()
            local rows={}
            local lib=require("kansolibrary")
            for i,v in ipairs(lib.dock(true)) do if v.id~=1 then rows[#rows+1]={v.name,id=v.id} end end
            self:showOrder("Ordina Dock",rows,function()
                local order={1};for _,v in ipairs(rows) do order[#order+1]=v.id end
                S:saveSetting("kanso_dock_order",order);S:flush();self:refresh(true)
            end)
        end},
        {"Aggiorna scaffali",function()
            for _,b in pairs(self.cache) do if b then b:free() end end
            self.cache={};self.coverAge={};D.coverCache=self.cache;D.coverAge=self.coverAge;require("kansocovercache").clear();self:reload()
        end},
    }
end
function Home:options()
    local rows=self:optionRows()
    local ok,meta=pcall(dofile,self.owner.path.."/_meta.lua")
    local version=ok and type(meta)=="table" and meta.version or "versione non disponibile"
    self:showDockPanel(6,"Opzioni · "..version,rows)
end
function Home:touch(g,hold)
    local px,py=g.pos.x,g.pos.y
    if self.topQuick and not self.dockPanel then return self:quickTouch(px*720/self.dimen.w,py*930/self.dimen.h) end
    if self.dockPanel and self.panelPainted~=self.dockPanel then return true end
    if self.popup and not self.dockPanel then return self:seriesTouch(px*720/self.dimen.w,py*930/self.dimen.h,hold) end
    local region
    for _,r in ipairs(self.touchRegions or {}) do
        if px>=r.x and px<r.x+r.w and py>=r.y and py<r.y+r.h then region=r;break end
    end
    local panel=self.dockPanel
    if panel and panel.dropdown then
        local row=panel.rows[panel.dropdown]
        panel.dropdown=nil
        if region and region.action=="dropdownChoice" and row and row.choice then
            local option=row.choice.options[region.index]
            if option then
                row.choice.set(option[1]);S:flush()
                if panel.rebuild then panel.rebuild();return end
                panel.rows=self:optionRows()
                self.dockPanel=panel
            end
        end
        self:refreshPanel()
        return
    end
    if not region then return end
    local action,i=region.action,region.index
    if self.dockPanel then
        if action=="panelClose" then self:closeDockPanel();return end
        if action=="folderPrev" or action=="folderNext" then
            local p=self.dockPanel;local d=action=="folderPrev" and -1 or 1
            if require("kansodockpanel").hasPagination(p) and p.page+d>=1 and p.page+d<=p.pages then p.turnPage(d) end
            return
        end
        if action=="orderUp" or action=="orderDown" then
            local panel=self.dockPanel
            local j=i+(action=="orderUp" and -1 or 1)
            if panel.ordering and panel.rows[j] then
                panel.rows[i],panel.rows[j]=panel.rows[j],panel.rows[i]
                self:refreshPanel()
            end
            return
        end
        if action=="orderSave" then
            local panel=self.dockPanel
            self:closeDockPanel()
            safe(panel.save)
            if not panel.folder then self.dockPanel=Nav.parent(panel) end
            if self.dockPanel and self.dockPanel.id==6 and not self.dockPanel.folder and not self.dockPanel.quoteSearch then self.dockPanel.rows=self:optionRows() end
            self:refreshPanel()
            return
        end
        if action=="panelRow" then
            local panel=self.dockPanel
            local row=panel.rows[i]
            if panel.ordering then return end
            if panel.folder then if row then safe(row[2]) end;return end
            if panel.quoteSearch and row and not row.choice then safe(row[2]);return end
            if row and row.choice then
                panel.dropdown=i
                self:refreshPanel()
                return
            end
            if panel.id==6 and row and (row[1]=="Font" or row[1]=="Ordina Dock…" or row[1]=="Ordina scaffali" or row[1]=="Cartella degli scaffali" or row[1]=="Nome nel saluto" or row[1]=="Citazioni preferite" or row[1]=="Ricerca citazioni…") then
                safe(row[2]);return
            end
            self:closeDockPanel()
            if row then safe(row[2]) end
            return
        end
        if action~="dock" then return end
        local same=self.dockPanel.id==i+1
        self.dockPanel=nil
        self:refreshPanel()
        if same then return end
    end
    if action=="wifi" or action=="light" then
        self.fm:handleEvent(Event:new(action=="wifi" and "ToggleWifi" or "ShowFlDialog"))
    elseif action=="menu" then self:showTopMenu()
    elseif action=="quote" or action=="star" then
        if hold then note(self.quote..(self.quoteAuthor and "\n— "..self.quoteAuthor or ""))
        elseif action=="star" then
            local t=S:readSetting("kanso_stars",{})
            t[self.quote]=not t[self.quote] or nil;S:saveSetting("kanso_stars",t)
        else self:quoteNext() end
        local d=self.dimen
        UI:setDirty(self,"flashui",Geom:new{x=math.floor(d.w*500/720),y=math.floor(d.h*55/930),w=math.ceil(d.w*200/720),h=math.ceil(d.h*77/930)})
    elseif action=="hero" or action=="info" then self:open(self.hero,hold or action=="info")
    elseif action=="browse" then self:showLibrary()
    elseif action=="browseRoot" then self:showLibrary()
    elseif action=="manageFolders" then self:manageFolders()
    elseif action=="alphabet" then
        local first=self.library and self.libraryIndex and self.libraryIndex[i]
        if first then self:page(math.floor((first-1)/6)+1,i) end
    elseif action=="prev" then self:onPrev()
    elseif action=="next" then self:onNext()
    elseif action=="shelf" then if i~=self.tab then self:selectTab(i) end
    elseif action=="book" then if self.visible[i] then self:open(self.visible[i],hold) end
    elseif action=="dock" then
        if i==0 then self:quoteNext();self:reload()
        elseif i==1 then self:showLibrary()
        elseif i==2 then self:rss()
        elseif i==3 then self:transfer()
        elseif i==4 then
            self:statsPanel()
        elseif i==6 then
            self:showHistory()
        else self:options() end
    end
end
function Home:onKansotap(_,g) safe(function() self:touch(g,false) end);return true end
function Home:onKansohold(_,g) safe(function() self:touch(g,true) end);return true end
function Home:showTopMenu(tabIcon)
    if not tabIcon then
        self.topQuick=true;self:refreshPanel();return true
    end
    self.topQuick=nil
    UI:setDirty(self,"ui",self.dimen)
    local native=self.fm.menu
    if not native or not native.onShowMenu then return true end
    if native.menu_container then return true end
    local home=self
    safe(function()
        if type(native.tab_item_table)~="table" then native:setUpdateItemTable() end
        local original=native.tab_item_table
        if type(original)~="table" then error("Native menu unavailable") end
        local tabs={}
        local _=require("gettext")
        local function copyItem(v)
            if type(v)~="table" then return v end
            local c={}
            for k,x in pairs(v) do c[k]=x end
            if type(v.sub_item_table)=="table" then
                c.sub_item_table={}
                for i,x in ipairs(v.sub_item_table) do c.sub_item_table[i]=copyItem(x) end
            end
            for i,x in ipairs(v) do c[i]=copyItem(x) end
            if v.text==_("Exit") or v.text==_("Restart KOReader") then
                for _,key in ipairs({"callback","hold_callback"}) do
                    local cb=v[key]
                    if type(cb)=="function" then
                        c[key]=function(...)
                            local args={...}
                            if native.menu_container then native:onCloseFileManagerMenu() end
                            if not home.closed then UI:close(home) end
                            UI:nextTick(function() cb(unpack(args)) end)
                        end
                        c.keep_menu_open=true
                    end
                end
            end
            return c
        end
        for _,v in ipairs(original) do if type(v)=="table" and v.icon~="kansoui.menu" then tabs[#tabs+1]=copyItem(v) end end
        -- Use native tab content, not a callback opening a floating dialog.
        local quick={icon="kansoui.quick",text=T("Rapidi")}
        local events={"ToggleWifi","ShowFlDialog","ToggleNightMode","RequestSuspend"}
        local names={"Wi-Fi","Luminosità","Modalità notte","Sospendi"}
        for i,event in ipairs(events) do
            local ev=event
            quick[#quick+1]={text=T(names[i]),callback=function() home.fm:handleEvent(Event:new(ev)) end}
        end
        local item={icon="kansoui.menu",text="Kanso UI"}
        for i,row in ipairs(home:optionRows()) do
            local idx=i
            local closing=row[1]=="Chiudi Kanso UI"
            item[#item+1]={text_func=function() return L.row(home:optionRows()[idx][1]) end,
                keep_menu_open=true,callback=function(m)
                    if closing then UI:nextTick(function() if not home.closed then safe(row[2]) end end);return end
                    local current=home:optionRows()[idx]
                    if current.choice then
                        home:chooseOption(current,function() if m and m.updateItems then m:updateItems() end end)
                        return
                    end
                    safe(current[2])
                    if not home.closed and m and m.updateItems then m:updateItems() end
                end}
        end
        -- Preserve the native file/settings/tools/search/menu tabs.
        if #tabs<7 then table.insert(tabs,1,quick) end
        table.insert(tabs,math.min(3,#tabs+1),item)
        local dir=require("datastorage"):getDataDir().."/icons"
        lfs.mkdir(dir)
        local qfile=io.open(dir.."/kansoui.quick.svg","w")
        if qfile then qfile:write([=[<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><g stroke="black" stroke-width="3" fill="white"><path d="M14 5V59 M32 5V59 M50 5V59"/><circle cx="14" cy="24" r="6"/><circle cx="32" cy="40" r="6"/><circle cx="50" cy="19" r="6"/></g></svg>]=]);qfile:close() end
        local file=io.open(dir.."/kansoui.menu.svg","w")
        if file then file:write([=[<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><g fill="none" stroke="black" stroke-width="4"><path d="M7 25 Q24 25 30 43 M12 18 Q32 19 36 43 M31 29 Q40 12 53 12 M36 43 Q42 23 58 20 M5 48 Q32 38 59 48"/></g><circle cx="55" cy="56" r="3"/></svg>]=]);file:close() end
        native.tab_item_table=tabs
        local target=1
        for i,v in ipairs(tabs) do if v.icon==tabIcon then target=i;break end end
        local ok,err=pcall(native.onShowMenu,native,target)
        native.tab_item_table=original
        if not ok then error(err) end
    end)
    return true
end
function Home:quickTouch(x,y)
    if y>=215 or (y>=160 and x<100) then self.topQuick=nil;self:refreshPanel();return true end
    if y<58 then
        local i=math.min(7,math.floor(x/ (720/7))+1)
        if i==1 then return true elseif i==3 then self:options();return true end
        local tabs={[2]="appbar.filebrowser",[4]="appbar.settings",[5]="appbar.tools",[6]="appbar.search",[7]="appbar.menu"}
        return self:showTopMenu(tabs[i])
    end
    if y>=60 and y<160 then
        local i=math.min(6,math.floor(x/120)+1)
        if i==2 then note("I segnalibri sono disponibili durante la lettura.")
        elseif i==5 then self:showDockPanel(6,"Alimentazione",{{"Sospendi",function() self.fm:handleEvent(Event:new("RequestSuspend")) end}})
        elseif i==6 then self:options()
        else local ev=({[1]="ToggleWifi",[3]="ShowFlDialog",[4]="ToggleNightMode"})[i];if ev then safe(function() self.fm:handleEvent(Event:new(ev)) end) end end
        self:doubleRefresh()
    end
    return true
end
function Home:onKansoswipe(_,g)
    if self.topQuick and not self.dockPanel then if g.direction=="north" then self.topQuick=nil;self:refreshPanel() end;return true end
    if self.dockPanel then return true end
    if g.direction=="south" then
        return self:showTopMenu()
    end
    if g.direction=="west" or g.direction=="east" then
        local d=g.direction=="west" and 1 or -1
        if self.popup or self.library then return self:turn(d) end
        if g.pos.y*930/self.dimen.h<(self.shelfBottom or 550) and #self.shelves>0 then self:selectTab((self.tab-1+d)%#self.shelves+1)
        else self:page(self.num+d) end
    end
    return true
end
function Home:paintTo(bb,x,y)
    local ok,err=pcall(draw,self,bb,x,y)
    if ok then self.panelPainted=self.dockPanel end
    if not ok and not self.failed then
        self.failed=true;log.err("Kanso draw",err)
        UI:nextTick(function() if not self.closed then UI:close(self);note("Errore di disegno di Kanso UI. Controlla crash.log.") end end)
    end
end
return K
