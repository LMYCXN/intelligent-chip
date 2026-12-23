"""Build a black-on-white PDF, index and editable figure notes from real captures."""
from pathlib import Path
import json,csv,os,zipfile,hashlib
from PIL import Image
from reportlab.pdfgen.canvas import Canvas
from reportlab.lib.pagesizes import landscape,A4
from reportlab.pdfbase import pdfmetrics as fm
from reportlab.pdfbase.ttfonts import TTFont
from wave_scan import out,groups,root

src=root/'software'
notes=json.loads((src/'wave_notes.json').read_text(encoding='utf8'))
marks=json.loads((out/'events.json').read_text())
readings=json.loads((out/'markers.json').read_text())
assert len(notes)==len(groups)==12
for key,font in [('body','msyh.ttc'),('bold','msyhbd.ttc'),('mono','consola.ttf')]:
    fm.registerFont(TTFont(key,str(Path(os.getenv("WINDIR","C:/Windows"))/"Fonts"/font)))
W,H=landscape(A4)
pdf=out/"Canny_ICB_仿真波形与说明.pdf"
c=Canvas(str(pdf),pagesize=(W,H))
c.setTitle("Canny 流水线与 ICB 总线仿真波形")
c.setAuthor("Tang Primer 25K · E203")
def label(x,y,text,z=11,f='body'):
    assert x+fm.stringWidth(text,f,z)<W-16,(text,z)
    c.setFont(f,z); c.drawString(x,H-y,text)
def para(x,y,text,w,z=11,lead=17):
    line=''
    for ch in text:
        if fm.stringWidth(line+ch,'body',z)>w:
            label(x,y,line,z);line='';y+=lead
        line+=ch
    label(x,y,line,z)
    return y+lead
def page(no,title,right):
    c.setFillColorRGB(0,0,0);c.setStrokeColorRGB(0,0,0);c.setLineWidth(.65)
    label(32,26,"TANG PRIMER 25K    /    E203    /    CANNY    /    RTL",10,"mono")
    label(610,26,right,10,'bold')
    c.line(32,H-35,W-32,H-35)
    label(32,65,title,20,"bold")
    c.line(32,34,W-32,34)
    label(32,H-17,"Icarus Verilog 11.0    /    GTKWave 3.3.104    /    noise    /    25 MHz    /    AI 辅助整理",9)
    label(W-90,H-17,f"{no:02d}  /  13",10,"mono")

page(1,"Canny 流水线与 ICB 总线仿真波形","整帧仿真    /    512 × 512    /    40 ns 每拍")
para(32,91,"测试台 icb_tb 直接驱动 cny_icb。输入取自实板验收套件中的 noise.gray，输出逐字对照 noise.edges。图中时间来自 RTL 仿真，不包含 E203 指令执行或 UART 传输。",W-64)
stats=[('74138 / 74138','ICB 命令与响应'),('65536 / 8192','输入与输出字数'),('96','响应等待周期'),('0 / 262144','差异像素')]
for j,(num,tag) in enumerate(stats):
    x=32+j*(W-64)/4
    c.rect(x,H-180,(W-64)/4,54)
    label(x+11,148,num,16,'mono');label(x+11,169,tag,10)
label(32,207,"按验证问题选图",13,'bold')
for j,(g,note) in enumerate(zip(groups,notes)):
    i=j%6;x=32+(j//6)*394;y=232+i*31
    name,key,off,count,keys=g
    c.bookmarkPage('toc')
    label(x,y,f"{j+1:02d}",10,'mono')
    label(x+27,y,note[0],11,'bold')
    label(x+268,y,str(marks[key]+10)+' ns',10,'mono')
    c.linkAbsolute(note[0],name,Rect=(x,H-y-5,x+370,H-y+13),thickness=0)
    c.line(x,H-y-9,x+373,H-y-9)
label(32,429,"读图约定",13,'bold')
para(32,452,"握手以上升沿到来前的 valid 和 ready 为准。光标设在相关上升沿后 10 ns，便于查看寄存器更新后的稳定值。地址、数据字和掩码为十六进制，像素、梯度及计数器为十进制。",W-64)
para(32,495,"图 03 至 05 沿用同一个像素编号 4115，按零起点为第 8 行、第 19 列。三个窗口各有 513 个有效样本的中心偏移。状态编码为 0 空闲、1 装载、2 排空、3 初始化扫描、4 连通扫描、5 完成。",W-64)
label(32,546,"课程使用说明    本材料是 AI 辅助的仿真记录，小组需按任务书要求独立完成与说明模块验证。",10)
c.showPage()
md=['# Canny 流水线与 ICB 总线仿真波形','',
'[图文 PDF](Canny_ICB_仿真波形与说明.pdf) · [整帧 FST](noise.fst) · [原始日志](simulation.log) · [光标值](markers.json) · [信号分组](../../software/wave_scan.py)','',
'本次使用 Icarus Verilog 11.0 和 GTKWave 3.3.104。icb_tb 驱动 cny_icb，时钟周期 40 ns。图中为 IP 级 RTL 仿真，输入为使用固定随机种子 25 生成的 noise.gray。所有 8192 个输出字均与 noise.edges 一致。总计 74138 次命令、74138 次响应、65536 次输入字写入、96 个响应等待周期、1539 个补零样本、262144 个有效输出像素。该测试没有执行 CPU 固件或串口传输。','',
'**图 03 至 05** 跟踪编号 4115 的像素（零起点行 8、列 19）。**图 02、06、07、12** 展示 ICB 数据流。图 01 中故意提前提交，用于检查错误恢复。图 08 至 11 展示帧尾处理与连通扫描。状态 0 至 5 依次为 IDLE、LOAD、DRAIN、CLEAR、WALK、FINISH。','',
'## 如何读图','',
'命令和响应分别在上升沿前 valid 与 ready 同时为 1 时传输。红色光标在相关上升沿后 10 ns。CSV 保留半周期边界更新后的读数，光标对应前一个采样点。cmd_addr 为相对于 0x10014000 的偏移。地址、写掩码、32 位总线字及位图字用十六进制，普通像素、计数、方向用十进制。窗口文件名为便于阅读的扁平别名，完整层级见 noise.fst 和 [探针定义](../../software/trace.svh)。','',
'## 复现与素材','',
'从仓库根目录在 Ubuntu 22.04 或 WSL 下运行以下命令。需 python3、iverilog、vvp 和 vcd2fst。完整 VCD 约 123 MiB，留在被忽略的 software/build/trace 内。常规 icb.sh 的精简 VCD 不受影响。','',
'~~~bash','bash software/trace.sh','python3 software/wave_scan.py','python3 software/wave_views.py','cd results/waveforms/views','gtkwave -M -r ../../../software/wave.rc -S 05_nms.tcl 05_nms.vcd 05_nms.gtkw','~~~','',
'替换示例中的 05_nms 可打开其他分组。每个 VCD 保留原始绝对时间，按 1 ns 标度导出，原始变化均落在 20 ns 的整数倍。数组不展开。需要其他信号时在完整 FST 中选择。检查表使用逐半周期 CSV，采样边沿前后的值可能不同。','',
'批量截图使用 [wave_capture.sh](../../software/wave_capture.sh)，依赖 Xvfb、xwd 和 GTKWave。确认虚拟显示 :125 空闲。随后在带 Pillow、ReportLab 和微软雅黑、Consolas 的 Windows 上依次运行 python software/wave_png.py 和 python software/wave_report.py。截图使用原始 GTKWave 界面，XWD 仅转换为 PNG。说明文本位于 [wave_notes.json](../../software/wave_notes.json)。','',
'依据任务书，以下为 AI 辅助整理的参考记录，不能代替小组独立设计、复核与模块级验证。','']
for i,((name,key,off,count,keys),(title,cap,*notes0)) in enumerate(zip(groups,notes),1):
    mark=marks[key]+10
    start=marks[key]+off-20
    end=start+40*count
    with (out/'views'/(name+'.csv')).open() as f:
        rows=list(csv.DictReader(f))
    assert len(rows)==count*2+1 and int(rows[0]['ns'])==start and int(rows[-1]['ns'])==end
    row=next(r for r in rows if int(r['ns'])==mark-10)
    row.pop("ns")
    assert row==readings[name],name
    pic=out/'screens'/(name+'.png')
    with Image.open(pic) as im:
        assert im.size==(2100,600) and im.convert('L').getextrema()==(0,255)
    c.bookmarkPage(name);c.addOutlineEntry(f"{i:02d}  {title}",name)
    page(i+1,f"图 {i:02d}    {title}",f"时间窗    {start} 至 {end} ns")
    label(32,90,cap,12)
    c.drawImage(str(pic),32,H-322,width=W-64,height=(W-64)*600/2100)
    label(32,342,f"光标   {mark} ns",10,'bold')
    label(235,342,f"views/{name}.vcd    /    views/{name}.csv",10,'mono')
    y=379
    for j,n in enumerate(notes0):
        label(32,y,["观察","读数","判读"][j],11,'bold')
        y=para(87,y,n,W-125,11.5,18)+18
    assert y<595,(i,y)
    c.showPage()
    md.extend([f"## 图 {i:02d}　{title}","",cap,"",f"![{title}](screens/{name}.png)","",
               f"时间窗 {start} 至 {end} ns，光标 {mark} ns。[VCD](views/{name}.vcd) · [GTKWave 布局](views/{name}.gtkw) · [读数 CSV](views/{name}.csv)",""])
    for n in notes0: md.extend([n,""])
c.save()
(out/'README.md').write_text("\n".join(md),encoding="utf8")
with zipfile.ZipFile(out/'report_figures.zip','w',zipfile.ZIP_DEFLATED) as z:
    for file in [pdf,out/'README.md',out/'events.json',out/'markers.json',out/'simulation.log',*sorted((out/'screens').glob('*.png')),*sorted((out/'views').glob('*'))]:
        z.write(file,file.relative_to(out))
print(pdf,pdf.stat().st_size)
