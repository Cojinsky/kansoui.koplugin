-- Real LuaJIT FFI bytes and a private temporary directory; KOReader BB/FS adapters mocked.
package.path="kansoui.koplugin/?.lua;"..package.path
local ffi=require("ffi")
local C=require("kansocovers")
local temp=os.tmpname()
os.remove(temp)
assert(os.execute("mkdir "..temp)==0)
local attrs={["/Libri/A.cbz"]={mode="file",size=100,modification=1},["/Libri/B.cbz"]={mode="file",size=101,modification=1}}
local fs={}
function fs.attributes(path,key)
    local a=attrs[path]
    if path==temp then a={mode="directory"}
    elseif path:sub(1,#temp+1)==temp.."/" then
        local f=io.open(path,"rb")
        if f then a={mode="file",size=f:seek("end"),modification=1};f:close() end
    end
    return key and a and a[key] or (not key and a or nil)
end
function fs.dir(path)
    local p=assert(io.popen("ls -1 "..path));local lines={}
    for l in p:lines() do lines[#lines+1]=l end
    p:close()
    local i=0;return function()i=i+1;return lines[i]end
end
local BB={TYPE_BB8=1}
function BB.new(w,h,t)
    return {data=ffi.new("uint8_t[?]",w*h),stride=w,getWidth=function()return w end,getHeight=function()return h end,
        getType=function()return t end,free=function(b)b.freed=true end}
end
local custom_file
local function fresh() return C.new{dir=temp,fs=fs,bb=BB,ffi=ffi,custom=function()return custom_file end} end
local c=fresh()
local b=BB.new(8,10,1)
for i=0,79 do b.data[i]=i end
c:store("/Libri/A.cbz",b)
assert(c.bytes>80)
local n=fresh()
local got=assert(n:load("/Libri/A.cbz",8,10))
assert(ffi.string(got.data,80)==ffi.string(b.data,80))
assert(not n:load("/Libri/B.cbz",8,10),"wrong path")
assert(not n:load("/Libri/A.cbz",9,10),"wrong dimensions")
attrs["/Libri/A.cbz"].modification=2
assert(not n:load("/Libri/A.cbz",8,10),"invalidated after file edit")
n:store("/Libri/A.cbz",b)
custom_file="/Libri/cover.png"
attrs[custom_file]={mode="file",size=333,modification=1}
assert(not n:load("/Libri/A.cbz",8,10),"custom cover added")
n:store("/Libri/A.cbz",b)
attrs[custom_file].modification=2
assert(not fresh():load("/Libri/A.cbz",8,10),"custom cover edited")
n:store("/Libri/A.cbz",b)
local name=assert(n:identity("/Libri/A.cbz",8,10))
local f=assert(io.open(temp.."/"..name,"wb"));f:write("broken");f:close()
assert(not fresh():load("/Libri/A.cbz",8,10),"corrupt cache is a miss")
c=fresh()
c.MAX_FILES=1
c:store("/Libri/A.cbz",b)
c:store("/Libri/B.cbz",b)
local count=0;for _ in pairs(c.records) do count=count+1 end
assert(count==1,"disk bound")
f=assert(io.open(temp.."/sentinel.txt","wb"));f:write("untouched");f:close()
c:clear()
assert(c.bytes==0 and next(c.records)==nil)
f=assert(io.open(temp.."/sentinel.txt","rb"));assert(f:read("*a")=="untouched");f:close()
os.remove(temp.."/sentinel.txt")
assert(os.execute("rmdir "..temp)==0)
print("PASS Alpha 5: persistent bytes, invalidation, custom cover, corruption, bounds, scoped clear")
