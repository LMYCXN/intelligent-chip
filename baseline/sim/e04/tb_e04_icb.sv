`timescale 1ns/1ps

module tb_e04_icb;
    localparam [11:0] PRESCALER = 12'h000;
    localparam [11:0] DIGIT0 = 12'h004;
    localparam [11:0] DIGIT1 = 12'h008;
    localparam [11:0] DIGIT2 = 12'h00c;
    localparam [11:0] DIGIT3 = 12'h010;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg cmd_valid = 1'b0;
    wire cmd_ready;
    reg [11:0] cmd_addr = 12'b0;
    reg cmd_read = 1'b0;
    reg [31:0] cmd_wdata = 32'b0;
    reg [3:0] cmd_wmask = 4'b0;
    wire rsp_valid;
    reg rsp_ready = 1'b1;
    wire [31:0] rsp_rdata;
    wire rsp_err;
    wire [7:0] seg;
    wire [3:0] cc;

    always #20 clk = ~clk;

    e04_display_icb dut (.*);

    task automatic command(input bit read, input [11:0] addr,
                           input [31:0] data, input [3:0] mask);
        cmd_valid = 1'b1;
        cmd_read = read;
        cmd_addr = addr;
        cmd_wdata = data;
        cmd_wmask = mask;
    endtask

    task automatic check_response(input [31:0] data, input bit error);
        if ({rsp_valid, rsp_err, rsp_rdata} !== {1'b1, error, data})
            $fatal(1, "ICB response: valid=%b error=%b data=%h expected error=%b data=%h",
                   rsp_valid, rsp_err, rsp_rdata, error, data);
    endtask

    task automatic transfer(input bit read, input [11:0] addr,
                            input [31:0] data, input [3:0] mask, input bit error);
        @(negedge clk);
        command(read, addr, data, mask);
        @(posedge clk);
        if (cmd_ready !== 1'b1)
            $fatal(1, "ICB command at 0x%h stalled unexpectedly", addr);
        @(negedge clk);
        cmd_valid = 1'b0;
        check_response(read ? data : 32'b0, error);
    endtask

    initial begin
        repeat (3) @(negedge clk);
        if ({cmd_ready, rsp_valid, seg, cc} !== 14'b0)
            $fatal(1, "Reset must clear the response and blank all display pins");
        rst_n = 1'b1;

        // The first digit remains selected for 62,500 clocks at 25 MHz.
        repeat (62499) @(negedge clk);
        if (cc !== 4'b1000 || seg !== 8'h3f)
            $fatal(1, "Power-on scan changed early or drove the wrong digit");
        @(negedge clk);
        if (cc !== 4'b0100)
            $fatal(1, "25 MHz scan did not advance after 62,500 clocks");

        transfer(1, PRESCALER, 62500, 0, 0);
        transfer(0, PRESCALER, 32'h1234_5678, 4'hf, 0);
        transfer(0, PRESCALER, 32'hffff_abcd, 4'b0011, 0);
        transfer(1, PRESCALER, 32'h1234_abcd, 0, 0);
        transfer(0, PRESCALER, 8, 4'hf, 0);
        transfer(0, DIGIT0, 32'hffff_fff4, 4'hf, 0);
        transfer(0, DIGIT1, 3, 4'h1, 0);
        transfer(0, DIGIT2, 2, 4'h1, 0);
        transfer(0, DIGIT3, 1, 4'h1, 0);
        transfer(0, DIGIT0, 8, 4'he, 0);
        transfer(1, DIGIT0, 4, 0, 0);
        transfer(1, DIGIT1, 3, 0, 0);
        transfer(1, DIGIT2, 2, 0, 0);
        transfer(1, DIGIT3, 1, 0, 0);
        transfer(0, 12'h104, 9, 4'hf, 1);
        transfer(1, 12'h104, 0, 0, 1);
        transfer(1, 12'h005, 0, 0, 1);

        // Keep a read response and a following write pending at the same time.
        @(negedge clk);
        rsp_ready = 1'b0;
        command(1, DIGIT0, 0, 0);
        @(negedge clk);
        command(0, DIGIT0, 9, 4'hf);
        repeat (4) begin
            @(negedge clk);
            check_response(4, 0);
            if (cmd_ready !== 1'b0 || dut.digits !== 16'h1234)
                $fatal(1, "A command took effect before the previous response was accepted");
        end
        rsp_ready = 1'b1;
        @(negedge clk);
        cmd_valid = 1'b0;
        check_response(0, 0);
        transfer(1, DIGIT0, 9, 0, 0);
        transfer(0, DIGIT0, 4, 4'hf, 0);

        repeat (32) begin
            @(negedge clk);
            case (cc)
                4'b0001: if (seg !== 8'h06) $fatal(1, "CC1 must show 1");
                4'b0010: if (seg !== 8'h5b) $fatal(1, "CC2 must show 2");
                4'b0100: if (seg !== 8'h4f) $fatal(1, "CC3 must show 3");
                4'b1000: if (seg !== 8'h66) $fatal(1, "CC4 must show 4");
                default: $fatal(1, "CC must select exactly one digit");
            endcase
        end

        transfer(0, PRESCALER, 0, 4'hf, 0);
        @(negedge clk);
        if (cc !== 4'b1000 && cc !== 4'b0100 && cc !== 4'b0010 && cc !== 4'b0001)
            $fatal(1, "Zero prescaler produced an invalid digit select");
        begin
            reg [3:0] previous_cc;
            previous_cc = cc;
            @(negedge clk);
            if (cc !== {previous_cc[0], previous_cc[3:1]})
                $fatal(1, "Zero prescaler must advance on every clock");
        end
        rst_n = 1'b0;
        @(negedge clk);
        if ({cmd_ready, rsp_valid, seg, cc} !== 14'b0)
            $fatal(1, "Second reset failed to clear the peripheral");
        rst_n = 1'b1;
        transfer(1, DIGIT0, 0, 0, 0);
        transfer(1, PRESCALER, 62500, 0, 0);

        $display("PASS E04 ICB: 25 MHz scan, register readback, byte masks, backpressure, errors and reset");
        $finish;
    end

    initial begin
        #4ms;
        $fatal(1, "ICB test timed out");
    end
endmodule
