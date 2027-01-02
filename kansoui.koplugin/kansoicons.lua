local BB=require("ffi/blitbuffer")
local M={}
local B,W=BB.COLOR_BLACK,BB.COLOR_WHITE
function M.draw(bb,x,y,s,id,marked,reverse,background)
    local solar=require("kansosolar")
    if not marked and solar.quick[id] and solar.draw(bb,x,y,38*s,solar.quick[id],reverse) then return end
    local ink,paper=reverse and W or B,background or (reverse and B or W)
    local function dot(a,b,r,c)
        local cx,cy=x+a*s,y+b*s
        local rr=math.max(1,r*s)
        for j=-math.floor(rr),math.floor(rr) do
            local dx=math.sqrt(math.max(0,rr*rr-j*j))
            bb:paintRect(math.floor(cx-dx),math.floor(cy+j),math.max(1,math.floor(2*dx+1)),1,c)
        end
    end
    local function line(a,b,c,d)
        local n=math.max(1,math.ceil(math.max(math.abs(c-a),math.abs(d-b))*s))
        for j=0,n do dot(a+(c-a)*j/n,b+(d-b)*j/n,1.35,ink) end
    end
    local function path(t) for j=1,#t-2,2 do line(t[j],t[j+1],t[j+2],t[j+3]) end end
    local function arc(cx,cy,r,a,b)
        local px,py
        for j=0,48 do local t=a+(b-a)*j/48;local xx,yy=cx+r*math.cos(t),cy+r*math.sin(t);if px then line(px,py,xx,yy) end;px,py=xx,yy end
    end
    if id==1 then
        for _,r in ipairs({7,13,19}) do arc(0,10,r,math.pi*1.22,math.pi*1.78) end;dot(0,10,2,ink)
    elseif id==2 then
        if marked then for j=-10,10 do local bottom=j<0 and 8 or 8;line(j*.75,-12,j*.75,bottom+math.abs(j)*.4) end end
        path({-9,13,-9,-13,9,-13,9,13,0,7,-9,13})
    elseif id==3 then
        arc(0,0,7,0,2*math.pi);for j=0,7 do local t=j*math.pi/4;line(11*math.cos(t),11*math.sin(t),16*math.cos(t),16*math.sin(t)) end
    elseif id==4 then
        arc(0,0,13,.05,4.35);arc(8,-5,12,1.25,3.8)
    elseif id==5 then arc(0,1,13,-.95,4.09);line(0,-16,0,-2)
    elseif id==6 then
        for j=-1,1 do local yy=j*9;line(-15,yy,15,yy);local xx=j*5;dot(xx,yy,4,ink);dot(xx,yy,2,paper) end
    elseif id==7 then path({-3,-12,-13,-12,-13,12,-3,12});path({-5,0,13,0,6,-7});path({13,0,6,7})
    elseif id==8 then
        arc(0,0,13,-2.55,3.0);path({-13,-13,-13,-4,-4,-4});path({0,-8,0,0,7,5})
    end
end
return M
