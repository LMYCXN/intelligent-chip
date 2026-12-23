// Bit-serial 8N1 peer. Drive the actual SoC top, including GPIO and UART0.
#include "Ve04_tang_primer_25k.h"
#include "verilated.h"
#include <cstdio>
#include <vector>
double sc_time_stamp() { return 0; }
int main(int argc,char **argv) {
    Verilated::commandArgs(argc,argv);
    FILE *in=fopen("build/request.hex","r"), *out=fopen("build/reply.hex","w");
    if(!in || !out) return 1;
    std::vector<unsigned> request;
    unsigned v;
    while(fscanf(in,"%x",&v)==1) request.push_back(v);
    fclose(in);
    if(request.size()!=262308) return 2;
    Ve04_tang_primer_25k dut;
    dut.key_n=15; dut.uart_rx=1;
    const unsigned bit=2*(DIVISOR+1);
    unsigned next=50000, src=0, limit=4, dst=0, sample=0, index=0, value=0;
    bool prev=true;
    for(unsigned n=0;n<bit*3200000u && !Verilated::gotFinish();n++) {
        if(src<limit && n>=next) {
            unsigned pos=(n-next)/bit;
            if(pos==10) {src++; next=n+1; dut.uart_rx=1;}
            else dut.uart_rx=((0x200|(request[src]<<1))>>pos)&1;
        }
        dut.clk_50mhz=0; dut.eval();
        dut.clk_50mhz=1; dut.eval();
        bool line=dut.uart_tx;
        if(n>49000 && !sample && prev && !line) {
            sample=n+bit+bit/2; index=0; value=0;
        }
        prev=line;
        if(sample && n==sample) {
            if(index<8) {value|=unsigned(line)<<index++; sample+=bit; continue;}
            if(!line) {printf("framing error %u\n",dst);return 3;}
            sample=0;
            fprintf(out,"%02x\n",value);
            if(dst<65) {
                printf("pin RX %u %02x src %u\n",dst,value,src);
                unsigned expected=dst==0 ? 'R' : dst%2 ? 'A' : dst/2-1;
                if(value!=expected) return 4;
                if(dst%2==0 && dst<64) {limit+=8197; next=n+bit*2;}
            }
            if(++dst==32841) {fclose(out); dut.final(); return 0;}
        }
        if(n>next+bit*100000 && src==limit && dst<65) {
            printf("timeout src %u dst %u\n",src,dst); return 5;
        }
    }
    return 6;
}
