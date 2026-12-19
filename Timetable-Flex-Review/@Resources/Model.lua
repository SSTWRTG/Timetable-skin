local M={head="TIMETABLE_FLEX\t1", maxrows=48, maxdates=120, maxbytes=2097152}
function M.int(n,a,b,d)
 n=tonumber(n);if not n or n~=n then return d end
 return math.max(a,math.min(b,math.floor(n+0.5)))
end
function M.clean(v,n)
 local t={}
 v=tostring(v or ""):gsub('[%c%[%]#"%%$]',' '):gsub("^%s+",""):gsub("%s+$","")
 for ch in v:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
  if #t>=n then break end;t[#t+1]=ch
 end
 return table.concat(t)
end
function M.date(s)
 local y,m,d=tostring(s or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
 y,m,d=tonumber(y),tonumber(m),tonumber(d)
 if not y or y<1900 or y>2099 or m<1 or m>12 or d<1 then return nil end
 local ns={31,(y%4==0 and (y%100~=0 or y%400==0)) and 29 or 28,31,30,31,30,31,31,30,31,30,31}
 if d>ns[m] then return nil end
 return y,m,d
end
function M.minutes(t)
 local h,m=tostring(t or ""):match("^(%d%d):(%d%d)$");h,m=tonumber(h),tonumber(m)
 if not h or h>23 or m>59 then return nil end
 return h*60+m
end
function M.copy(rows)
 local t={};for i,r in ipairs(rows or {}) do t[i]={r[1],r[2],r[3],r[4]} end;return t
end
function M.base()
 local x={scale=100,opacity=63,align="left",teachers=true,days={},overrides={}}
 for i=1,7 do x.days[i]={} end;return x
end
function M.template()
 local x=M.base()
 local c={"语文","数学","英语","化学","生物","物理实验：测定电源的电动势和内阻","体育","地理"}
 local t={"林老师","许老师","周老师","吴老师","叶老师","赵老师","沈老师","何老师"}
 for d=1,6 do for i=1,8 do
  local k=1+(i+d-2)%8
  x.days[d][i]={i<=5 and "上午" or "下午",c[k],t[k],""}
 end end
 x.days[7]={{"","自习","",""}};return x
end
function M.strip(s)
 return (s or ""):gsub("^\239\187\191","")
end
function M.decode(raw)
 raw=M.strip(raw):gsub("\r\n","\n")
 if #raw>M.maxbytes or raw:sub(1,#M.head+1)~=M.head.."\n" or not raw:match("\nEND%s*$") then return nil end
 local x=M.base();local dates=0
 for l in raw:gmatch("[^\r\n]+") do
  local key,val=l:match("^([a-z]+)\t([^\t]*)$")
  if key=="scale" then x.scale=M.int(val,65,170,100)
  elseif key=="opacity" then x.opacity=M.int(val,35,90,63)
  elseif key=="align" and val=="right" then x.align="right"
  elseif key=="teacher" and val=="0" then x.teachers=false
  elseif key=="override" then
   if not M.date(val) or x.overrides[val] or dates>=M.maxdates then return nil end
   dates=dates+1;x.overrides[val]={}
  else
   local k,d,g,c,t,h=l:match("^(%a+)\t([^\t]+)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)$")
   if k then
    local rows
    if k=="day" and d:match("^[1-7]$") then rows=x.days[tonumber(d)]
    elseif k=="date" then rows=x.overrides[d] end
    if not rows or #rows>=M.maxrows then return nil end
    if h~="" and not M.minutes(h) then return nil end
    rows[#rows+1]={M.clean(g,16),M.clean(c,52),M.clean(t,18),h}
   elseif l~=M.head and l~="END" and not key then return nil end
  end
 end
 return x
end
function M.encode(x)
 local out={M.head,"scale\t"..x.scale,"opacity\t"..x.opacity,"align\t"..x.align,"teacher\t"..(x.teachers and "1" or "0")}
 local function rows(kind,key,r)
  for _,i in ipairs(r) do
   out[#out+1]=table.concat({kind,key,M.clean(i[1],16),M.clean(i[2],52),M.clean(i[3],18),M.minutes(i[4]) and i[4] or ""},"\t")
  end
 end
 for d,r in ipairs(x.days) do rows("day",d,r) end
 local dates={};for k in pairs(x.overrides) do dates[#dates+1]=k end;table.sort(dates)
 for _,k in ipairs(dates) do out[#out+1]="override\t"..k;rows("date",k,x.overrides[k]) end
 out[#out+1]="END";return table.concat(out,"\n").."\n"
end
function M.old(raw)
 raw=M.strip(raw);if not raw:match("^TIMETABLE_REVIEW\t1[\r\n]") then return nil end
 local x=M.base()
 local old={}
 for d=1,6 do old[d]={} end
 for l in raw:gmatch("[^\r\n]+") do
  local d,i,c,t=l:match("^day\t([1-6])\t([1-8])\t([^\t]*)\t([^\t]*)$")
  if d then old[tonumber(d)][tonumber(i)]={tonumber(i)<=5 and "上午" or "下午",M.clean(c,52),M.clean(t,18),""} end
  local k,v=l:match("^([a-z]+)\t([^\t]*)$")
  if k=="sunday" then x.days[7]={{"",v=="考试" and "考试" or "自习","",""}}
  elseif k=="scale" then x.scale=M.int(v,65,170,100)
  elseif k=="opacity" then x.opacity=M.int(v,35,90,63)
  elseif k=="align" and v=="right" then x.align=v end
 end
 for d=1,6 do for i=1,8 do if old[d][i] then x.days[d][#x.days[d]+1]=old[d][i] end end end
 return x
end
function M.key(d) return string.format("%04d-%02d-%02d",d.year,d.month,d.day) end
function M.day(d) return d.wday==1 and 7 or d.wday-1 end
function M.today(x,d)
 local k=M.key(d)
 if x.overrides[k] then return x.overrides[k],true end
 return x.days[M.day(d)],false
end
function M.next(rows,minute)
 local prev=-1;local nextRow=nil
 for i,r in ipairs(rows) do
  local time=M.minutes(r[4]);if not time or time<=prev or r[2]=="" then return nil end
  if time>=minute and not nextRow then nextRow=i end
  prev=time
 end
 return nextRow
end
function M.read(p,max)
 local f=io.open(p,"rb");if not f then return nil end
 max=max or M.maxbytes
 local s=f:read(max+1);f:close()
 return s and #s<=max and s or nil
end
function M.replace(p,bytes)
 local tmp,bak=p..".tmp",p..".bak"
 local f=io.open(tmp,"wb");if not f then return false end
 local a=f:write(bytes);local b=f:close()
 if not a or not b then os.remove(tmp);return false end
 local old=M.read(p)
 if old then
  os.remove(bak)
  if not os.rename(p,bak) then os.remove(tmp);return false end
 end
 if not os.rename(tmp,p) then
  if old then os.rename(bak,p) end
  os.remove(tmp);return false
 end
 return true
end
function M.wrap(s,max)
 local out,n={},0
 for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
  local k=#ch==1 and 0.68 or 1
  if n+k>max then out[#out+1]=" ";n=0 end
  out[#out+1]=ch;n=n+k
 end
 return table.concat(out)
end
return M
