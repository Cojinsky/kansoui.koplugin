-- SPDX-License-Identifier: GPL-3.0-only
local BB=require("ffi/blitbuffer")
local Font=require("ui/font")
local Text=require("ui/widget/textwidget")
local Device=require("device")
local Screen=Device.screen
local B,W=BB.COLOR_BLACK,BB.COLOR_WHITE
local grey=BB.Color8(205)
local floor=math.floor
local function round(x) return floor(x+0.5) end
local function pct(r) return round(100*r).."%" end
local serif="NotoSerif-Bold.ttf"
local function split(q)
    local k,dist=nil,math.huge
    for pos in q:gmatch("() ") do
        if math.abs(#q/2-pos)<dist then k,dist=pos,math.abs(#q/2-pos) end
    end
    if not k or #q<15 then return q,"" end
    return q:sub(1,k-1),q:sub(k+1)
end
local icons={
 {{-14,0,0,-13,14,0},{-10,-3,-10,12,-3,12,-3,3,3,3,3,12,10,12,10,-3}},
 {{-12,11,-12,-12,-6,-12,-6,11,-12,11},{-2,11,-2,-12},{2,-11,7,-12,13,10,8,11,2,-11}},
 {{-11,1,-7,2,-3,5,-2,10},{-11,-9,-4,-8,2,-5,7,0,10,10},{-11,9,-9,9}},
 {{0,-13,0,5},{-8,-3,0,5,8,-3},{-12,5,-12,12,12,12,12,5}},
 {{-12,12,-12,2,-7,2,-7,12,-1,12,-1,-5,4,-5,4,12,9,12,9,-12,14,-12,14,12,-12,12}},
 {{-13,-8,13,-8},{-13,0,13,0},{-13,8,13,8},{-6,-11,-6,-5},{6,-3,6,3},{-3,5,-3,11}}
}
return function(self,bb,x,y)
    local a,b=self.dimen.w/720,self.dimen.h/930
    local scale=math.min(a,b)
    local unit=Screen:scaleBySize(100)/100
    local function X(n) return x+round(n*a) end
    local function Y(n) return y+round(n*b) end
    local function rect(u,v,w,h,c)
        if w>0 and h>0 then bb:paintRect(X(u),Y(v),math.max(1,X(u+w)-X(u)),math.max(1,Y(v+h)-Y(v)),c or B) end
    end
    local function box(u,v,w,h,c)
        bb:paintBorder(X(u),Y(v),round(w*a),round(h*b),math.max(1,round(1.4*scale)),c or B)
    end
    local function label(str,u,v,w,size,font,center,col)
        local f=Font:getFace(font or serif,math.max(7,round(size*scale/unit))) or Font:getFace("tfont",size)
        local t=Text:new{text=tostring(str or ""):gsub("[\r\n]+"," "),face=f,max_width=round(w*a),fgcolor=col or B}
        local dim=t:getSize()
        t:paintTo(bb,X(u)+(center and floor((round(w*a)-dim.w)/2) or 0),Y(v)-floor(dim.h/2))
        t:free()
    end
    local function line(u,v,j,k,c)
        local n=math.max(1,math.ceil(math.max(math.abs(j-u),math.abs(k-v))*scale))
        for i=0,n do rect(u+(j-u)*i/n,v+(k-v)*i/n,2,2,c) end
    end
    local function image(item,u,v,w,h,hero)
        local img=not G_reader_settings:isTrue("kanso_text") and self.cache[item.path]
        if hero then
            local spine=math.min(28,16+floor((item.pages or 180)/32))
            rect(u-spine-8,v+h-5,w+spine+5,7,grey)
            rect(u-spine,v,spine,h,grey)
            box(u-spine,v,spine,h)
            local tw=Text:new{text=item.title,face=Font:getFace("tfont",math.max(7,round(13*scale/unit))),max_width=round((h-18)*b)}
            local dim=tw:getSize()
            local tmp=BB.new(math.max(1,dim.w),math.max(1,dim.h),BB.TYPE_BB8)
            tmp:fill(grey);tw:paintTo(tmp,0,0);tw:free()
            local rot=tmp:rotatedCopy(-90)
            bb:blitFrom(rot,X(u-spine/2)-floor(rot:getWidth()/2),Y(v+h/2)-floor(rot:getHeight()/2),0,0,rot:getWidth(),rot:getHeight())
            rot:free();tmp:free()
        end
        rect(u,v,w,h,W)
        if img then
            local ww,hh=round(w*a),round(h*b)
            local use=img
            if ww~=img:getWidth() or hh~=img:getHeight() then use=img:scale(ww,hh) end
            if hero then
                local strips=36
                for i=0,strips-1 do
                    local left,right=floor(ww*i/strips),floor(ww*(i+1)/strips)
                    local dy=round(11*b*i/strips)
                    bb:blitFrom(use,X(u)+left,Y(v)+dy,left,dy,right-left,hh-2*dy)
                end
            else bb:blitFrom(use,X(u),Y(v),0,0,ww,hh) end
            if use~=img then use:free() end
        else
            rect(u+7,v+7,w-14,h-14,BB.Color8(239))
            if item.dir then
                box(u+w/2-22,v+40,44,28);rect(u+w/2-22,v+35,17,5)
            else label((item.path:match("%.([%w]+)$") or "Libro"):upper(),u,v+38,w,15,"cfont",true) end
            local l,r=split(item.title)
            label(l,u+9,v+h/2,w-18,16,serif,true)
            label(r,u+9,v+h/2+24,w-18,16,serif,true)
        end
        if hero and img then
            line(u,v,u+w,v+11,B);line(u,v+h,u+w,v+h-11,B)
            rect(u,v,1,h);rect(u+w-1,v+11,1,h-22)
        else box(u,v,w,h) end
    end
    rect(0,0,720,930,W)
    local now=os.date("*t")
    local days={"Dom","Lun","Mar","Mer","Gio","Ven","Sab"}
    local months={"gen","feb","mar","apr","mag","giu","lug","ago","set","ott","nov","dic"}
    -- Reserve the corners for the Kindle sleep overlay.
    label(os.date("%H:%M").."    "..days[now.wday].." "..now.day.." "..months[now.month],94,21,254,19)
    local function limit(n) return math.max(0,math.min(100,round(n))) end
    local ok,light=pcall(function()
        local pd=Device:getPowerDevice()
        if Device:hasFrontlight() then return limit(pd:frontlightIntensity()*100/math.max(1,pd.fl_max)) end
    end)
    if ok and light then
        bb:paintCircle(X(377),Y(21),math.max(2,round(5.5*scale)),B,math.max(1,round(1.7*scale)))
        for i=0,7 do
            local u,v=math.cos(i*math.pi/4),math.sin(i*math.pi/4)
            line(376+u*9,20+v*9,376+u*12,20+v*12,B)
        end
        label(light.."%",397,21,65,17,"tfont")
    end
    local ready,charge=pcall(function()
        if Device:hasBattery() then return limit(Device:getPowerDevice():getCapacity()) end
    end)
    if ready and charge then
        box(470,13,31,16)
        rect(501,18,3,6)
        if charge>0 then rect(473,16,math.max(1,round(25*charge/100)),10) end
        label(charge.."%",511,21,63,17,"tfont")
    end
    if self.wifi~=nil then
        for radius=7,19,6 do
            for i=-16,16 do
                local angle=i*math.pi/64
                rect(593+radius*math.sin(angle),29-radius*math.cos(angle),2.3,2.3)
            end
        end
        bb:paintCircle(X(594),Y(30),math.max(1,round(scale*2.2)),B)
        if not self.wifi then
            line(581,11,602,32,W)
            line(585,8,606,29,W)
            line(583,10,604,31,B)
        end
    end
    rect(22,41,676,1)
    local greeting=now.hour<6 and "Buonanotte" or now.hour<18 and "Buongiorno" or "Buonasera"
    local who=G_reader_settings:readSetting("kanso_name","")
    label(who~="" and greeting..", "..who or greeting,23,82,465,37)
    rect(504,64,191,53);rect(501,61,191,53,W);box(501,61,191,53)
    local l,r=split("«"..self.quote:gsub("è","È"):gsub("à","À"):gsub("ì","Ì"):gsub("ò","Ò"):gsub("ù","Ù"):gsub("é","É").."»")
    label(l:upper(),506,r=="" and 86 or 76,181,12,"tfont",true)
    label(r:upper(),506,94,181,12,"tfont",true)
    local fav=G_reader_settings:readSetting("kanso_stars",{})[self.quote]
    rect(667,108,17,18,fav and B or W);box(667,108,17,18);rect(669,124,13,3,W)
    line(667,126,675,120,B);line(675,120,683,126,B)
    label("C O N T I N U A   A   L E G G E R E",23,138,322,17,"tfont")
    rect(344,139,353,1)
    local h=self.hero
    if h then
        image(h,104,161,173,263,true)
        if #h.title>15 then
            local l,r=split(h.title)
            label(l,332,182,365,27)
            label(r,332,217,365,27)
        else label(h.title,332,205,365,43) end
        label(h.author or "Autore non indicato",334,252,360,24,"NotoSerif-Italic.ttf")
        box(335,284,286,16)
        local ratio=h.r or 0
        rect(337,286,282*ratio,12)
        label(pct(ratio),624,292,78,20,serif,true)
        label(h.line1,335,h.line2 and 320 or 334,355,19)
        label(h.line2,335,345,355,19)
        rect(335,368,243,50)
        label("Riprendi  ›",335,392,243,25,serif,true,W)
        bb:paintCircle(X(636),Y(393),round(17*scale),B,math.max(1,round(3*scale)))
        label("i",611,392,50,21,serif,true)
    else
        label("La tua prossima lettura",30,234,660,33,serif,true)
        label("Apri un libro per ritrovarlo qui.",30,286,660,19,"cfont",true)
        rect(213,334,294,57);label("Apri la libreria",213,362,294,22,serif,true,W)
    end
    rect(22,446,676,1)
    label("I miei scaffali",23,471,334,30)
    label(self.num.." / "..self.pages,362,472,130,16,"cfont",true)
    label("Vedi tutti  ›",515,471,181,19,serif,true)
    local N=#self.shelves
    local paged=N>12
    local first=paged and floor((self.tab-1)/10)*10+1 or 1
    local count=math.max(1,math.min(paged and 10 or 12,N-first+1))
    local cols=count>6 and math.ceil(count/2) or count
    local extra=count>6 and 44 or 0
    local inset=paged and 48 or 0
    local hits={}
    self.shelfHits=hits
    self.shelfBottom=550+extra
    local function hit(left,top,width,height,index)
        hits[#hits+1]={x=left,y=top,w=width,h=height,index=index}
    end
    if paged then
        for side=0,1 do
            local u=side==0 and 22 or 652
            local target=side==0 and first-10 or first+10
            if target>=1 and target<=N then
                box(u,497,46,43+extra)
                label(side==0 and "‹" or "›",u,518+extra/2,46,27,serif,true)
                hit(u,495,46,55+extra,target)
            end
        end
    end
    for i=0,count-1 do
        local row=floor(i/cols)
        local ncol=math.min(cols,count-row*cols)
        local tw=(676-2*inset)/ncol
        local j=first+i
        local sel=j==self.tab
        local u=22+inset+(i%cols)*tw
        local v=497+row*44
        if sel then rect(u,v,tw,43) else box(u,v,tw,43) end
        label(N==0 and "Libreria" or self.shelves[j].name,u+4,v+21,tw-8,18,serif,true,sel and W or B)
        if N>0 then hit(u,v-2,tw,row==0 and extra>0 and 44 or 55,j) end
    end
    for i,v in ipairs(self.visible) do
        local u=26+(i-1)*170
        local width=round(156*(211-extra)/211)
        image(v,u+(156-width)/2,555+extra,width,211-extra,false)
        label(v.title,u,786,156,17,serif,true)
        label(v.dir and "Cartella  ›" or v.r and pct(v.r) or "Da iniziare",u,814,156,15,"cfont",true)
    end
    if #self.visible==0 then label(self.ok and "Nessun libro in questa cartella" or "Cartella non accessibile",25,680+extra/2,670,20,"cfont",true) end
    rect(22,835,676,2);rect(22,841,676,1)
    for i,s in ipairs({"Home","Libreria","RSS","Trasferisci","Statistiche","Opzioni"}) do
        local u=(i-1)*120
        local col=i==1 and W or B
        if i==1 then rect(u,854,120,76) else box(u,854,120,76) end
        for _,path in ipairs(icons[i]) do
            for j=1,#path-2,2 do line(u+60+path[j],879+path[j+1],u+60+path[j+2],879+path[j+3],col) end
        end
        label(s,u+2,911,116,16,serif,true,col)
    end
end
