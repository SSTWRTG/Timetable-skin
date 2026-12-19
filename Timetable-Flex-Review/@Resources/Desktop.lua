local M,path,preview,base,raw,key,first,lastSig,visibleCount
local LIMIT=12
local WEEK={"周一","周二","周三","周四","周五","周六","周日"}
local function B(...) SKIN:Bang(...) end
local function O(m,k,v) B("!SetOption",m,k,tostring(v)) end
local function show(m,on) B(on and "!ShowMeter" or "!HideMeter",m) end
local function up(m) B("!UpdateMeter",m) end
local function height(m)
 local o=SKIN:GetMeter(m);return o and o:GetH() or 0
end
local function style(now)
 local pv=M.read(preview,128)
 if pv then
  local t,s,a,al,tc=pv:match("^TT_FLEX_PREVIEW\t(%d+)\t(%d+)\t(%d+)\t([a-z]+)\t([01])[\r\n]")
  local age=t and os.difftime(now,tonumber(t))
  if age and age>=0 and age<=120 then
   return {scale=M.int(s,65,170,100),opacity=M.int(a,35,90,63),align=al=="right" and "right" or "left",teachers=tc=="1"}
  end
 end
 return base
end
local function render(now,st,r,override,nextRow)
 local p=st.scale/100;local function px(v)return math.floor(v*p+0.5) end
 local width=348
 local maxH=M.int(SKIN:GetVariable("WORKAREAHEIGHT","850"),260,4000,850)-36
 local edge=width-23;local right=st.align=="right"
 local function txt(m,v,x,y,size,w,rAlign)
  O(m,"Text",v);O(m,"X",px(x));O(m,"Y",px(y));O(m,"FontSize",px(size))
  O(m,"StringAlign",rAlign and "RightTop" or "LeftTop")
  if w then O(m,"ClipStringW",px(w)) end
  show(m,true);up(m)
 end
 txt("Date",string.format("%02d.%02d  /  %s",now.month,now.day,WEEK[M.day(now)]),23,13,10)
 txt("Title","今日课表",23,32,18)
 local y=76
 if override then txt("Override","临时安排",edge,18,9,90,true) else show("Override",false) end
 local i, used, prev=first,0,nil
 if #r==0 then txt("Empty","休息",23,y,14);y=y+29 else show("Empty",false) end
 while i<=#r and used<LIMIT do
  local slot=used+1
  local row=r[i]
  local group,subject,teacher,time=row[1],row[2],row[3],row[4]
  local glyph=nextRow==i
  local groupMeter, course, badge="Group"..slot,"Course"..slot,"Period"..slot
  local heading=(group~="" and group~=prev)
  local dy=heading and (slot==1 and 22 or 29) or 0
  local v=M.wrap(subject~="" and subject or "—",13)
  if st.teachers and teacher~="" then v=v.."　"..M.wrap(teacher,15) end
  O(course,"FontColor",glyph and "255,221,158,255" or "247,246,240,255")
  local pat=st.teachers and teacher~="" and "　[^　]+$" or "(?!)"
  O(course,"InlinePattern",pat);O(course,"InlinePattern2",pat)
  O(course,"InlineSetting","Size | "..px(10))
  txt(course,v,right and edge or 71,y+dy,13,254,right)
  local rh=math.max(27,height(course)/p+5)
  if used>0 and (y+dy+rh+27)*p>maxH then show(course,false);break end
  if heading then txt(groupMeter,group,23,y+(slot==1 and 1 or 8),9,280) else show(groupMeter,false) end
  y=y+dy
  local mark=time~="" and time or string.format("%02d",i)
  txt(badge,mark,23,y+3,9)
  y=y+rh;prev=group;used=slot;i=i+1
 end
 for k=used+1,LIMIT do show("Group"..k,false);show("Course"..k,false);show("Period"..k,false) end
 visibleCount=math.max(1,used)
 if first>1 or i<=#r then
  txt("ScrollHint",string.format("%d–%d / %d   ·   滚轮查看",first,math.min(#r,first+used-1),#r),23,y+1,9,300); y=y+19
 else show("ScrollHint",false) end
 O("Rule","Shape",string.format("Line %d,%d,%d,%d | StrokeWidth 1 | Stroke Color 255,255,255,72",px(23),px(66),px(edge),px(66)))
 O("Back","Shape",string.format("Rectangle 0,0,%d,%d,%d | Fill Color 15,23,31,%d | Stroke Color 255,255,255,60 | StrokeWidth 1",px(width),px(y+12),px(13),math.floor(st.opacity*2.55+0.5)))
 up("Rule");up("Back");B("!Redraw")
 return px(y+12)
end
function Initialize()
 local root=SKIN:GetVariable("@");M=dofile(root.."Model.lua");path=root.."Timetable.ttv";preview=root.."Preview.ttv"
 raw=nil;base=M.decode(M.read(path..".bak")) or M.base();key=nil;first=1;lastSig=nil;visibleCount=1
end
function Update()
 local now=os.date("*t");local k=M.key(now)
 local bytes=M.read(path)
 if bytes and raw~=bytes then local v=M.decode(bytes);if v then base=v;raw=bytes;lastSig=nil end end
 if k~=key then first=1;key=k;lastSig=nil end
 local r,ov=M.today(base,now);local st=style(os.time())
 if first>math.max(1,#r) then first=1;lastSig=nil end
 local n=M.next(r,now.hour*60+now.min)
 local sig=table.concat({first,st.scale,st.opacity,st.align,st.teachers and 1 or 0,n or 0,tonumber(SKIN:GetVariable("WORKAREAHEIGHT","850")) or 850},":")
 if sig==lastSig then return 0 end
 lastSig=sig;return render(now,st,r,ov,n)
end
function Scroll(delta)
 local r=M.today(base,os.date("*t"));local n=tonumber(delta)
 if not n then return end
 if n>0 and first+visibleCount-1>=#r then return end
 local target=math.max(1,math.min(#r,first+n))
 if target~=first then first=target;lastSig=nil;Update() end
end
