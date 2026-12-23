"""Create bounded, flat VCD views. Preserve the absolute ns time axis."""
from wave_scan import out, state, events, groups, ids
import csv,json

cuts=out/"views"
cuts.mkdir(exist_ok=True)
marks=json.loads((out/"events.json").read_text())
windows=[]
for name,key,off,ticks,keys in groups:
    start=marks[key]+off-20
    windows.append((start,start+40*ticks,marks[key]+10,name,keys.split()))
radix=set('cmd_addr cmd_wdata cmd_wmask rsp_rdata shift old_word mask around expanded newly_connected sample_word'.split())
details={}
frames=[]
def slices():
    # Two views of the first transactions overlap in time.
    captured={}
    for t in events():
        if t<1000 or any(a<=t<=b for a,b,*_ in windows[2:]):
            captured[t]=state.copy()
    for a,b,*_ in list(windows):
        for t in range(a,b+1,20):
            yield t,captured[t]

for t,frame in slices():
    if not windows: break
    start,end,mark,name,keys=windows[0]
    if t<start: continue
    if t==start:
        widths=dict(ids.values())
        symbols={k:chr(i+33) for i,k in enumerate(keys)}
        prev={}
        vcd=['$timescale 1ns $end','$scope module view $end']
        save=['[*]','[size] 2100 600','[sst_expanded] 0','[signals_width] 410']
        for k in keys:
            b=widths[k]
            suffix=f' [{b-1}:0]' if b>1 else ''
            vcd.append(f'$var wire {b} {symbols[k]} {k}{suffix} $end')
            save.extend(['@28' if b==1 else '@22' if k in radix else '@24',
                         'view.'+k+suffix.strip()])
        vcd.extend(['$upscope $end','$enddefinitions $end'])
        rows=[]
    vcd.append('#'+str(t))
    row={}
    for k in keys:
        val=frame[k]
        if prev.get(k)!=val:
            vcd.append((val if widths[k]==1 else 'b'+val+' ')+symbols[k])
            prev[k]=val
        if not set(val)<=set("01"): row[k]=val
        else: row[k]=format(int(val,2),'0%dX'%((widths[k]+3)//4)) if k in radix else str(int(val,2))
    rows.append([t]+list(row.values()))
    if t==mark-10: details[name]=row
    if t==end:
        (cuts/(name+'.vcd')).write_text('\n'.join(vcd)+'\n')
        (cuts/(name+'.gtkw')).write_text('\n'.join(save)+'\n')
        (cuts/(name+'.tcl')).write_text(f'gtkwave::/Time/Zoom/Zoom_Full\ngtkwave::setMarker {mark}\n')
        with (cuts/(name+'.csv')).open('w',newline='') as f:
            writer=csv.writer(f)
            writer.writerow(['ns']+keys)
            writer.writerows(rows)
        print(name,start,end,mark,details[name])
        windows.pop(0)
assert not windows
(out/'markers.json').write_text(json.dumps(details,indent=2)+'\n')
