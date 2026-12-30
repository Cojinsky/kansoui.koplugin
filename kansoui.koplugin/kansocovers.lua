-- SPDX-License-Identifier: GPL-3.0-only
-- Kanso-only, expendable cache. No metadata or document writes.
local C={}
C.__index=C
C.MAX_FILES=160
C.MAX_BYTES=32*1024*1024
local function hash(s)
    local a,b=0,0
    for i=1,#s do
        local c=s:byte(i)
        a=(a*131+c)%2147483647
        b=(b*65599+c)%2147483629
    end
    return string.format("%08x%08x.kcv",a,b)
end
local function fileStamp(lfs,path)
    local a=lfs.attributes(path)
    if not a or a.mode~="file" then return nil end
    return tostring(a.size)..":"..tostring(a.modification)
end
function C.new(deps)
    deps=deps or {}
    local self=setmetatable({
        fs=deps.fs or require("libs/libkoreader-lfs"),
        ffi=deps.ffi or require("ffi"), bb=deps.bb or require("ffi/blitbuffer"),
        custom=deps.custom or function(path) return require("docsettings"):findCustomCoverFile(path) end,
        dir=deps.dir or require("datastorage"):getSettingsDir().."/kanso_covers_v1",
        records={},bytes=0,
    },C)
    if self.fs.attributes(self.dir,"mode")~="directory" then self.fs.mkdir(self.dir) end
    self.enabled=self.fs.attributes(self.dir,"mode")=="directory"
    if self.enabled then
        local ok=pcall(function()
            for name in self.fs.dir(self.dir) do
                if name:match("^%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%.kcv$") then
                    local a=self.fs.attributes(self.dir.."/"..name)
                    if a and a.mode=="file" then self.records[name]={bytes=a.size,at=a.modification or 0};self.bytes=self.bytes+a.size end
                elseif name:match("^%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%.kcv%.tmp$") then
                    os.remove(self.dir.."/"..name)
                end
            end
        end)
        if not ok then self.enabled=false else self:prune() end
    end
    return self
end
local shared
function C.shared()
    if not shared then shared=C.new() end
    return shared
end
function C:identity(path,w,h)
    local stamp=fileStamp(self.fs,path)
    if not stamp then return end
    local ok,custom=pcall(self.custom,path)
    if not ok then return end
    local cs=custom and fileStamp(self.fs,custom)
    if custom and not cs then return end
    local sig=path.."\0"..stamp.."\0"..(custom or "").."\0"..(cs or "")
    if #sig>8192 then return end
    local name=hash(path.."\0"..w.."x"..h)
    return name,sig
end
function C:remove(name)
    local old=self.records[name]
    if old and os.remove(self.dir.."/"..name) then
        self.bytes=self.bytes-old.bytes;self.records[name]=nil
    end
end
function C:prune()
    local n=0
    for _ in pairs(self.records) do n=n+1 end
    while n>self.MAX_FILES or self.bytes>self.MAX_BYTES do
        local oldest,at
        for k,r in pairs(self.records) do
            if not at or r.at<at or (r.at==at and k<oldest) then oldest,at=k,r.at end
        end
        if not oldest then break end
        self:remove(oldest)
        if self.records[oldest] then break end
        n=n-1
    end
end
function C:clear()
    if not self.enabled then return end
    for name in pairs(self.records) do self:remove(name) end
end
function C:load(path,w,h)
    if not self.enabled then return end
    local name,sig=self:identity(path,w,h)
    if not name or not self.records[name] then return end
    local f=io.open(self.dir.."/"..name,"rb")
    if not f then return end
    local bb
    local ok,result=pcall(function()
        if f:read(12)~="KANSOCOVER1\n" then return end
        local header=f:read(40)
        if not header or #header~=40 then return end
        local len,x,y,stride=header:match("^(%d+) (%d+) (%d+) (%d+) +$")
        len,x,y,stride=tonumber(len),tonumber(x),tonumber(y),tonumber(stride)
        if not len or len~=#sig or x~=w or y~=h or not stride or stride<w or stride>w+256 or h>1024 or w>1024 then return end
        if f:read(len)~=sig then return end
        local raw=f:read(stride*h)
        if not raw or #raw~=stride*h or f:read(1)~=nil then return end
        bb=self.bb.new(w,h,self.bb.TYPE_BB8)
        if tonumber(bb.stride)~=stride then return end
        self.ffi.copy(bb.data,raw,#raw)
        return bb
    end)
    f:close()
    if ok and result then
        self.records[name].at=os.time()
        return result
    end
    if bb then bb:free() end
    self:remove(name)
end
function C:store(path,bb)
    if not self.enabled then return end
    local w,h=bb:getWidth(),bb:getHeight()
    if w<1 or h<1 or w>1024 or h>1024 or bb:getType()~=self.bb.TYPE_BB8 then return end
    local stride=tonumber(bb.stride)
    if not stride or stride<w or stride>w+256 then return end
    local name,sig=self:identity(path,w,h)
    if not name then return end
    local base=self.dir.."/"..name
    local raw=self.ffi.string(bb.data,stride*h)
    local header=string.format("%d %d %d %d",#sig,w,h,stride)
    header=header..string.rep(" ",40-#header)
    local f=io.open(base..".tmp","wb")
    if not f then return end
    local ok=f:write("KANSOCOVER1\n",header,sig,raw)
    local closed=f:close()
    if not ok or not closed or not os.rename(base..".tmp",base) then os.remove(base..".tmp");return end
    local prev=self.records[name]
    local size=52+#sig+#raw
    self.bytes=self.bytes-(prev and prev.bytes or 0)+size
    self.records[name]={bytes=size,at=os.time()}
    self:prune()
end
return C
