-- Simulated KOReader lifecycle, no display or files needed.
package.path="kansoui.koplugin/?.lua;"..package.path
local class={}
function class:extend(t) return setmetatable(t,{__index=self}) end
function class:new(t) t=self:extend(t);if t.init then t:init() end;return t end
for _,k in ipairs({"ui/widget/container/inputcontainer","ui/widget/container/widgetcontainer","ui/geometry","ui/gesturerange","ui/widget/infomessage","ui/widget/buttondialog"}) do package.loaded[k]=class end
local ui={tasks={}}
function ui:show(w) self.top=w end
function ui:getTopmostVisibleWidget()return self.top end
function ui:nextTick(f) f() end
function ui:setDirty(w,kind,d)self.region=d end
function ui:unschedule(f)self.tasks[f]=nil end
function ui:scheduleIn(n,f)self.tasks[f]=n end
package.loaded["ui/uimanager"]=ui
package.loaded.device={screen={getWidth=function()return 1264 end,getHeight=function()return 1680 end}}
package.loaded.logger={warn=function(_,e)error(e)end}
package.loaded["ui/widget/booklist"]={hasBookBeenOpened=function()return false end,getBookStatus=function()return "complete" end}
package.loaded.kansodraw=function()end
local files={["/Libri"]={"Manga","Fumetti"},["/Libri/Manga"]={}}
for i=10,1,-1 do table.insert(files["/Libri/Manga"],"Serie_"..i.."_Bao_2026.cbz") end
package.loaded["libs/libkoreader-lfs"]={attributes=function(path)return files[path] and "directory" or "file" end,dir=function(path)local i=0;return function()i=i+1;return files[path][i] end end}
G_reader_settings={kanso_text=true,kanso_root="/Libri",readSetting=function(s,k,d)return s[k] or d end,saveSetting=function(s,k,v)s[k]=v end,isTrue=function(s,k)return s[k]==true end}
package.loaded["ui/event"]=class
local K=dofile("kansoui.koplugin/main.lua")
local fm={bookinfoit={getCached=function(_,p)if p=="test" then return {author="Test",author_source="verified",display_title="Scheda",comic_identity_url="verified"} end end}}
K.ui=fm;K.path="kansoui.koplugin";fm.kansoui=K
package.loaded["apps/filemanager/filemanager"]={instance=fm}
K:onKansoHome()
local w=assert(K.home)
assert(w.visible[1].volumes[1].number==1)
w:enterSeries(w.visible[1]);assert(#w.popup.cells==9);w:onNext();assert(#w.popup.cells==1);w:onBack();assert(not w.popup)
local v={name="test.cbz",path="test"};w:loadBook(v);assert(v.title=="Scheda" and v.author=="Test")
local tick=w.clockTick;assert(ui.tasks[tick]<=60);tick();assert(ui.region.h<120)
w:onSuspend();assert(not ui.tasks[tick] and w.sleeping)
w:onResume();tick=w.clockTick;assert(ui.tasks[tick] and not w.sleeping)
w:onCloseWidget();assert(not ui.tasks[tick] and not K.home)
ui.top=fm
K.onCloseDocument({ui={document={}},onSaveSettings=function()end});assert(K.home)
K.home:onCloseWidget();G_reader_settings.kanso_no_return=true
K.onCloseDocument({ui={document={}},onSaveSettings=function()end});assert(not K.home)
print("PASS Alpha 3 simulated series, cache, clock, suspend, resume, close and return")
local D=require('kansodata')
local native={onSwipeShowMenu=function() return 'native' end,onTapShowMenu=function()end,onPressMenu=function()end}
local old=native.onSwipeShowMenu
local reader=K:extend{ui={menu=native,document={}}}
reader:installReaderMenus();assert(native.onSwipeShowMenu~=old)
reader:closeKanso();assert(D.disabled and native.onSwipeShowMenu==old)
reader:installReaderMenus();assert(native.onSwipeShowMenu==old)
D.disabled=nil;reader:installReaderMenus();assert(native.onSwipeShowMenu~=old)
reader:restoreReaderMenus();assert(native.onSwipeShowMenu==old)
G_reader_settings.kanso_no_return=false
K:onKansoHome();local cache=K.home.cache;K.home:onCloseWidget();K:onKansoHome();assert(K.home.cache==cache)
print('PASS Alpha 12 native hooks and session cache')
