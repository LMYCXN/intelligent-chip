`timescale 1ns/1ps
module uart_tb;
    reg clk_50mhz=0, uart_rx=1;
    wire uart_tx;
    always #10 clk_50mhz=~clk_50mhz;
    e04_tang_primer_25k dut(.clk_50mhz(clk_50mhz), .key_n(4'hf),
        .uart_rx(uart_rx), .uart_tx(uart_tx));
    localparam BIT_NS=8680;
    task send(input [7:0] value);
        integer j;
        begin
            uart_rx=0; #BIT_NS;
            for(j=0;j<8;j=j+1) begin uart_rx=value[j]; #BIT_NS; end
            uart_rx=1; #BIT_NS;
        end
    endtask
    task expect_byte(input [7:0] value);
        integer j;
        reg [7:0] got;
        begin
            @(negedge uart_tx);
            #(BIT_NS*3/2);
            for(j=0;j<8;j=j+1) begin got[j]=uart_tx; #BIT_NS; end
            if(got!==value || uart_tx!==1) $fatal(1,"expected %h got %h",value,got);
        end
    endtask
    `define PERIPS dut.u_soc.e203_soc_ins.u_e203_subsys_top.u_e203_subsys_main.u_e203_subsys_perips
    always @(posedge dut.clk_soc)
        if (`PERIPS.uart0_icb_cmd_valid && `PERIPS.uart0_icb_cmd_ready &&
            (!`PERIPS.uart0_icb_cmd_read || $time%10000==500))
            $display("%t uart addr=%h read=%b data=%h rx=%b",$time,`PERIPS.uart0_icb_cmd_addr,
                `PERIPS.uart0_icb_cmd_read,`PERIPS.uart0_icb_cmd_wdata,`PERIPS.uart0_rxd);
    initial begin
        #1800000;
        $fatal(1,"timeout tx=%b",uart_tx);
    end
    initial begin
        wait (`PERIPS.uart0_icb_cmd_valid && `PERIPS.uart0_icb_cmd_read);
        #20000;
        $display("ready rx=%b", `PERIPS.uart0_rxd);
        fork
            begin send("C"); send("N"); send("Y"); send("1"); end
            expect_byte("R");
        join
        fork
            send(8'hff);
            expect_byte("N");
        join
        $display("PASS E203 UART CNY1 ready and bad index");
        $finish;
    end
    always @(`PERIPS.uart0_rxd) $display("%t RX=%b",$time,`PERIPS.uart0_rxd);
    always @(posedge dut.clk_soc)
        if (`PERIPS.uart0_icb_rsp_valid && `PERIPS.uart0_icb_rsp_ready &&
            `PERIPS.uart0_icb_rsp_rdata!==0)
            $display("%t response=%h",$time,`PERIPS.uart0_icb_rsp_rdata);
endmodule
