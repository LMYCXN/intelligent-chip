`timescale 1ns/1ps

module tb_e04_soc;
    reg clk_50mhz = 1'b0;
    reg [3:0] key_n = 4'b1111;
    wire [7:0] seg;
    wire [3:0] cc;

    always #10 clk_50mhz = ~clk_50mhz;

    e04_tang_primer_25k dut (.*);

    wire [31:0] prescaler = dut.u_soc.e203_soc_ins.u_e203_subsys_top.u_e203_subsys_main
        .u_e203_subsys_perips.gen_e04_display.u_display.scan_prescaler;

    reg [3:0] last_cc = 4'b0;
    reg [3:0] seen = 4'b0;
    reg [15:0] sampled = 16'b0;
    reg [15:0] displayed = 16'b0;
    integer frames = 0;

    function automatic [3:0] decimal_digit(input [7:0] segments);
        case (segments)
            8'h3f: decimal_digit = 0;
            8'h06: decimal_digit = 1;
            8'h5b: decimal_digit = 2;
            8'h4f: decimal_digit = 3;
            8'h66: decimal_digit = 4;
            8'h6d: decimal_digit = 5;
            8'h7d: decimal_digit = 6;
            8'h07: decimal_digit = 7;
            8'h7f: decimal_digit = 8;
            8'h6f: decimal_digit = 9;
            default: decimal_digit = 4'hf;
        endcase
    endfunction

    // Reassemble a displayed decimal number from the external CC and SEG pins.
    always @(negedge clk_50mhz) begin
        if (prescaler != 64) begin
            seen = 4'b0;
        end else if (cc != last_cc) begin
            case (cc)
                4'b1000: begin sampled[3:0] = decimal_digit(seg); seen = 4'b1000; end
                4'b0100: sampled[7:4] = decimal_digit(seg);
                4'b0010: sampled[11:8] = decimal_digit(seg);
                4'b0001: sampled[15:12] = decimal_digit(seg);
                default: $fatal(1, "Invalid digit select while firmware is running: %b", cc);
            endcase
            if (decimal_digit(seg) == 4'hf)
                $fatal(1, "Invalid decimal segment pattern: %h", seg);
            seen = seen | cc;
            if (seen == 4'b1111 && cc == 4'b0001) begin
                displayed = sampled;
                frames = frames + 1;
            end
        end
        last_cc = cc;
    end

    task automatic wait_display(input [15:0] expected);
        integer start_frame;
        start_frame = frames;
        @(frames);
        while (displayed !== expected && frames - start_frame < 40)
            @(frames);
        if (displayed !== expected)
            $fatal(1, "Display did not reach %04h, last frame was %04h", expected, displayed);
    endtask

    task automatic hold_display(input [15:0] expected);
        repeat (10) begin
            @(frames);
            if (displayed !== expected)
                $fatal(1, "Display changed while holding or releasing a button: %04h (expected %04h)",
                       displayed, expected);
        end
    endtask

    initial begin
        $dumpfile("build/e04_soc.vcd");
        $dumpvars(1, tb_e04_soc);
        $dumpvars(1, dut);
        $dumpvars(1, dut.u_soc.e203_soc_ins.u_e203_subsys_top.u_e203_subsys_main
            .u_e203_subsys_perips.gen_e04_display.u_display);

        wait (prescaler == 64); // A cold boot with all external buttons released.
        wait_display(16'h0000);
        $display("BOOT display=%04h", displayed);

        #1 key_n[0] = 1'b0;
        repeat (64) @(negedge clk_50mhz);
        #1 key_n[0] = 1'b1;
        hold_display(16'h0000);
        $display("BOUNCE display=%04h", displayed);

        #1 key_n[0] = 1'b0;
        wait_display(16'h0001);
        hold_display(16'h0001);
        #1 key_n[0] = 1'b1;
        hold_display(16'h0001);
        $display("KEY1 display=%04h", displayed);

        #1 key_n[1] = 1'b0;
        wait_display(16'h0000);
        hold_display(16'h0000);
        #1 key_n[1] = 1'b1;
        hold_display(16'h0000);
        $display("KEY2 display=%04h", displayed);

        #1 key_n[1] = 1'b0;
        wait_display(16'h9999);
        hold_display(16'h9999);
        #1 key_n[1] = 1'b1;
        hold_display(16'h9999);
        $display("KEY2 wrap display=%04h", displayed);

        #1 key_n[0] = 1'b0;
        wait_display(16'h0000);
        hold_display(16'h0000);
        $display("KEY1 wrap display=%04h", displayed);

        #1 key_n[0] = 1'b1;
        hold_display(16'h0000);
        #1 key_n[0] = 1'b0;
        wait_display(16'h0001);
        #1 key_n[0] = 1'b1;
        key_n[3] = 1'b0;
        wait (cc === 4'b0000 && seg === 8'b0);
        repeat (10) @(negedge clk_50mhz);
        #1 key_n[3] = 1'b1;
        wait (prescaler == 64);
        wait_display(16'h0000);
        $display("KEY4 reset display=%04h", displayed);

        $display("PASS E04 SoC: E203 firmware drove the display through GPIO and ICB");
        $finish;
    end

    initial begin
        #5ms;
        $fatal(1, "SoC test timed out: prescaler=%0d frames=%0d", prescaler, frames);
    end
endmodule
