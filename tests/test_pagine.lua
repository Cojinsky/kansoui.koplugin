-- Dalla radice del pacchetto eseguire luajit tests/test_pagine.lua
local D=dofile("kansoui.koplugin/kansodata.lua")
local function check(p,n,q,m,est,a,b)
    local l,r=D.lines(p,n,q,m,est)
    assert(l==a and r==b,tostring(l).." | "..tostring(r))
end
check(114,228,114,228,false,"Pagina fisica 114 di 228")
check(180,360,114,228,false,"Pagina fisica 114 di 228","Pagina digitale 180 di 360")
check(1,360,1,228,false,"Pagina fisica 1 di 228","Pagina digitale 1 di 360")
check(27,228,28,228,false,"Pagina fisica 28 di 228","Pagina digitale 27 di 228")
check(10,20,nil,nil,false,"Pagina digitale 10 di 20")
check(nil,nil,nil,nil,false,"Da iniziare")
check(10,20,8,16,true,"Pagina fisica ≈ 8 di 16","Pagina digitale 10 di 20")
check(10,20,10,20,true,"Pagina fisica ≈ 10 di 20")
local ds={doc_pages=20,last_page=10,yanllsama_physical_pages=16,readSetting=function(s,k) return s[k] end}
local _,a,b=D.read(ds)
assert(a=="Pagina fisica ≈ 8 di 16" and b=="Pagina digitale 10 di 20")
ds.yanllsama_sync_enabled=false
local _,c,d=D.read(ds)
assert(c=="Pagina digitale 10 di 20" and not d)
print("OK - 10 controlli sulla paginazione")
