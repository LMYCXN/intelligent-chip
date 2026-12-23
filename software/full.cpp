#include "Ve04_tang_primer_25k.h"
#include "verilated.h"
#include <cstdio>
double sc_time_stamp() { return 0; }
int main(int argc, char** argv) {
    Verilated::commandArgs(argc,argv);
    Ve04_tang_primer_25k dut;
    dut.key_n=15; dut.uart_rx=1;
    for(unsigned n=0;n<240000000 && !Verilated::gotFinish();++n) {
        dut.clk_50mhz=0; dut.eval();
        dut.clk_50mhz=1; dut.eval();
        if(n%10000000==0) {printf("clock %u\n",n);fflush(stdout);}
    }
    dut.final();
    return !Verilated::gotFinish();
}
