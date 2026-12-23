"""Index real VCD transitions and retain bounded intervals for GTKWave."""
from pathlib import Path
from collections import deque
import csv, sys, json

root=Path(__file__).resolve().parents[1]
out=root/'results/waveforms'
data=root/'software/build/trace/noise.vcd'
state={}
ids={}
scopes=[]
# A VCD time tag denotes all changes at that time, including NBA updates.
def events():
    t=None
    with data.open(encoding='ascii') as f:
        for line in f:
            if line.startswith('$scope'): scopes.append(line.split()[2])
            if line.startswith('$upscope'): scopes.pop()
            if line.startswith('$var'):
                _,kind,bits,code,name,*_=line.split()
                if name=='e' and scopes[-1]=='dut': name='old_word'
                ids[code]=(name,int(bits))
            if line[0]=='#':
                if t is not None: yield t
                t=int(line[1:])//1000
            elif line[0] in '01xz':
                state[ids[line[1:-1]][0]]=line[0]
            elif line.startswith('b'):
                val,code=line[1:].split()
                state[ids[code][0]]=val
        yield t

def n(key):
    return int(state[key],2)
def flag(k): return state[k]=='1'

def scan():
    found={}
    history=deque(maxlen=14)
    coords={}
    counts=[-513,-1026,-1539]
    for t in events():
        if t%40!=20: continue
        if n('state')==1 and 'begin' not in found and flag('px'): found['begin']=t
        if flag('fault'): found.setdefault('bad',t)
        if n('block_id')==1: found.setdefault('block',t)
        if flag('padding'): found.setdefault('pad',t)
        if n('state')==3: found.setdefault('walk',t)
        if flag('update') and flag('altered'): found.setdefault('new',t)
        if n('passes')==2: found.setdefault('reverse',t)
        if n('state')==5: found.setdefault('finish',t)
        if not flag('rsp_ready') and n('out_ptr')==257: found.setdefault('stall',t)
        if flag('restart'): counts=[-513,-1026,-1539]
        if 'pick' not in found:
            for j,v in enumerate(['v0','v1','v2']):
                if flag(v):
                    pos=counts[j];counts[j]+=1
                    if 4070<=pos<=7800:coords[j,pos]=t
            if flag('v2') and 4105<n('index')<7700 and 15<n('index')%512<490:
                pos=n('index')
                assert pos==counts[2]-1
                kind=0 if not flag('peak') else (2 if n('m')>=140 else 1 if n('m')>=60 else 0)
                history.append((t,pos,kind))
                if kind==2 and any(k==1 and t-u<=200 for u,p,k in history):
                    found.update(pick=pos,gauss=coords[0,pos],sobel=coords[1,pos],nms=t,
                                 weak=next(u for u,p,k in history if k==1 and t-u<=200))
    print(found)
    return found

groups=[
 ('01_reset','bad',-160,12,'clk rst_n cmd_valid cmd_ready accept cmd_read cmd_addr cmd_wdata restart state fault rsp_valid rsp_ready rsp_rdata rsp_err'),
 ('02_write','begin',-80,12,'clk cmd_valid cmd_ready accept cmd_addr cmd_read cmd_wmask cmd_wdata rsp_valid rsp_ready bytes_left words px pixel'),
 ('03_gauss','gauss',-160,10,'clk en pixel v0 a b c d e f g h i sum smooth'),
 ('04_sobel','sobel',-160,10,'clk v0 smooth v1 east west south north x y mag dir'),
 ('05_nms','nms',-240,11,'clk v2 index inside_frame nms_dir left_mag m right_mag peak pv packed_count weak_pixel strong_pixel'),
 ('06_block','block',-200,11,'clk cmd_addr cmd_read cmd_wdata accept bytes_left words block_id state done rsp_valid rsp_rdata fault'),
 ('07_last','pad',-200,11,'clk cmd_addr cmd_read cmd_wdata accept words block_id state done padding tail pixel pv packed_count'),
 ('08_drain','walk',-320,12,'clk state tail padding en v0 v1 v2 pv packed_count store passes cycles'),
 ('09_connect','new',-80,8,'clk state passes reverse_scan update word_index old_word mask around expanded newly_connected altered changed'),
 ('10_reverse','reverse',-200,10,'clk state passes reverse_scan update centre word_index altered changed done cycles'),
 ('11_finish','finish',-200,10,'clk state passes update centre altered changed done fault cycles'),
 ('12_read','stall',-160,11,'clk cmd_valid cmd_ready cmd_addr cmd_read accept pending out_ptr sample_word rsp_valid rsp_ready rsp_fire rsp_rdata rsp_err')]
if __name__=='__main__':
    markers=scan()
    (out/'events.json').write_text(json.dumps(markers,indent=2)+'\n')
