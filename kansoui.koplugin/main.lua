-- SPDX-License-Identifier: GPL-3.0-only
local Device=require("device")
local Screen=Device.screen
local UI=require("ui/uimanager")
local Input=require("ui/widget/container/inputcontainer")
local Widget=require("ui/widget/container/widgetcontainer")
local Geom=require("ui/geometry")
local Range=require("ui/gesturerange")
local Event=require("ui/event")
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
local function note(s) UI:show(Info:new{text=s}) end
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
    require("dispatcher"):registerAction("kansoui_reading",{category="none",event="KansoReading",title="Kanso UI · Lettura",reader=true})
end
-- Wait for FileManager to be shown; never instantiate it during CloseDocument.
-- On a genuine quit or a document switch the token expires harmlessly.
local function finishReturn(token)
    if D.returnHome~=token then return end
    D.returnHome=nil
    local fm=require("apps/filemanager/filemanager").instance
    if fm and fm.kansoui and UI:getTopmostVisibleWidget()==fm then fm.kansoui:onKansoHome() end
end
function K:init()
    self.ui.menu:registerToMainMenu(self)
    if self.ui.document then
        if self.ui.registerPostReaderReadyCallback then
            self.ui:registerPostReaderReadyCallback(function() self:registerReadingZones() end)
        end
        return
    end
    self:onDispatcherRegisterActions()
    local returning=D.returnHome
    if returning or S:isTrue("kanso_auto") then
        self.ui:registerPostInitCallback(function()
            UI:nextTick(function()
                if returning then finishReturn(returning)
                elseif require("apps/filemanager/filemanager").instance==self.ui and UI:getTopmostVisibleWidget()==self.ui then self:onKansoHome() end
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
    if self.panel then UI:close(self.panel,"ui",self.panel.region) end
    if not self.ui.document then return end
    local token=D.returnHome
    if not token then
        if self.ui.tearing_down or S:isTrue("kanso_no_return") then return end
        token={}
        D.returnHome=token
    end
    UI:nextTick(function() finishReturn(token) end)
end
function K:returnFromReader()
    local reader=self.ui
    if not reader.document or self.returning then return end
    if not reader.onHome or not reader.saveSettings then
        note("Usa il comando Home nativo di KOReader.");return
    end
    self.returning=true
    local ok,err=pcall(function()
        -- ReaderUI:onClose alone exits KOReader. The native onHome path
        -- closes the book and recreates FileManager, retaining progress.
        self:onSaveSettings()
        reader:saveSettings()
        local token={}
        D.returnHome=token
        reader:onHome()
        UI:nextTick(function() finishReturn(token) end)
    end)
    if not ok then
        D.returnHome=nil;self.returning=false
        log.warn("Kanso return Home",err)
        note("Ritorno non riuscito. Usa Home nel menu nativo di KOReader.")
    end
end
function K:registerReadingZones()
    if not self.ui.document or not self.ui.registerTouchZones then return end
    -- Only a DOWN gesture starting in the central top edge. Never register
    -- taps, holds, double taps, swipes elsewhere, or page keys.
    local area={ratio_x=.12,ratio_y=0,ratio_w=.76,ratio_h=.105}
    local function handler(g)
        if S:isTrue("kanso_no_reader_swipe") or not g or g.direction~="south" or self.panel then return false end
        if UI:getTopmostVisibleWidget()~=(self.ui.dialog or self.ui) then return false end
        self.ui:handleEvent(Event:new("HandledAsSwipe"))
        self:onKansoReading()
        return true
    end
    self.ui:registerTouchZones({
        {id="kansoui_reader_swipe",ges="swipe",screen_zone=area,
            overrides={"readermenu_swipe","readermenu_ext_swipe","rolling_swipe","paging_swipe"},handler=handler},
        {id="kansoui_reader_pan",ges="pan",screen_zone=area,
            overrides={"readermenu_pan","readermenu_ext_pan","rolling_pan","paging_pan"},handler=handler},
    })
end
function K:onReaderReady()
    -- Compatibility for builds without the post-reader callback.
    if not self.ui.registerPostReaderReadyCallback then
        UI:nextTick(function() if self.ui.document then self:registerReadingZones() end end)
    end
end
function K:onKansoReading()
    if not self.ui.document or self.panel then return true end
    safe(function()
        local p=require("kansopanel"):new{owner=self}
        self.panel=p
        UI:show(p,"ui",p.region)
    end)
    return true
end
function K:panelAction(action)
    if not self.ui.document then return end
    safe(function()
        if action=="Home" then self:returnFromReader()
        elseif action=="NativeMenu" then self.ui.menu:onShowMenu()
        elseif action=="NativeConfig" then self.ui:handleEvent(Event:new("ShowConfigMenu"))
        elseif action=="BookInfo" then
            local file=self.ui.document.file
            if self.ui.bookinfoit and self.ui.bookinfoit.open then self.ui.bookinfoit:open(file,self.ui.doc_props)
            else self.ui:handleEvent(Event:new("ShowBookInfo")) end
        elseif action=="Refresh" then UI:setDirty(nil,"full")
        else self.ui:handleEvent(Event:new(action)) end
    end)
end
function K:addToMainMenu(items)
    if self.ui.document then
        items.kansoui={text="Kanso UI · Lettura",sorting_hint="tools",callback=function()
            self.ui.menu:onTapCloseMenu()
            UI:nextTick(function() if self.ui.document then self:onKansoReading() end end)
        end}
        items.kansoui_reading_options={text="Kanso UI · Impostazioni",sorting_hint="tools",sub_item_table={
            {text="Torna alla Home Kanso",callback=function()
                self.ui.menu:onTapCloseMenu()
                UI:nextTick(function() self:returnFromReader() end)
            end},
            {text="Swipe dal bordo superiore",checked_func=function() return not S:isTrue("kanso_no_reader_swipe") end,
                callback=function() S:saveSetting("kanso_no_reader_swipe",not S:isTrue("kanso_no_reader_swipe")) end},
            {text="Profilo fumetti: istruzioni",callback=function()
                note("Menu inferiore: Adatta → intero; Ritaglio pagina → nessuno; Modalità di visualizzazione → pagina. Le impostazioni del documento non vengono modificate automaticamente.")
            end},
        }}
        return
    end
    items.kansoui={text="Kanso UI · Home",sorting_hint="tools",callback=function()
        UI:nextTick(function() self:onKansoHome() end)
    end}
end
function K:onKansoHome()
    if self.ui.document or self.home then return end
    safe(function()
        local w=Home:new{owner=self,fm=self.ui}
        self.home=w
        UI:show(w)
        w:queue()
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
    self.cache={}
    self.coverAge={}
    self.coverClock=0
    self.missingCovers={}
    self.quotes={}
    local f=io.open(self.owner.path.."/citazioni.txt","r")
    if f then
        for line in f:lines() do
            if line:find("%S") then self.quotes[#self.quotes+1]=line:gsub("\r","") end
        end
        f:close()
    end
    if #self.quotes==0 then self.quotes={"Un altro capitolo e poi spengo la luce."} end
    self:quoteNext()
    self:reload()
end
function Home:quoteNext()
    local i=(S:readSetting("kanso_quote",0)%#self.quotes)+1
    self.quote=self.quotes[i]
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
    if item.dir then item.title=item.name;return end
    pcall(function()
        if BL.hasBookBeenOpened(item.path) then
            local s=BL.getDocSettings(item.path)
            local props=s:readSetting("doc_props") or {}
            if props.title and props.title~="" then item.title=props.title end
            item.author=props.authors
            item.r,item.line1,item.line2,item.pages=D.read(s)
        end
    end)
    -- Only read the entry for this exact path. Prefer local metadata.
    local bit=self.fm.bookinfoit
    if bit and bit.getCached then
        local ok,r=pcall(bit.getCached,bit,item.path)
        if ok and type(r)=="table" then
            if (r.comic_identity_url or r.author_source) and type(r.display_title)=="string" and r.display_title~=""
                and (item.title==displayStem(item.name) or item.title==item.name:gsub("%.[^%.]+$","")) then
                item.title=r.display_title
            end
            if (not item.author or item.author=="") and r.author_source and type(r.author)=="string" and r.author~="" then
                item.author=r.author
            end
        end
    end
end
function Home:updateWifi()
    pcall(function()
        if Device:hasWifiToggle() then self.wifi=require("ui/network/manager"):isWifiOn() or false end
    end)
end
function Home:startClock()
    if self.clockTick then UI:unschedule(self.clockTick);self.clockTick=nil end
    if not S:isTrue("kanso_own_clock") then return end
    self.clockTick=function()
        if self.closed or self.sleeping then return end
        if UI:getTopmostVisibleWidget()==self then self:invalidate("header") end
        UI:scheduleIn(60-tonumber(os.date("%S")),self.clockTick)
    end
    UI:scheduleIn(60-tonumber(os.date("%S")),self.clockTick)
end
function Home:onSuspend()
    self.sleeping=true
    self.rev=(self.rev or 0)+1
    self:cancelRefresh()
    if self.clockTick then UI:unschedule(self.clockTick) end
end
function Home:onResume()
    if not self.closed then
        self.sleeping=false
        self:startClock()
        self:updateWifi()
        UI:setDirty(self,"ui")
        self:queue()
    end
end
function Home:dropHero()
    if self.hero and self.hero.kansoBook then
        self.hero.kansoBook.buffer:free();self.hero.kansoBook=nil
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

function Home:sortShelves()
    if #self.shelves<2 then return note("Servono almeno due scaffali da riordinare.") end
    local rows,root={},self.root
    for i,shelf in ipairs(self.shelves) do rows[i]={text=shelf.name} end
    UI:show(require("ui/widget/sortwidget"):new{
        title="Ordina scaffali",item_table=rows,
        callback=function()
            local orders=S:readSetting("kanso_shelf_orders",{})
            local names={}
            for i,row in ipairs(rows) do names[i]=row.text end
            orders[root]=names
            S:saveSetting("kanso_shelf_orders",orders)
            if not self.closed and self.root==root then self:reload() end
        end,
    })
end

function Home:reload()
    self:updateWifi()
    local path=S:readSetting("kanso_root") or S:readSetting("home_dir")
    if not S:readSetting("kanso_root") and exists("/mnt/us/libri","directory") and (not path or path=="/mnt/us" or path=="/mnt/us/documents") then path="/mnt/us/libri" end
    if not exists(path,"directory") then
        path=self.fm.file_chooser.path
    end
    self.root=path
    self.shelves=D.list(lfs,path,true)
    sortShelves(self.shelves,path)
    local wanted=S:readSetting("kanso_shelf","Manga")
    self.tab=1
    for i,v in ipairs(self.shelves) do if v.name==wanted then self.tab=i end end
    self:dropHero()
    self.hero=nil
    local last=S:readSetting("lastfile")
    if exists(last,"file") then
        self.hero={path=last,name=last:match("[^/]+$")}
        self:loadBook(self.hero)
        if not self.hero.author then
            pcall(function()
                local props=self.fm.bookinfo:getDocProps(last,nil,true)
                self.hero.author=props.authors
                if props.title and props.title~="" then self.hero.title=props.title end
            end)
        end
    end
    self:selectTab(self.tab)
    if self.owner.home==self then UI:setDirty(self,"ui") end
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
        local title=src.number and ("Vol. "..src.number) or book.title:gsub("_"," ")
        p.cells[i+1]={x=p.x+21+158*(i%3),y=p.y+90+218*math.floor(i/3),
            w=146,h=201,book=book,title=title}
    end
    self:refresh("popup")
end

function Home:leaveSeries()
    self.popup=nil
    self:refresh("popup")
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
        if self.closed or self.sleeping or rev~=self.rev then return end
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
        if pending[k] then UI:scheduleIn(.04,step) else self:invalidate(self.popup and "popup" or "shelf") end
    end
    if #pending>0 then UI:scheduleIn(.03,step) end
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
function Home:page(n)
    self.pages=math.max(1,math.ceil(#self.items/4))
    self.num=(n-1)%self.pages+1
    self.visible={}
    for j=1,4 do
        local v=self.items[(self.num-1)*4+j]
        if v then
            folderSeries(v)
            if v.volumes then
                v.title=v.name
                v.cover=v.volumes[1]
                v.cover.title=v.title
            else
                self:loadBook(v)
            end
            self.visible[j]=v
        end
    end
    self:refresh("shelf")
end
function Home:region(part)
    local d=self.dimen
    local function y(v) return math.floor(v*d.h/930) end
    if part=="header" then return Geom:new{x=0,y=0,w=d.w,h=y(44)} end
    if part=="hero" then return Geom:new{x=0,y=y(145),w=d.w,h=y(446)-y(145)} end
    if part=="shelf" then return Geom:new{x=0,y=y(445),w=d.w,h=y(852)-y(445)} end
    if part=="popup" then return Geom:new{x=0,y=y(48),w=d.w,h=y(890)-y(48)} end
    return nil
end
function Home:cancelRefresh()
    if self.repaintTask then UI:unschedule(self.repaintTask);self.repaintTask=nil end
    self.repaintPart=nil
end
function Home:invalidate(part)
    if self.closed or self.sleeping then return end
    if self.repaintPart and self.repaintPart~=part then self.repaintPart="all"
    else self.repaintPart=part or "all" end
    if self.repaintTask then return end
    self.repaintTask=function()
        local dirty=self.repaintPart
        self.repaintTask,self.repaintPart=nil,nil
        if not self.closed and not self.sleeping and UI:getTopmostVisibleWidget()==self then
            UI:setDirty(self,"ui",self:region(dirty))
        end
    end
    UI:scheduleIn(.18,self.repaintTask)
end
function Home:refresh(part)
    if self.owner.home==self then
        self:cancelRefresh()
        UI:setDirty(self,"ui",self:region(part));self:queue()
    end
end
function Home:diskCache()
    if self.disk==nil then
        local ok,c=pcall(function() return require("kansocovers").shared() end)
        self.disk=ok and c or false
    end
    return self.disk
end
function Home:freeCovers()
    self:dropHero()
    for _,b in pairs(self.cache) do if b then b:free() end end
    self.cache={};self.coverAge={};self.missingCovers={}
end
function Home:queue()
    self.rev=(self.rev or 0)+1
    local rev=self.rev
    local todo,keep,seen={}, {}, {}
    local function add(v,part,visible)
        if not v or v.dir or not v.path then return end
        local path=v.path
        if visible then keep[path]=true end
        if seen[path] then return end
        seen[path]=true
        if self.cache[path]==nil and not self.missingCovers[path] then
            todo[#todo+1]={path=path,part=part,visible=visible}
        end
    end
    if self.popup then
        for _,cell in ipairs(self.popup.cells) do add(cell.book,"popup",true) end
    end
    add(self.hero,"hero",true)
    for _,v in ipairs(self.visible) do add(v.cover or v,"shelf",true) end
    self:countSeries(rev)
    if S:isTrue("kanso_text") then return end
    -- Visible items first, then a small amount of next-page work. Preloading
    -- never requests an E-Ink refresh and never scans the entire library.
    if self.popup then
        local p=self.popup
        for _,n in ipairs({p.page+1,p.page-1}) do
            if n>=1 and n<=p.pages then
                for i=(n-1)*9+1,math.min(n*9,#p.group.volumes) do add(p.group.volumes[i],nil,false) end
            end
        end
    else
        for _,n in ipairs({self.num+1,self.num-1}) do
            if n>=1 and n<=self.pages then
                for i=(n-1)*4+1,math.min(n*4,#self.items) do
                    local v=self.items[i]
                    if v.dir and not v.volumes and not seen[v.path] then
                        seen[v.path]=true
                        todo[#todo+1]={folder=v,visible=false}
                    else
                        add(v.cover or (v.volumes and v.volumes[1]) or v,nil,false)
                    end
                end
            end
        end
    end
    self.coverAge=self.coverAge or {}
    self.coverClock=(self.coverClock or 0)+1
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
    local disk=self:diskCache()
    local w=math.floor(self.dimen.w*.26)
    local h=math.floor(w*1.35)
    local function extract(path)
        if disk then
            local ok,b=pcall(disk.load,disk,path,w,h)
            if ok and b then return b end
        end
        local img=self.fm.bookinfo:getCoverImage(nil,path)
        if not img then return end
        local scaled=require("ui/renderimage"):scaleBlitBuffer(img,w,h,true)
        local BB=require("ffi/blitbuffer")
        local out=BB.new(w,h,BB.TYPE_BB8)
        out:blitFrom(scaled,0,0,0,w,h)
        scaled:free()
        if disk then pcall(disk.store,disk,path,out) end
        return out
    end
    local function batch()
        if self.closed or self.sleeping or rev~=self.rev then return end
        if UI:getTopmostVisibleWidget()~=self then
            UI:scheduleIn(.5,batch);return
        end
        local job=table.remove(todo,1)
        if not job then return end
        if job.folder then
            local v=job.folder
            folderSeries(v)
            if v.volumes then
                local first=v.volumes[1]
                if first then add(first,nil,false) end
            end
            if #todo>0 then UI:scheduleIn(.18,batch) end
            return
        end
        local path=job.path
        if self.cache[path]==nil then
            local ok,b=pcall(extract,path)
            if ok and b then
                self.cache[path]=b
                self.coverAge[path]=self.coverClock
                while trim() do end
                if job.visible then self:invalidate(job.part) end
            elseif ok then self.missingCovers[path]=true end
        end
        if #todo>0 then UI:scheduleIn(job.visible and .055 or .18,batch) end
    end
    if #todo>0 then UI:scheduleIn(.04,batch) end
end
function Home:onCloseWidget()
    self.closed=true
    self.rev=(self.rev or 0)+1
    self:cancelRefresh()
    if self.clockTick then UI:unschedule(self.clockTick);self.clockTick=nil end
    if self.owner.home==self then self.owner.home=nil end
    self:freeCovers()
    -- No unconditional full-screen flash; KOReader handles the next widget.
end
function Home:onBack()
    if self.popup then self:leaveSeries() else UI:close(self) end
    return true
end
function Home:onHome() return self:onBack() end
function Home:onSetDimensions() if not self.closed then UI:close(self) end end
function Home:turn(delta)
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
    if not v then self:browse(self.root);return end
    if v.volumes then self:enterSeries(v);return end
    if v.dir then self:browse(v.path);return end
    if not exists(v.path,"file") then self:reload();return end
    if info then
        local bit=self.fm.bookinfoit
        if bit and bit.open then bit:open(v.path) else self.fm.bookinfo:show(v.path) end
    else
        self:onBack()
        require("apps/reader/readerui"):showReader(v.path)
    end
end
function Home:rss()
    local rss=self.fm.newsdownloader or self.fm.news_downloader
    if not rss then note("Attiva News Downloader nel gestore plugin di KOReader e riavvia.");return end
    rss:lazyInitialization()
    menu("RSS · Notizie",{
        {"Leggi gli articoli scaricati",function() self:browse(rss.download_dir) end},
        {"Aggiorna i feed",function() require("ui/network/manager"):runWhenOnline(function() rss:loadConfigAndProcessFeedsWithUI() end) end},
        {"Gestisci le fonti",function() require("ui/trapper"):wrap(function() rss:viewFeedList() end) end},
        {"Chiudi",function() end}})
end
function Home:transfer()
    local rows={{"Apri la cartella dei libri",function() self:browse(self.root) end}}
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
    menu("Trasferisci",rows)
end
function Home:options()
    local function switch(k) S:saveSetting(k,not S:isTrue(k));self:refresh() end
    local function state(k) return S:isTrue(k) and "Sì" or "No" end
    menu("Kanso UI · 0.2 Alpha 5",{
        {"Nome nel saluto…",function()
            local d
            d=require("ui/widget/inputdialog"):new{title="Il tuo nome",input=S:readSetting("kanso_name",""),
                buttons={{{text="Annulla",callback=function() UI:close(d) end},
                    {text="Salva",callback=function()
                        local name=d:getInputText()
                        if name:find("%S") then S:saveSetting("kanso_name",name) end
                        UI:close(d);self:refresh()
                    end}}}}
            UI:show(d);d:onShowKeyboard()
        end},
        {"Cartella degli scaffali…",function()
            UI:show(require("ui/widget/pathchooser"):new{path=self.root,select_file=false,show_files=false,onConfirm=function(path)
                S:saveSetting("kanso_root",path);self:reload()
            end})
        end},
        {"Avvio nel gestore file · "..state("kanso_auto"),function() switch("kanso_auto") end},
        {"Home alla chiusura del libro · "..(S:isTrue("kanso_no_return") and "No" or "Sì"),function() switch("kanso_no_return") end},
        {"Solo testo · "..state("kanso_text"),function() self:freeCovers();switch("kanso_text") end},
        {"Orologio Kanso (solo senza orologio esterno) · "..state("kanso_own_clock"),function()
            switch("kanso_own_clock");self:startClock()
        end},
        {"Swipe lettura Kanso · "..(S:isTrue("kanso_no_reader_swipe") and "No" or "Sì"),function() switch("kanso_no_reader_swipe") end},
        {"Citazioni preferite",function()
            local t={}
            for q in pairs(S:readSetting("kanso_stars",{})) do t[#t+1]=q end
            table.sort(t);note(#t>0 and table.concat(t,"\n\n") or "Tocca il segnalibro per salvare una frase.")
        end},
        {"Ordina scaffali…",function() self:sortShelves() end},
        {"Aggiorna scaffali",function()
            self:freeCovers();self:reload()
        end},
        {"Svuota solo cache copertine Kanso",function()
            local disk=self:diskCache()
            if disk then disk:clear() end
            self:freeCovers();self:reload()
        end},
        {"Torna a KOReader",function() self:onBack() end},
        {"Chiudi",function() end}})
end
function Home:touch(g,hold)
    local x,y=g.pos.x*720/self.dimen.w,g.pos.y*930/self.dimen.h
    if self.popup then return self:seriesTouch(x,y,hold) end
    if y<125 and x>470 then
        if hold then note(self.quote)
        elseif x>=650 then
            local t=S:readSetting("kanso_stars",{})
            t[self.quote]=not t[self.quote] or nil;S:saveSetting("kanso_stars",t)
        else self:quoteNext() end
        UI:setDirty(self,"ui",Geom:new{x=0,y=0,w=self.dimen.w,h=math.ceil(self.dimen.h*145/930)})
    elseif y<145 then self:onBack()
    elseif y<445 then self:open(self.hero,hold or (x>=590 and y>340))
    elseif y<495 then
        if x>=340 and x<510 then
            if x<395 and self.num>1 then self:onPrev()
            elseif x>=455 and self.num<self.pages then self:onNext() end
        else self:browse(self.folder) end
    elseif self.shelfHits and y<self.shelfBottom then
        for _,r in ipairs(self.shelfHits) do
            if x>=r.x and x<r.x+r.w and y>=r.y and y<r.y+r.h then
                self:selectTab(r.index)
                break
            end
        end
    elseif y<550 then
        local i=math.floor((x-22)*self.count/676)+self.start
        if self.shelves[i] then self:selectTab(i) end
    elseif y<850 then
        local v=self.visible[math.floor((x-20)/170)+1]
        if v then self:open(v,hold) end
    else
        local i=math.floor(x/120)
        if i==0 then self:quoteNext();self:reload()
        elseif i==1 then self:browse(self.root)
        elseif i==2 then self:rss()
        elseif i==3 then self:transfer()
        elseif i==4 then
            if self.fm.statistics then self.fm.statistics:onShowTimeRange() else note("Attiva Statistiche di lettura in KOReader.") end
        else self:options() end
    end
end
function Home:onKansotap(_,g) safe(function() self:touch(g,false) end);return true end
function Home:onKansohold(_,g) safe(function() self:touch(g,true) end);return true end
function Home:onKansoswipe(_,g)
    if g.direction=="south" then
        return self:onBack()
    end
    if g.direction=="west" or g.direction=="east" then
        local d=g.direction=="west" and 1 or -1
        if self.popup then return self:turn(d) end
        if g.pos.y*930/self.dimen.h<(self.shelfBottom or 550) and #self.shelves>0 then self:selectTab((self.tab-1+d)%#self.shelves+1)
        else self:page(self.num+d) end
    end
    return true
end
function Home:paintTo(bb,x,y)
    local ok,err=pcall(draw,self,bb,x,y)
    if not ok and not self.failed then
        self.failed=true;log.err("Kanso draw",err)
        UI:nextTick(function() if not self.closed then UI:close(self);note("Errore di disegno di Kanso. Controlla crash.log.") end end)
    end
end
return K
