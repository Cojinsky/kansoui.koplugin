local L=require("kanso_i18n")
local T=L.t
-- SPDX-License-Identifier: GPL-3.0-only
local BB=require("ffi/blitbuffer")
local Font=require("ui/font")
local Text=require("ui/widget/textwidget")
local Device=require("device")
local Screen=Device.screen
local B,W=BB.COLOR_BLACK,BB.COLOR_WHITE
local floor=math.floor
local function round(x) return floor(x+0.5) end
local function pct(r) return round(100*r).."%" end
local serif="NotoSerif-Bold.ttf"
local function cleanTitle(item)
    return (item.title:gsub("_"," "):gsub("%s+"," "):gsub("^ ",""):gsub(" $",""))
end
local function split(q)
    local k,dist=nil,math.huge
    for pos in q:gmatch("() ") do
        if math.abs(#q/2-pos)<dist then k,dist=pos,math.abs(#q/2-pos) end
    end
    if not k or #q<15 then return q,"" end
    return q:sub(1,k-1),q:sub(k+1)
end
local Solar=require("kansosolar")
local icons={
 {{-14,0,0,-13,14,0},{-10,-3,-10,12,-3,12,-3,3,3,3,3,12,10,12,10,-3}},
 {{-12,11,-12,-12,-6,-12,-6,11,-12,11},{-2,11,-2,-12},{2,-11,7,-12,13,10,8,11,2,-11}},
 {{-11,1,-7,2,-3,5,-2,10},{-11,-9,-4,-8,2,-5,7,0,10,10},{-11,9,-9,9}},
 {{0,-13,0,5},{-8,-3,0,5,8,-3},{-12,5,-12,12,12,12,12,5}},
 {{-12,12,-12,2,-7,2,-7,12,-1,12,-1,-5,4,-5,4,12,9,12,9,-12,14,-12,14,12,-12,12}},
 {{-13,-8,13,-8},{-13,0,13,0},{-13,8,13,8},{-6,-11,-6,-5},{6,-3,6,3},{-3,5,-3,11}},
 {{-12,-3,-9,-10,0,-13,9,-10,13,-2,10,8,2,13,-7,10,-12,4},{-12,-12,-12,-3,-4,-3},{0,-8,0,1,6,5}}
}
return function(self,bb,x,y)
    local a,b=self.dimen.w/720,self.dimen.h/930
    local scale=math.min(a,b)
    local unit=Screen:scaleBySize(100)/100
    local function X(n) return x+round(n*a) end
    local function Y(n) return y+round(n*b) end
    self.touchRegions={}
    local function hit(action,u,v,w,h,index)
        self.touchRegions[#self.touchRegions+1]={action=action,x=X(u),y=Y(v),w=X(u+w)-X(u),h=Y(v+h)-Y(v),index=index}
    end
    local function rect(u,v,w,h,c)
        if w>0 and h>0 then bb:paintRect(X(u),Y(v),math.max(1,X(u+w)-X(u)),math.max(1,Y(v+h)-Y(v)),c or B) end
    end
    local function box(u,v,w,h,c)
        bb:paintBorder(X(u),Y(v),round(w*a),round(h*b),math.max(1,round(1.4*scale)),c or B)
    end
    local function label(str,u,v,w,size,font,center,col)
        local f=require("kansofonts").face(font or serif,math.max(7,round(size*scale/unit))) or require("kansofonts").face("tfont",size)
        local t=Text:new{text=tostring(str or ""):gsub("[\r\n]+"," "),face=f,max_width=round(w*a),fgcolor=col or B}
        local dim=t:getSize()
        t:paintTo(bb,X(u)+(center and floor((round(w*a)-dim.w)/2) or 0),Y(v)-floor(dim.h/2))
        t:free()
    end
    local function line(u,v,j,k,c)
        local n=math.max(1,math.ceil(math.max(math.abs(j-u),math.abs(k-v))*scale))
        for i=0,n do rect(u+(j-u)*i/n,v+(k-v)*i/n,2,2,c) end
    end
    local function measure(s,size)
        local f=require("kansofonts").face("cfont",math.max(7,round(size*scale/unit))) or require("kansofonts").face("tfont",size)
        local t=Text:new{text=s,face=f}
        local width=t:getSize().w/a
        t:free()
        return width
    end
    local function rounded(u,v,w,h,c,radius,fill)
        c=c or B
        local r=math.min(h/2,w/2,radius or h/2)
        if fill then
            for yy=0,math.floor(h) do
                local dy=math.max(0,r-yy,yy-(h-r))
                local inset=r-math.sqrt(math.max(0,r*r-dy*dy))
                rect(u+inset,v+yy,w-2*inset,1,fill)
            end
        end
        line(u+r,v,u+w-r,v,c);line(u+r,v+h,u+w-r,v+h,c)
        line(u,v+r,u,v+h-r,c);line(u+w,v+r,u+w,v+h-r,c)
        for _,q in ipairs({{u+r,v+r,-1,-1},{u+w-r,v+r,1,-1},{u+r,v+h-r,-1,1},{u+w-r,v+h-r,1,1}}) do
            local px,py=q[1]+q[3]*r,q[2]
            for j=1,16 do local t=j*math.pi/32;local x,y=q[1]+q[3]*r*math.cos(t),q[2]+q[4]*r*math.sin(t);line(px,py,x,y,c);px,py=x,y end
        end
    end
    local function closeIcon(u,v)
        box(u,v,17,17,B);line(u+4,v+4,u+13,v+13,B);line(u+13,v+4,u+4,v+13,B)
    end
    local function saveIcon(u,v)
        box(u,v,17,17,B);box(u+4,v+1,9,6,B);box(u+4,v+10,9,6,B)
    end
    -- Project two independent faces onto a shared hinge. Only fresh, unrotated
    -- BB8 buffers are indexed directly, never the device framebuffer.
    local function book(item,img,u,v,w,h)
        local fw,fh=round(w*a),round(h*b)
        local sw=round(math.min(29,23+(tonumber(item.pages) or 0)/80)*a)
        local pad=round(43*a)
        local left=pad+sw
        local width,height=left+fw,fh+round(10*b)
        local cached=item.kansoBook
        if not cached or cached.source~=img or cached.width~=width or cached.height~=height then
            local out=BB.new(width,height,BB.TYPE_BB8)
            out:fill(W)
            local face=BB.new(fw,fh,BB.TYPE_BB8)
            local spine=BB.new(sw,fh,BB.TYPE_BB8)
            spine:fill(W)
            local function printAt(dst,str,cx,cy,limit,size,font,ink)
                local f=require("kansofonts").face(font,math.max(7,round(size*scale/unit)))
                local t=Text:new{text=tostring(str):gsub("[\r\n]+"," "),face=f,
                    max_width=limit,fgcolor=ink or B}
                local dim=t:getSize()
                t:paintTo(dst,round(cx-dim.w/2),round(cy-dim.h/2))
                t:free()
            end
            if img then
                local src=img
                if img:getWidth()~=fw or img:getHeight()~=fh then src=img:scale(fw,fh) end
                face:fill(W)
                face:blitFrom(src,0,0,0,0,fw,fh)
                if src~=img then src:free() end
            else
                -- A typeset cover for documents without embedded artwork.
                face:fill(BB.Color8(241))
                local edge=math.max(1,round(scale))
                face:paintBorder(round(fw*.07),round(fh*.045),round(fw*.86),round(fh*.91),edge,B)
                local function rule(pos,len)
                    face:paintRect(round(fw*(1-len)/2),round(fh*pos),round(fw*len),edge,B)
                end
                local l,r=split(cleanTitle(item))
                local ext=(item.path:match("%.([%w]+)$") or "Libro"):upper()
                printAt(face,ext,fw/2,fh*.16,round(fw*.7),12,"cfont")
                rule(.215,.24)
                printAt(face,l,fw/2,fh*(r=="" and .46 or .405),round(fw*.78),18,serif)
                if r~="" then printAt(face,r,fw/2,fh*.51,round(fw*.78),18,serif) end
                rule(.62,.42)
                if item.author and item.author~="" then
                    printAt(face,item.author,fw/2,fh*.71,round(fw*.76),12,"cfont")
                end
                -- Small open-book mark.
                for i=-round(fw*.105),round(fw*.105) do
                    local t=math.abs(i)/(fw*.105)
                    local y0=round(fh*(.845-.012*t*(2-t)))
                    local len=round(fh*.048)
                    local thick=(i==0 or math.abs(i)==round(fw*.105)) and len or edge
                    face:paintRect(floor(fw/2)+i,y0,1,thick,B)
                    face:paintRect(floor(fw/2)+i,y0+len,1,edge,B)
                end
            end
            local band=BB.new(fh,sw,BB.TYPE_BB8)
            band:fill(W)
            -- A separate number stays visible even when the spine title is clipped.
            local title=cleanTitle(item)
            local stem,number=title:match("^(.-)%s+(%d%d?%d?)$")
            local begin=round(.055*fh)
            if number then
                title=stem
                printAt(band,number,fh*.108,sw/2,round(fh*.137),13,serif)
                band:paintRect(round(fh*.19),round(sw*.18),math.max(1,round(scale)),round(sw*.64),B)
                begin=round(.22*fh)
            end
            local limit=round(fh*.945)-begin
            local size=math.min(14,math.max(10,limit/(math.max(1,#title)*.56*scale)))
            printAt(band,title,begin+limit/2,sw/2,limit,size,serif)
            local rotated=band:rotatedCopy(90)
            spine:blitFrom(rotated,0,0,0,0,sw,fh)
            rotated:free()
            band:free()
            local dst=out.data
            local frontDrop,spineDrop=.15,.068
            for i=0,width-1 do
                local back=i<left
                local t=back and (left-i)/left or (i-left)/fw
                local cy=fh-1-fh*t*(back and .048 or frontDrop*.5)
                local radius=math.max(1,round(10*b))
                for j=math.max(0,round(cy)-radius),math.min(height-1,round(cy)+radius) do
                    local fade=math.max(0,1-((j-cy)/radius)^2)*(1-t)
                    dst[j*tonumber(out.pixel_stride)+i].a=round(255-84*fade*fade)
                end
            end
            local function project(src,n,offset,back)
                local pixels=src.data
                for i=0,n-1 do
                    local t=(back and n-1-i or i)/(n-1)
                    local drop=back and spineDrop or frontDrop
                    local ratio=1-drop*t
                    local inset=(1-ratio)*(fh-1)/2
                    local top=floor(inset)
                    local span=fh-1-2*top
                    local p=t*(1-drop)/ratio
                    local sx=math.min(n-1,math.max(0,(back and 1-p or p)*(n-1)))
                    local ix=math.min(n-2,floor(sx))
                    local frac=sx-ix
                    local shade=1
                    if back then
                        shade=.65+.26*math.sin(math.pi*t)^.75
                    elseif i<.052*n then
                        shade=.91+.09*math.cos(math.pi*2*i/(.052*n))
                    end
                    local edge=(back and i==0) or (not back and i==n-1)
                    for j=0,span do
                        local sy=math.max(0,math.min(fh-1,(top+j-inset)/ratio))
                        local iy=math.min(fh-2,floor(sy))
                        local f=sy-iy
                        local stride=tonumber(src.pixel_stride)
                        local k=iy*stride+ix
                        local upper=pixels[k].a*(1-frac)+pixels[k+1].a*frac
                        local lower=pixels[k+stride].a*(1-frac)+pixels[k+stride+1].a*frac
                        local val=(upper*(1-f)+lower*f)*shade
                        local at=(top+j)*tonumber(out.pixel_stride)+offset+i
                        if edge then val=val*.55 end
                        -- Blend the very edge into the paper/shadow at fractional coverage.
                        if j==0 or j==span then
                            local f0=inset-top
                            val=val*.55*(1-f0)+dst[at].a*f0
                        elseif j==1 or j==span-1 then
                            val=val*(1-.45*(inset-top))
                        end
                        dst[at].a=round(val)
                    end
                end
            end
            project(spine,sw,pad,true)
            project(face,fw,left,false)
            spine:free()
            face:free()
            if cached then cached.buffer:free() end
            cached={source=img,width=width,height=height,buffer=out}
            item.kansoBook=cached
        end
        bb:blitFrom(cached.buffer,X(u)-left,Y(v),0,0,width,height)
    end
    local function image(item,u,v,w,h,hero)
        local img=not G_reader_settings:isTrue("kanso_text") and self.cache[item.path]
        if hero then return book(item,img,u,v,w,h) end
        rect(u,v,w,h,W)
        if img then
            local ww,hh=round(w*a),round(h*b)
            local use=img
            if ww~=img:getWidth() or hh~=img:getHeight() then use=img:scale(ww,hh) end
            bb:blitFrom(use,X(u),Y(v),0,0,ww,hh)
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
        box(u,v,w,h)
    end
    rect(0,0,720,930,W)
    if self.historyView then
        label(T("Cronologia").." ("..#self.items..")",25,35,670,28)
        for i,v in ipairs(self.visible) do
            local u=20+230*((i-1)%3)
            local top=65+240*floor((i-1)/3)
            image(v,u+48,top,134,145,false)
            local progress,pages,ratio=require("kansoprogress").describe(v)
            local total=pages and pages:match("/ (%d+)") or tonumber(v.pages)
            local title=cleanTitle(v)
            if G_reader_settings:readSetting("kanso_history_title","Breve")=="Breve" then
                local number=title:match("[#]%s*(%d+)")
                local vol=title:match("[Vv]ol%.?%s*(%d+)") or title:match("(%d+)%s*$")
                if title:lower():find("aomanju",1,true) then
                    title="Aomanju"..(vol and " – Vol. "..vol or "")
                elseif number then title=title:match("^(.-)#").."#"..number
                else title=title:match("^(.-)%s+|%s+") or title end
            end
            local lines,current={},""
            for word in title:gmatch("%S+") do
                local candidate=current=="" and word or current.." "..word
                if current~="" and measure(candidate,15)>204 and #lines<2 then
                    lines[#lines+1]=current;current=word
                else current=candidate end
            end
            if current~="" then lines[#lines+1]=current end
            for j,str in ipairs(lines) do
                local size=15
                while size>11 and measure(str,size)>200 do size=size-1 end
                label(str,u,top+157+(j-1)*17,210,size,"cfont",true)
            end
            local info=(ratio and math.floor(ratio*100).."%" or progress or "")
            local suffix=pages and (" · "..pages:gsub("%s*/%s*","/")) or (total and (" · "..total.." p.") or "")
            local iy=top+157+math.max(1,#lines)*17
            if v.author and v.author:match("%S") then
                label(v.author,u,iy,210,12,"cfont",true)
                iy=iy+17
            end
            -- Use a real bundled bold face, independent of the UI font override.
            local size=math.max(7,round(15.4*scale/unit))
            local ok,f=pcall(Font.getFace,Font,"NotoSans-Bold.ttf",size)
            if not ok or not f then f=Font:getFace("NotoSerif-Bold.ttf",size) end
            local t=Text:new{text=info..suffix,face=f,max_width=round(210*a),fgcolor=B}
            local dim=t:getSize()
            t:paintTo(bb,X(u)+floor((round(210*a)-dim.w)/2),Y(iy)-floor(dim.h/2))
            t:free()
            hit("book",u,top,210,230,i)
        end
        for j=0,12 do rect(25+j,805-j/2,1,j+1,self.num>1 and B or BB.Color8(185)) end; if self.num>1 then hit("prev",12,790,60,45) end
        label(T("Pagina").." "..self.num.." / "..self.pages,90,817,540,19,"cfont",true)
        for j=0,12 do rect(680-j,805-j/2,1,j+1,self.num<self.pages and B or BB.Color8(185)) end; if self.num<self.pages then hit("next",648,790,60,45) end
    elseif self.library then
        label(T("Libreria"),25,35,430,32)
        box(470,12,225,47)
        label(T("Gestione cartelle"),475,35,215,17,"cfont",true)
        hit("manageFolders",470,12,225,47)
        label(#self.items.." "..T("documenti").." · "..self.num.." / "..self.pages,25,78,670,18,"cfont")
        for i,v in ipairs(self.visible) do
            local u=30+230*((i-1)%3)
            local top=110+350*floor((i-1)/3)
            image(v,u+25,top,160,235,false)
            local l,r=v.title:match("^(.-) – (.+)$")
            if not l or measure(l,17)>210 then l,r=split(v.title) end
            local ls,rs=17,16
            while ls>11 and measure(l,ls)>200 do ls=ls-1 end
            while rs>11 and measure(r,rs)>200 do rs=rs-1 end
            label(l,u,top+257,210,ls,serif,true)
            label(r,u,top+280,210,rs,serif,true)
            local mode=G_reader_settings:readSetting("kanso_library_progress","Pagine")
            local progress,pages,ratio=require("kansoprogress").describe(v)
            local info=require("kansoprogress").inline(T(progress),mode~="Percentuale" and pages or nil)
            local size=math.max(7,round(15.4*scale/unit))
            local ok,f=pcall(Font.getFace,Font,"NotoSans-Bold.ttf",size)
            if not ok or not f then f=Font:getFace("NotoSerif-Bold.ttf",size) end
            local t=Text:new{text=info,face=f,max_width=round(210*a),fgcolor=B}
            local dim=t:getSize()
            t:paintTo(bb,X(u)+floor((round(210*a)-dim.w)/2),Y(top+302)-floor(dim.h/2))
            t:free()
            if mode=="Barra" and ratio then
                rect(u+35,top+320,140,4,BB.Color8(190))
                if ratio>0 then rect(u+35,top+320,math.max(1,140*ratio),4,B) end
            end
            hit("book",u,top,210,330,i)
        end
        label("‹",12,817,40,30,serif,true);hit("prev",12,790,40,45)
        label("›",668,817,40,30,serif,true);hit("next",668,790,40,45)
        local alphabet="#ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        local step=616/#alphabet
        local active=self.selectedLetter or (self.visible[1] and require("kansolibrary").initial(self.visible[1].title))
        for i=1,#alphabet do
            local letter=alphabet:sub(i,i)
            local u=52+(i-1)*step
            local enabled=self.libraryIndex and self.libraryIndex[letter]
            label(letter,u,817,step,15,"cfont",true,enabled and B or BB.Color8(185))
            if enabled then
                hit("alphabet",u,790,step,45,letter)
                if active==letter then rect(u+3,829,step-6,2,B) end
            end
        end
    else
    local now=os.date("*t")
    local days={"Dom","Lun","Mar","Mer","Gio","Ven","Sab"}
    local months={"gen","feb","mar","apr","mag","giu","lug","ago","set","ott","nov","dic"}
    -- Reserve the corners for the Kindle sleep overlay.
    label((self.sleeping and "" or os.date("%H:%M").."    ")..T(days[now.wday]).." "..now.day.." "..T(months[now.month]),94,21,254,19)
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
        hit("light",357,0,108,41)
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
        hit("wifi",570,0,57,41)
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
    hit("menu",0,0,350,41)
    rect(22,41,676,1)
    local greeting=now.hour<6 and "Buonanotte" or now.hour<18 and "Buongiorno" or "Buonasera"
    local who=G_reader_settings:readSetting("kanso_name","")
    label(who~="" and T(greeting)..", "..who or T(greeting),23,82,465,37)
    rect(504,59,191,67);rect(501,56,191,67,W);box(501,56,191,67)
    local l,r=split("«"..self.quote:gsub("è","È"):gsub("à","À"):gsub("ì","Ì"):gsub("ò","Ò"):gsub("ù","Ù"):gsub("é","É").."»")
    label(l:upper(),506,r=="" and 79 or 70,181,12,"tfont",true)
    label(r:upper(),506,86,181,12,"tfont",true)
    label(self.quoteAuthor or "",506,108,155,11,"cfont",true)
    hit("quote",501,56,191,52)
    hit("star",650,108,42,23)
    local fav=G_reader_settings:readSetting("kanso_stars",{})[self.quote]
    rect(667,108,17,18,fav and B or W);box(667,108,17,18);rect(669,124,13,3,W)
    line(667,126,675,120,B);line(675,120,683,126,B)
    label(T("C O N T I N U A   A   L E G G E R E"),23,138,322,17,"tfont")
    rect(344,139,353,1)
    local h=self.hero
    if h then
        hit("hero",22,150,570,285)
        hit("info",600,365,90,60)
        image(h,104,161,173,263,true)
        local heading=cleanTitle(h)
        if #heading>15 then
            local lines,line={},""
            for word in heading:gmatch("%S+") do
                if #line+#word>25 and line~="" and #lines<2 then
                    lines[#lines+1]=line;line=word
                else line=line=="" and word or line.." "..word end
            end
            lines[#lines+1]=line
            for i,v in ipairs(lines) do label(v,332,169+(i-1)*25,365,23) end
        else label(heading,332,205,365,43) end
        label(h.author or T("Autore non indicato"),334,252,360,24,"NotoSerif-Italic.ttf")
        box(335,284,286,16)
        local ratio=h.r or 0
        rect(337,286,282*ratio,12)
        label(pct(ratio),624,292,78,20,serif,true)
        label(h.line1,335,h.line2 and 320 or 334,355,19)
        label(h.line2,335,345,355,19)
        rect(335,368,243,50)
        label(T("Riprendi  ›"),335,392,243,25,serif,true,W)
        bb:paintCircle(X(636),Y(393),round(17*scale),B,math.max(1,round(3*scale)))
        label("i",611,392,50,21,serif,true)
    else
        hit("browseRoot",213,334,294,57)
        label(T("La tua prossima lettura"),30,234,660,33,serif,true)
        label(T("Apri un libro per ritrovarlo qui."),30,286,660,19,"cfont",true)
        rect(213,334,294,57);label(T("Apri la libreria"),213,362,294,22,serif,true,W)
    end
    rect(22,446,676,1)
    label(T("I miei scaffali"),23,471,314,30)
    if self.pages>1 then
        if self.num>1 then
            line(375,461,364,471,B);line(364,471,375,481,B)
        end
        label(self.num.." / "..self.pages,387,472,76,16,"cfont",true)
        if self.num<self.pages then
            line(475,461,486,471,B);line(486,471,475,481,B)
        end
    end
    label(T("Vedi tutti  ›"),515,471,181,19,serif,true)
    hit("browse",515,447,181,48)
    if self.num>1 then hit("prev",340,447,55,48) end
    if self.num<self.pages then hit("next",455,447,55,48) end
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
    local function shelfHit(left,top,width,height,index)
        hits[#hits+1]={x=left,y=top,w=width,h=height,index=index}
        hit("shelf",left,top,width,height,index)
    end
    if paged then
        for side=0,1 do
            local u=side==0 and 22 or 652
            local target=side==0 and first-10 or first+10
            if target>=1 and target<=N then
                box(u,497,46,43+extra)
                label(side==0 and "‹" or "›",u,518+extra/2,46,27,serif,true)
                shelfHit(u,495,46,55+extra,target)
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
        label(N==0 and T("Libreria") or self.shelves[j].name,u+4,v+21,tw-8,18,serif,true,sel and W or B)
        if N>0 then shelfHit(u,v-2,tw,row==0 and extra>0 and 44 or 55,j) end
    end
    local function seriesCard(v,u,top,height)
        local total=#v.volumes
        local w=round(height*.69)
        local left=u+(156-w)/2
        local count=math.min(total,6)
        local step=(w-12)/count
        local rise=round(height*.15)
        -- Page blocks and spines behind the front of the slipcase.
        rect(left,top+rise-8,w,height-rise+8,B)
        for j=0,count-1 do
            local x0=left+6+j*step
            local shade=BB.Color8(j%2==0 and 100 or 142)
            rect(x0,top,step-1,rise,shade)
            rect(x0+2,top+1,step-5,rise*.55,BB.Color8(232))
            for k=1,3 do
                rect(x0+2+(step-5)*k/4,top+1,.6,rise*.54,BB.Color8(185))
            end
            rect(x0+2,top+rise*.64,1,rise*.32,BB.Color8(185))
        end
        local ch=height-rise
        local cw=round(ch*.74)
        image(v.cover,left+(w-cw)/2,top+rise,cw,ch,false)
        local badge=tostring(v.finished or "…").."/"..total
        local title1,title2=split(require("kansolibrary").seriesTitle(v.title))
        label(title1,u+4,top+height+(title2=="" and 22 or 12),148,16,serif,true)
        if title2~="" then label(title2,u+4,top+height+33,148,15,serif,true) end
        label(badge.."  ·  "..T("Serie").."  ›",u,top+height+(title2=="" and 44 or 54),156,13,"cfont",true)
    end
    for i,v in ipairs(self.visible) do
        hit("book",26+(i-1)*170,555+extra,156,275-extra,i)
        if v.volumes then
            seriesCard(v,26+(i-1)*170,555+extra,211-extra)
        else
            local u=26+(i-1)*170
            local width=round(156*(211-extra)/211)
            image(v,u+(156-width)/2,555+extra,width,211-extra,false)
            label(v.title,u,786,156,17,serif,true)
            label(v.dir and T("Cartella  ›") or v.r and pct(v.r) or T("Da iniziare"),u,814,156,15,"cfont",true)
        end
    end
    if #self.visible==0 then label(self.ok and T("Nessun libro in questa cartella") or T("Cartella non accessibile"),25,680+extra/2,670,20,"cfont",true) end
    end
    rect(22,835,676,2);rect(22,841,676,1)
    local dock=require("kansolibrary").dock()
    local dw=720/#dock
    for i,s in ipairs(dock) do
        local u=(i-1)*dw
        local id=s.id
        hit("dock",u,854,dw,76,id-1)
        local selected=(self.dockPanel and self.dockPanel.id==id) or (not self.dockPanel and ((self.historyView and id==7) or (self.library and not self.historyView and id==2) or (not self.library and id==1)))
        local col=selected and W or B
        if selected then
            for yy=0,63 do local rr=10;local dy=math.max(0,rr-yy,yy-(63-rr));local inset=rr-math.sqrt(math.max(0,rr*rr-dy*dy));rect(u+5+inset,860+yy,dw-10-2*inset,1,BB.Color8(65)) end
        end
        if Solar.draw(bb,X(u+dw/2),Y(879),32*scale,Solar.dock[id],selected) then
        elseif id==7 then require("kansoicons").draw(bb,X(u+dw/2),Y(879),scale,8,false,selected) else
        for _,path in ipairs(icons[id]) do
            for j=1,#path-2,2 do line(u+dw/2+path[j],879+path[j+1],u+dw/2+path[j+2],879+path[j+3],col) end
        end
        end
        label(T(s.name),u+2,911,dw-4,math.min(16,16*dw/120),serif,true,col)
    end
    if self.topQuick and not self.dockPanel then
        rect(0,0,720,215,W)
        local function circle(cx,cy,r,col)
            for yy=-r,r do local dx=math.sqrt(r*r-yy*yy);rect(cx-dx,cy+yy,2*dx+1,1,col) end
        end
        local function path(cx,cy,pts,col)
            for j=1,#pts-2,2 do line(cx+pts[j],cy+pts[j+1],cx+pts[j+2],cy+pts[j+3],col) end
        end
        local function sliders(cx,cy)
            for j=-1,1 do local xx=cx+j*10;line(xx,cy-15,xx,cy+15,B);circle(xx,cy+j*6,4,B);circle(xx,cy+j*6,2,W) end
        end
        local function glyph(i,cx,cy)
            if i==1 then
                for _,r in ipairs({7,14,21}) do local px,py;for j=0,20 do local t=math.pi*(.22+.56*j/20);local xx,yy=cx+r*math.cos(t),cy+12-r*math.sin(t);if px then line(px,py,xx,yy,B) end;px,py=xx,yy end end
                circle(cx,cy+12,3,B)
                if self.wifi==false then line(cx-17,cy-17,cx+17,cy+17,B) end
            elseif i==2 then path(cx,cy,{-11,15,-11,-15,11,-15,11,15,0,7,-11,15})
            elseif i==3 then circle(cx,cy,9,B);for j=0,7 do local t=j*math.pi/4;line(cx+13*math.cos(t),cy+13*math.sin(t),cx+19*math.cos(t),cy+19*math.sin(t),B) end
            elseif i==4 then circle(cx,cy,17,B);circle(cx+8,cy-7,16,BB.Color8(232))
            elseif i==5 then
                local px,py;for j=0,32 do local t=math.pi*(.65+1.7*j/32);local xx,yy=cx+15*math.cos(t),cy+15*math.sin(t);if px then line(px,py,xx,yy,B) end;px,py=xx,yy end
                line(cx,cy-19,cx,cy-3,B)
            else sliders(cx,cy) end
        end
        local tw=720/7
        box(0,0,tw,58)
        if not Solar.draw(bb,X(tw/2),Y(29),38*scale,"toggles",false) then sliders(tw/2,29) end
        local Icon=require("ui/widget/iconwidget")
        local nativeIcons={"appbar.filebrowser","kansoui.menu","appbar.settings","appbar.tools","appbar.search","appbar.menu"}
        for i,name in ipairs(nativeIcons) do
            local args={icon=name,width=round(38*scale),height=round(38*scale),alpha=true}
            if name=="kansoui.menu" then args.file=self.owner.path.."/kansoui.menu.svg" else args.file=Solar.path(name) end
            local widget=Icon:new(args)
            local dim=widget:getSize()
            widget:paintTo(bb,X((i+.5)*tw)-floor(dim.w/2),Y(29)-floor(dim.h/2))
            widget:free()
        end
        line(tw,58,720,58,B)
        local names={"Wi-Fi","Segnalibri","Luminosità","Modalità notte","Alimentazione","Impostazioni"}
        for i,name in ipairs(names) do
            local cx=(i-.5)*120
            circle(cx,99,22,BB.Color8(225));require("kansoicons").draw(bb,X(cx),Y(99),scale*.82,i,false,false,BB.Color8(225))
            if i==1 and self.wifi==false then line(cx-13,86,cx+13,112,B) end
            local title=T(name);local size=14
            while measure(title,size)>114 and size>11 do size=size-1 end
            label(title,cx-58,139,116,size,"cfont",true)
        end
        path(48,185,{-13,7,0,-6,13,7})
        local battery=Device:hasBattery() and tostring(Device:getPowerDevice():getCapacity()).."%" or ""
        label(os.date("%H:%M").."  ·  "..battery,450,185,250,16,"cfont",true)
        line(0,214,720,214,B)
        return
    end
    local panel=self.dockPanel
    if panel then
        local dockHits={}
        for _,r in ipairs(self.touchRegions) do if r.action=="dock" then dockHits[#dockHits+1]=r end end
        self.touchRegions=dockHits
        -- Paint a clean modal surface above the persistent dock. Never expose a parent panel.
        rect(0,0,720,854,W)
        local layout=require("kansodockpanel").layout(panel)
        local u,v,w,h=layout.x,layout.y,layout.w,layout.h
        rect(u,v,w,h,W)
        rounded(u,v,w,h,BB.Color8(190),12)
        rect(330,v+10,60,3,BB.Color8(140))
        if not Solar.draw(bb,X(u+30),Y(v+40),32*scale,Solar.dock[panel.id],false) then
        for _,path in ipairs(icons[panel.id]) do
            for j=1,#path-2,2 do line(u+30+path[j],v+40+path[j+1],u+30+path[j+2],v+40+path[j+3],B) end
        end
        end
        label(L.row(panel.title),u+55,v+40,w-(panel.save and 255 or 165),22,"cfont")
        rounded(u+w-105,v+22,98,36,BB.Color8(150),18,BB.Color8(225))
        if not Solar.draw(bb,X(u+w-85),Y(v+40),18*scale,"close",false) then line(u+w-91,v+34,u+w-79,v+46,B);line(u+w-79,v+34,u+w-91,v+46,B) end
        label(T("Chiudi"),u+w-70,v+40,62,17,"cfont",true)
        if panel.save then
            saveIcon(u+w-184,v+31)
            label(T("Salva"),u+w-161,v+40,60,17,"cfont",true)
            hit("orderSave",u+w-190,v+15,90,50)
        end
        hit("panelClose",u+w-100,v+15,100,50)
        rect(u+16,v+67,w-32,1,BB.Color8(140))
        for i,row in ipairs(panel.rows) do
            local top=v+68+(i-1)*layout.row
            if panel.dropdown==i then rect(u+1,top,w-2,layout.row,BB.Color8(220)) end
            if row.choice then
                local name=T(row.choice.title)
                local value=T(tostring(row.choice.current))
                for _,option in ipairs(row.choice.options) do if option[1]==row.choice.current then value=T(option[2]);break end end
                local size=19
                local available=w-90
                local nw,vw=measure(name,size),measure(value,size)+16
                while nw+vw+12>available and size>12 do size=size-1;nw=measure(name,size);vw=measure(value,size)+16 end
                nw=math.min(nw,math.max(30,available-vw-12))
                label(name,u+24,top+layout.row/2,nw+2,size,"cfont")
                local bx=u+24+nw+10
                local bh=math.min(layout.row-8,size+6)
                rounded(bx,top+(layout.row-bh)/2,vw,bh,BB.Color8(150),bh/2,BB.Color8(225))
                label(value,bx+5,top+layout.row/2,vw-10,size,"cfont",true)
            else
                if row.up then
                    local cy=top+layout.row/2
                    for j=0,10 do rect(u+34-j,cy-12+j,2*j+1,1,B) end
                    rect(u+30,cy-2,9,13,B)
                end
                label(row.raw and row[1] or L.row(row[1]),u+(row.up and 55 or 24),top+layout.row/2,w-(panel.ordering and 170 or 100),19,row.up and "NotoSerif-Bold.ttf" or "cfont")
            end
            if panel.ordering then
                label("↑",u+w-125,top+layout.row/2,48,24,"cfont",true)
                label("↓",u+w-65,top+layout.row/2,48,24,"cfont",true)
                hit("orderUp",u+w-135,top,60,layout.row,i)
                hit("orderDown",u+w-75,top,65,layout.row,i)
            else
                label(row.choice and "⌄" or "›",u+w-42,top+layout.row/2,24,24,"cfont",true)
            end
            rect(u+16,top+layout.row,w-32,1,BB.Color8(195))
            hit("panelRow",u,top,w,layout.row,i)
        end
        if panel.folder or panel.pager then
            local cy=v+68+#panel.rows*layout.row+24
            for _,dir in ipairs({-1,1}) do
                local cx=dir==-1 and u+50 or u+w-50
                local enabled=panel.page+dir>=1 and panel.page+dir<=panel.pages
                local ink=enabled and B or BB.Color8(190)
                for j=0,13 do rect(cx+dir*(13-j),cy-j,2,2*j+1,ink) end
                rect(cx+(dir==-1 and 0 or -15),cy-5,15,11,ink)
                if enabled then hit(dir==-1 and "folderPrev" or "folderNext",cx-35,cy-22,70,44) end
            end
            label(panel.page.." / "..panel.pages,u+100,cy,w-200,19,"cfont",true)
        end
        local selected=panel.dropdown and panel.rows[panel.dropdown]
        if selected and selected.choice then
            local choice=selected.choice
            local menu=require("kansodropdown").layout(layout,panel.dropdown,#choice.options)
            self.touchRegions={}
            rect(menu.x,menu.y,menu.w,menu.h,W)
            box(menu.x,menu.y,menu.w,menu.h,BB.Color8(80))
            for j,option in ipairs(choice.options) do
                local top=menu.y+(j-1)*menu.row
                if j>1 then rect(menu.x+8,top,menu.w-16,1,BB.Color8(150)) end
                if option[1]==choice.current then label("✓",menu.x+8,top+menu.row/2,30,20,"cfont",true) end
                label(T(option[2]),menu.x+40,top+menu.row/2,menu.w-48,19,"cfont")
                hit("dropdownChoice",menu.x,top,menu.w,menu.row,j)
            end
        end
        return
    end
    local p=self.popup
    if p then
        local u,v,w,h=p.x,p.y,p.w,p.h
        rect(u+5,v+6,w,h,BB.Color8(105))
        rect(u,v,w,h,W)
        box(u,v,w,h)
        label(p.group.title,u+21,v+32,w-100,25,serif)
        local total=#p.group.volumes
        local summary=total==1 and "1 "..T("volume") or total.." "..T("volumi")
        if type(p.group.finished)=="number" then
            summary=summary.."   ·   "..p.group.finished.."/"..total.." "..T("completati")
        end
        label(summary,u+21,v+63,w-100,16,"cfont")
        local cx,cy=u+w-36,v+37
        closeIcon(cx-9,cy-9)
        rect(u+21,v+79,w-42,1,BB.Color8(165))
        for _,cell in ipairs(p.cells) do
            local x0,y0=cell.x,cell.y
            image(cell.book,x0,y0,cell.w,cell.h,false)
            rect(x0,y0+cell.h-28,cell.w,28,B)
            label(cell.title,x0+4,y0+cell.h-14,cell.w-8,16,serif,true,W)
        end
        local baseline=v+h-37
        label(T("Pagina").." "..p.page.." "..T("di").." "..p.pages,u+148,baseline,w-296,17,"cfont",true)
        if p.pages>1 then
            for side=0,1 do
                local enabled=side==0 and p.page>1 or side==1 and p.page<p.pages
                local color=enabled and B or BB.Color8(195)
                local left=side==0 and u+21 or u+w-143
                box(left,baseline-22,122,44,color)
                local center=left+61
                local shift=side==0 and 5 or -5
                line(center+shift,baseline-10,center-shift,baseline,color)
                line(center-shift,baseline,center+shift,baseline+10,color)
            end
        end
    end
end
