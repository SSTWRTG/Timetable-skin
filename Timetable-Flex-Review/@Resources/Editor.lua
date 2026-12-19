local M, root, path, raw, config, day, mode, key, page, clip, dirty, first, pending, pendingUntil
local preview, dateDraft, livePreview, renewing
local pageSize=6
local function B(...) SKIN:Bang(...) end
local function opt(m,k,v) B("!SetOption",m,k,tostring(v)) end
local function text(m,v) opt(m,"Text",v);B("!UpdateMeter",m) end
local function grp(g,on) B(on and "!ShowMeterGroup" or "!HideMeterGroup",g) end
local function meter(m,on) B(on and "!ShowMeter" or "!HideMeter",m) end
local function redraw() B("!UpdateMeter","*");B("!Redraw") end
local function note(v) text("Status",v);B("!Redraw") end
local function input(m,v) B("!TextEdit:SetText",m,v or "") end
local function todayKey() return M.key(os.date("*t")) end
local function rows()
 return mode=="date" and config.overrides[key] or (mode=="week" and config.days[day] or nil)
end
local function gate(id,tip)
 if pending==id and os.time()<=pendingUntil then pending=nil;return true end
 pending=id;pendingUntil=os.time()+9;note(tip.."；再点一次确认。");return false
end
local function refresh()
 grp("Week",mode=="week");grp("Dates",mode=="date");grp("Appearance",mode=="style");grp("Backup",mode=="backup")
 local r=rows();grp("List",r~=nil)
 for _,n in ipairs({"week","date","style","backup"}) do opt("Tab"..n,"SolidColor",mode==n and "61,84,107,255" or "38,52,69,255") end
 for d=1,7 do opt("Day"..d,"SolidColor",day==d and "61,84,107,255" or "38,52,69,255") end
 if mode=="date" then
  input("DateInput",dateDraft or key);text("DateState",r and ("正在编辑 "..key.." 的临时安排") or "输入日期，点「打开 / 新建」。")
 end
 if r then
  local pages=math.max(1,math.ceil(#r/pageSize));page=math.min(page,pages)
  text("PageText",string.format("%d / %d 页  ·  %d 项",page,pages,#r))
  text("ListHint",#r==0 and "这一天没有课程，桌面显示休息。" or "分组、老师、开始时间可留空。时间格式 08:00。")
  for i=1,pageSize do
   local k=(page-1)*pageSize+i
   grp("R"..i,r[k]~=nil)
   if r[k] then
    text("N"..i,string.format("%02d",k))
    for j=1,4 do input("E"..i.."C"..j,r[k][j]) end
   end
  end
 else for i=1,pageSize do grp("R"..i,false) end end
 if mode=="style" then
  text("ScaleText","整体大小  "..config.scale.."%");text("OpacityText","底板不透明度  "..config.opacity.."%")
  text("TeacherToggle",config.teachers and "老师姓名：显示" or "老师姓名：隐藏")
  text("Alignment",config.align=="right" and "文字靠右" or "文字靠左")
  opt("Scale","Shape2",string.format("Rectangle 0,8,%d,6,3 | StrokeWidth 0 | Fill Color 244,207,146,255",math.max(1,math.floor(330*(config.scale-65)/105))))
  opt("Opacity","Shape2",string.format("Rectangle 0,8,%d,6,3 | StrokeWidth 0 | Fill Color 244,207,146,255",math.max(1,math.floor(330*(config.opacity-35)/55))))
 end
 redraw()
end
function Initialize()
 root=SKIN:GetVariable("@");M=dofile(root.."Model.lua");path=root.."Timetable.ttv";preview=root.."Preview.ttv"
 raw=M.read(path);config=M.decode(raw) or M.decode(M.read(path..".bak")) or M.base()
 day=M.day(os.date("*t"));mode="week";key=todayKey();dateDraft=key;page=1;dirty=false;first=true
end
local function writePreview()
 local s=string.format("TT_FLEX_PREVIEW\t%d\t%d\t%d\t%s\t%d\n",os.time(),config.scale,config.opacity,config.align,config.teachers and 1 or 0)
 return M.replace(preview,s)
end
function Update()
 if first then first=false;refresh() end
 if livePreview and os.time()>=renewing then renewing=os.time()+35;writePreview() end
 return 0
end
function Tab(n)
 if n~="week" and n~="date" and n~="style" and n~="backup" then return end
 mode=n;page=1;pending=nil;refresh()
end
function Day(n) day=M.int(n,1,7,1);page=1;pending=nil;refresh() end
function Page(s)
 local r=rows();if not r then return end
 page=M.int(page+(tonumber(s) or 0),1,math.max(1,math.ceil(#r/pageSize)),1);refresh()
end
function Field(slot,col)
 local i,j=tonumber(slot),tonumber(col);local r=rows()
 if not r or not i or not j or j<1 or j>4 then return end
 local k=(page-1)*pageSize+i;if not r[k] then return end
 local v=M.clean(SKIN:GetVariable("EditField",""),({16,52,18,5})[j])
 if r[k][j]~=v then r[k][j]=v;dirty=true;note("有未保存修改。") end
end
function DateInput()
 dateDraft=M.clean(SKIN:GetVariable("EditField",""),10)
 mode="date"
 -- Keep the complete key for an explicitly selected date; never reinterpret zero-padded dates.
end
function OpenDate()
 if not M.date(dateDraft) then note("请输入有效日期，例如 2026-12-21。");return end
 key=dateDraft
 if not config.overrides[key] then
  local n=0;for _ in pairs(config.overrides) do n=n+1 end
  if n>=M.maxdates then note("临时日期已达上限，可先删除过期安排。");return end
  local y,m,d=M.date(key)
  local ts=os.time({year=y,month=m,day=d,hour=12})
  config.overrides[key]=M.copy(config.days[M.day(os.date("*t",ts))])
  dirty=true
 end
 page=1;refresh();note("只改这一天。其他同星期安排不变。")
end
function DropDate()
 if not config.overrides[key] or not gate("date:"..key,"删除此日期的临时安排，恢复每周课表") then return end
 config.overrides[key]=nil;dirty=true;page=1;refresh();note("已恢复周课表；点保存才应用。")
end
function Add()
 local r=rows();if not r then return end
 if #r>=M.maxrows then note("单日最多 48 项。");return end
 r[#r+1]={"","","",""};page=math.ceil(#r/pageSize);dirty=true;refresh()
end
function Move(i,d)
 local r=rows();if not r then return end
 i=(page-1)*pageSize+tonumber(i);d=i+tonumber(d)
 if not r[i] or not r[d] then return end
 r[i],r[d]=r[d],r[i];page=math.ceil(d/pageSize);dirty=true;refresh()
end
function Remove(i)
 local r=rows();if not r then return end;i=(page-1)*pageSize+tonumber(i)
 if not r[i] then return end
 table.remove(r,i);dirty=true;refresh();note("本行已移除；尚未保存。")
end
function CopyDay()
 local r=rows();if r then clip=M.copy(r);note("已复制这一天。切换到另一天即可粘贴。") end
end
function PasteDay()
 local r=rows();if not r or not clip then note("先复制一天，再到目标日点粘贴。");return end
 local id=mode.."paste"..(mode=="date" and key or day)
 if #r>0 and not gate(id,"将替换目标日当前的课程") then return end
 if mode=="week" then config.days[day]=M.copy(clip) else config.overrides[key]=M.copy(clip) end
 page=1;dirty=true;refresh();note("已粘贴；点保存才应用。")
end
local function style()
 dirty=true
 local ok=writePreview();livePreview=ok;renewing=os.time()+35
 refresh();note(ok and "桌面正在预览外观，保存后保留。" or "预览文件不可写；请检查皮肤目录。")
end
function Slider(k,p)
 local n=tonumber(p);if not n or n~=n then return end;n=math.max(0,math.min(1,n/100))
 if k=="scale" then config.scale=math.floor(65+n*105+0.5)
 elseif k=="opacity" then config.opacity=math.floor(35+n*55+0.5) else return end;style()
end
function Adjust(k,s)
 if k=="scale" then config.scale=M.int(config.scale+tonumber(s),65,170,100)
 elseif k=="opacity" then config.opacity=M.int(config.opacity+tonumber(s),35,90,63) else return end;style()
end
function ToggleTeachers()config.teachers=not config.teachers;style() end
function Align()config.align=config.align=="right" and "left" or "right";style() end
function ResetAppearance()config.align="left";config.scale=100;config.opacity=63;config.teachers=true;style() end
local function validate()
 local function check(rr,where)
  for i,r in ipairs(rr) do
   if r[2]=="" then return where.."第 "..i.." 项还没填科目。" end
   if r[4]~="" and not M.minutes(r[4]) then return where.."第 "..i.." 项时间格式应为 HH:MM。" end
  end
 end
 for d,r in ipairs(config.days) do local e=check(r,"星期 "..d.."：");if e then return e end end
 for d,r in pairs(config.overrides) do local e=check(r,d.."：");if e then return e end end
end
function Template(k)
 if not gate("template"..k,"只会替换每周课表；临时日期和外观保留") then return end
 config.days=(k=="sample" and M.template() or M.base()).days
 page=1;dirty=true;refresh();note("模板已载入预览，点保存才应用。")
end
function Export()
 local e=validate();if e then note(e);return end
 local name="Timetable-"..os.date("%Y%m%d-%H%M%S")..".ttv"
 if M.replace(root.."Backups\\"..name,M.encode(config)) then note("已导出 "..name.."，可点「打开备份文件夹」。")
 else note("导出失败：检查 Backups 目录是否可写。") end
end
function Import()
 local b=root.."Backups\\"
 local s=M.read(b.."Import.ttv") or M.read(b.."Import.tsv")
 local q=M.decode(s) or M.old(s)
 if not q then note("未找到有效的 Import.ttv 或旧版 Import.tsv。");return end
 if not gate("import","导入会替换当前课表草稿") then return end
 config=q;dirty=true;page=1;refresh();note("备份已载入，核对后点保存才应用。")
end
function ClearPreview() livePreview=false;if preview then os.remove(preview);os.remove(preview..".bak") end end
function Save()
 local e=validate();if e then note(e);return end
 if M.read(path)~=raw then note("文件已从别处修改。为免覆盖，请关闭后重新打开。");return end
 local s=M.encode(config)
 if #s>M.maxbytes or not M.replace(path,s) then note("未保存：文件太大，或皮肤目录不可写。");return end
 raw=s;dirty=false;ClearPreview();note("已保存，桌面会自动刷新。")
end
function Close() if dirty then note("有未保存修改。请保存，或点「放弃并关闭」。");return end;Discard() end
function Discard()
 if dirty and not gate("discard","将放弃未保存修改") then return end
 ClearPreview();B("!DeactivateConfig")
end
