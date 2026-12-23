`timescale 1ns/1ps
module icb_tb;
    reg clk=0,rst_n=0,cmd_valid=0,cmd_read=0,rsp_ready=1;
    reg [11:0] cmd_addr;
    reg [31:0] cmd_wdata;
    reg [3:0] cmd_wmask=15;
    wire cmd_ready,rsp_valid,rsp_err;
    wire [31:0] rsp_rdata;
    wire [7:0] seg;
    wire [3:0] cc;
    cny_icb dut(.*);
    always #20 clk=~clk;
    reg [31:0] src[0:65535], expected[0:8191], reply;
    task automatic bus(input bit rd,input [11:0] addr,input [31:0] data);
        begin
            cmd_valid=1; cmd_read=rd; cmd_addr=addr; cmd_wdata=data;
            #1;
            while(!cmd_ready) @(negedge clk);
            @(negedge clk); cmd_valid=0;
            while(!rsp_valid) @(negedge clk);
            if(rsp_err!==0) $fatal(1,"ICB error %h",addr);
            reply=rsp_rdata;
        end
    endtask
    integer k,errors;
`ifdef CNY_TRACE
    `include "trace.svh"
`endif
    initial begin
        #2000000000; $fatal(1,"timeout");
    end
    initial begin
        $readmemh("build/gray.hex",src);
        $readmemh("build/expected.hex",expected);
`ifndef CNY_TRACE
        $dumpfile("build/canny.vcd");
        $dumpvars(0,dut.state,dut.passes,dut.done,dut.fault,dut.block_id);
`endif
        repeat(4) @(negedge clk);
        rst_n=1;
        bus(1,'h100,0);
        if(reply!==32'h31594e43) $fatal;
        bus(0,'h104,1);
        bus(0,'h104,3);
        bus(1,'h10c,0);
        if(reply!==2) $fatal;
        bus(0,'h104,1);
        for(k=0;k<65536;k=k+1) begin
            bus(0,'h108,src[k]);
            if(k%2048==2047) begin
                bus(0,'h104,k==65535 ? 3 : 2);
                bus(1,'h10c,0);
                while(reply===0) begin
                    repeat(100) @(negedge clk);
                    bus(1,'h10c,0);
                end
                if(reply!==1) $fatal;
            end
        end
        errors=0;
        for(k=0;k<8192;k=k+1) begin
            bus(1,'h110,0);
            if(k%256==0) begin
                rsp_ready=0;
                repeat(3) @(negedge clk);
                if(rsp_valid!==1 || rsp_rdata!==reply) $fatal;
                rsp_ready=1;
            end
            if(reply!==expected[k]) begin
                if(errors<6) $display("word %d expected %h got %h",k,expected[k],reply);
                errors=errors+1;
            end
        end
`ifdef CNY_TRACE
        @(negedge clk);
        if (writes!=65536 || delivered!=8192 || emitted!=262144 ||
            pads!=1539 || stalls!=96 || requests!=responses || dut.fault!==0)
            $fatal(1,"Unexpected frame counters");
        $display("requests=%0d responses=%0d writes=%0d result_words=%0d stalled_cycles=%0d pixels=%0d pad=%0d",requests,responses,writes,delivered,stalls,emitted,pads);
`endif
        $display("cycles=%d passes=%d errors=%d",dut.cycles,dut.passes,errors);
        if(errors) $fatal;
        $display("PASS ICB 262144 pixels");
        $finish;
    end
endmodule
