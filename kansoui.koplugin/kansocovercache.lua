-- SPDX-License-Identifier: GPL-3.0-only
local lfs=require("libs/libkoreader-lfs")
local C={}
local log=require("logger")
local function directory()
    local d=require("datastorage"):getDataDir().."/kanso-covers-v1"
    lfs.mkdir(d)
    return d
end
local function hash(s)
    local a,b=1,7
    for i=1,#s do a=(a*131+s:byte(i))%2147483647;b=(b*137+s:byte(i))%2147483629 end
    return string.format("%08x%08x",a,b)
end
local function trim(d)
    local rows={}
    for n in lfs.dir(d) do
        if n:match("^%x+%.png$") then
            local p=d.."/"..n
            rows[#rows+1]={p=p,t=lfs.attributes(p,"modification") or 0}
        end
    end
    table.sort(rows,function(a,b)return a.t>b.t end)
    for i=129,#rows do os.remove(rows[i].p);os.remove(rows[i].p..".key") end
end
function C.clear()
    pcall(function()
        local d=directory()
        for n in lfs.dir(d) do
            if n:match("^%x+%.png") then os.remove(d.."/"..n) end
        end
    end)
end
function C.get(path,w,h,load)
    local p,key
    pcall(function()
        local a=lfs.attributes(path)
        if not a then return end
        key=table.concat({path,a.size,a.modification,w,h},"\n")
        p=directory().."/"..hash(key)..".png"
    end)
    if p then
        local f=io.open(p..".key","rb")
        local k=f and f:read("*a")
        if f then f:close() end
        if k==key then
            local ok,img=pcall(function() return require("ui/renderimage"):renderImageFile(p,false,w,h) end)
            if ok and img then log.info("Kanso cache hit",p);pcall(lfs.touch,p);return img end
            log.warn("Kanso cache decode failed",p)
        end
    end
    log.info("Kanso cache miss",path)
    local img=load()
    if not img then return end
    local scaled=img:scale(w,h)
    if p and scaled then
        pcall(function()
            local tmp=p..".tmp"
            scaled:writePNG(tmp)
            if not lfs.attributes(tmp,"size") then return end
            if not os.rename(tmp,p) then os.remove(tmp);return end
            local f=io.open(p..".key","wb")
            if f then f:write(key);f:close() end
            log.info("Kanso cache saved",p)
            trim(directory())
        end)
    end
    return scaled
end
return C
