-- Simulate KOReader entry points with deferred events and native reader closure.
-- This does not claim a physical Kindle or real screen/gesture driver test.
package.path="kansoui.koplugin/?.lua;"..package.path
local class={}
function class:extend(t) return setmetatable(t,{__index=self}) end
function class:new(t) t=self:extend(t);if t.init then t:init() end;return t end
function class:onKeyPress() end
for _,k in ipairs({"ui/widget/container/inputcontainer","ui/widget/container/widgetcontainer","ui/geometry","ui/gesturerange","ui/widget/infomessage","ui/widget/buttondialog"}) do package.loaded[k]=class end
package.loaded["ui/event"]={new=function(_,name,...)return {name=name,args={...}}end}
local ui={tasks={},next={},refreshes={}}
function ui:show(w,kind,region) self.top=w;self.refreshes[#self.refreshes+1]={kind=kind,region=region} end
function ui:getTopmostVisibleWidget()return self.top end
function ui:nextTick(f) self.next[#self.next+1]=f end
function ui:drainNext()
    local n=0
    while #self.next>0 do n=n+1;assert(n<100);table.remove(self.next,1)() end
end
function ui:setDirty(_,kind,d)self.refreshes[#self.refreshes+1]={kind=kind,region=d}end
function ui:unschedule(f)self.tasks[f]=nil end
function ui:scheduleIn(n,f)self.tasks[f]=n end
function ui:close(w,kind,region)
    if w.onCloseWidget then w:onCloseWidget() end
    self.top=w.owner and w.owner.ui or nil
    self.refreshes[#self.refreshes+1]={kind=kind,region=region}
end
function ui:runTasks()
    local n=0
    while next(self.tasks) do
        local chosen,when
        for f,t in pairs(self.tasks) do if not when or t<when then chosen,when=f,t end end
        self.tasks[chosen]=nil
        n=n+1;assert(n<300,"runaway tasks");chosen()
        self:drainNext()
    end
end
package.loaded["ui/uimanager"]=ui
local screen={getWidth=function()return 1264 end,getHeight=function()return 1680 end,scaleBySize=function(_,n)return n end}
package.loaded.device={screen=screen,hasWifiToggle=function()return true end,hasFrontlight=function()return true end,
    getPowerDevice=function()return {getCapacity=function()return 80 end,frontlightIntensity=function()return 2 end,fl_max=10}end}
package.loaded["ui/network/manager"]={isWifiOn=function()return false end}
local warnings={}
package.loaded.logger={warn=function(_,e)warnings[#warnings+1]=e end,err=function(_,e)error(e)end}
package.loaded["dispatcher"]={registerAction=function()end}
package.loaded["ui/widget/booklist"]={hasBookBeenOpened=function()return false end,getBookStatus=function()return "complete" end}
package.loaded.kansodraw=function()end
local files={["/Libri"]={"Manga","Fumetti"},["/Libri/Manga"]={}}
for i=1,10 do table.insert(files["/Libri/Manga"],string.format("Titolo%02d.cbz",i))end
package.loaded["libs/libkoreader-lfs"]={attributes=function(path)return files[path] and "directory" or "file" end,
    dir=function(path)local i=0;return function()i=i+1;return files[path][i] end end}
local BB={TYPE_BB8=1,COLOR_BLACK=0,COLOR_WHITE=255,Color8=function(n)return n end}
function BB.new(w,h,t)
    return {getWidth=function()return w end,getHeight=function()return h end,getType=function()return t end,
        free=function(b)assert(not b.freed,"double free");b.freed=true end,
        blitFrom=function(b,src)assert(not b.freed and not src.freed)end,
        scale=function(_,x,y)return BB.new(x,y,t) end}
end
package.loaded["ffi/blitbuffer"]=BB
package.loaded["ui/renderimage"]={scaleBlitBuffer=function(_,img,w,h,free)if free then img:free()end;return BB.new(w,h,1)end}
package.loaded["ui/font"]={getFace=function()return {}end}
package.loaded["ui/widget/textwidget"]={new=function(_,t)return {getSize=function()return {w=math.min(t.max_width,90),h=22}end,paintTo=function()end,free=function()end}end}
local disk={data={},hits=0,stores=0}
function disk:load(path,w,h)
    if self.data[path] then self.hits=self.hits+1;return BB.new(w,h,1)end
end
function disk:store(path,_)self.data[path]=true;self.stores=self.stores+1 end
package.loaded.kansocovers={shared=function()return disk end}
G_reader_settings={kanso_root="/Libri",readSetting=function(s,k,d)if s[k]~=nil then return s[k] else return d end end,
    saveSetting=function(s,k,v)s[k]=v end,isTrue=function(s,k)return s[k]==true end}
local K=dofile("kansoui.koplugin/main.lua")
local fmclass={instance=nil}
package.loaded["apps/filemanager/filemanager"]=fmclass
local extracted=0
local function newFM()
    local fm={bookinfo={getCoverImage=function()extracted=extracted+1;return BB.new(32,40,1)end},
        menu={registerToMainMenu=function()end},registerPostInitCallback=function(s,f)s.post=f end,
        file_chooser={path="/Libri"},bookinfoit={getCached=function(_,p)if p=="/Libri/Manga/Titolo01.cbz" then return {author="Test",author_source="verified",display_title="Scheda",comic_identity_url="verified"}end end}}
    fm.kansoui=K:new{ui=fm,path="kansoui.koplugin"}
    fmclass.instance=fm;ui.top=fm
    if fm.post then fm.post()end
    return fm
end
local fm=newFM()
fm.kansoui:onKansoHome()
local home=assert(fm.kansoui.home)
assert(home.clockTick==nil,"no duplicated default clock")
ui:runTasks()
assert(extracted==8,"visible four + next page thumbnails, not entire library")
assert(disk.stores==8)
local count=0;for _ in pairs(home.cache) do count=count+1 end;assert(count==8)
-- Only visible work causes refresh notifications; preload does not.
local before=#ui.refreshes
home:page(2);ui:runTasks()
assert(extracted==10,"only uncached following two")
assert(#ui.refreshes==before+1,"next page prefetched, no E-Ink refresh for background")
home:onBack()
assert(home.closed and not fm.kansoui.home)
fm.kansoui:onKansoHome();home=fm.kansoui.home
ui:runTasks();assert(extracted==10 and disk.hits>=8,"covers reused across Home lifetime")
assert(home.visible[1].title=="Scheda")
home:onBack()
-- New reader instance, native method shows a FileManager only AFTER close.
local saves,closed,native,events=0,0,0,{}
local reader={document={file="/Libri/Manga/Titolo01.cbz",getPageCount=function()return 100 end},doc_props={title="Titolo 01"},
    getCurrentPage=function()return 17 end,doc_settings={saveSetting=function(s,k,v)s[k]=v end,readSetting=function(s,k)return s[k]end},
    menu={registerToMainMenu=function()end,onTapCloseMenu=function()end,onShowMenu=function()native=native+1 end},
    registerPostReaderReadyCallback=function(s,f)s.onReady=f end,
    registerTouchZones=function(s,z)s.zones=z end,
    handleEvent=function(_,e)events[#events+1]=e.name end}
reader.bookinfoit={getCached=function()return {display_title="Titolo verificato",author="Autore",author_source="verified"} end,
    open=function(_,file)assert(file==reader.document.file);events[#events+1]="BookInfo" end}
reader.k=K:new{ui=reader,path="kansoui.koplugin"}
reader.onReady()
reader.dialog=reader;ui.top=reader;fmclass.instance=nil
assert(#reader.zones==2 and reader.zones[1].ges=="swipe" and reader.zones[2].ges=="pan")
assert(not reader.zones[1].handler{direction="east"} and not reader.k.panel)
G_reader_settings.kanso_no_reader_swipe=true
assert(not reader.zones[1].handler{direction="south"})
G_reader_settings.kanso_no_reader_swipe=false
assert(reader.zones[1].handler{direction="south"} and reader.k.panel)
local panel=reader.k.panel
assert(panel.title=="Titolo verificato" and panel.progress==.17 and panel.page1=="Pagina digitale 17 di 100")
local surface={paintRect=function()end,paintBorder=function()end,blitFrom=function()end}
panel:paintTo(surface,0,0);assert(#panel.hits==11 and not panel.failed,"graphical action grid")
panel:onKansoPanelswipe(nil,{direction="north"});assert(not reader.k.panel and ui.top==reader)
reader.k:onKansoReading();panel=reader.k.panel
panel:dismiss("NativeMenu");ui:drainNext();assert(native==1)
reader.k:onKansoReading();reader.k.panel:dismiss("NativeConfig");ui:drainNext();assert(events[#events]=="ShowConfigMenu")
reader.k:onKansoReading();reader.k.panel:dismiss("BookInfo");ui:drainNext();assert(events[#events]=="BookInfo")
reader.k:onKansoReading();reader.k.panel:onKeyPress({match=function(_,arr)return arr[1]=="RPgFwd" end})
assert(not reader.k.panel and events[#events]=="KeyPress","native physical key forwarded")
reader.saveSettings=function()saves=saves+1 end
reader.onClose=function()error("must NEVER invoke raw close")end
reader.onHome=function(s)
    assert(saves==1,"native save first")
    assert(s.doc_settings.kanso_position_v1.p==17)
    closed=closed+1
    s.k:onCloseDocument()
    s.document=nil;newFM()
end
G_reader_settings.kanso_no_return=true -- explicit button must still return
reader.k:onKansoReading();reader.k.panel:dismiss("Home");ui:drainNext()
assert(closed==1 and fmclass.instance.kansoui.home,"explicit Home returns even with auto return disabled")
assert(not reader.document and saves==1)
local after=fmclass.instance.kansoui.home;after:onBack()
-- Failed save prevents close. Genuine native close/quit schedules no forced FileManager.
local r={document={file="test",getPageCount=function()return 10 end},getCurrentPage=function()return 2 end,
    doc_settings={saveSetting=function()end},saveSettings=function()error("disk error")end,onHome=function()error("must not close")end}
local k=setmetatable({ui=r},{__index=K});ui.top=r
k:returnFromReader();assert(r.document and not k.returning and #warnings>0)
G_reader_settings.kanso_no_return=false
fmclass.instance=nil;ui.top=r;k:onCloseDocument();ui:drainNext()
assert(not require("kansodata").returnHome and not fmclass.instance,"no reopening on app exit")
print("PASS Alpha 5: Home/save, native menus, top gesture, panel, hardware key forwarding, cache/preload, refresh and clock")
