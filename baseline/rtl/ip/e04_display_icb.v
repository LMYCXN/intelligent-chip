`timescale 1ns/1ps
`default_nettype none

module e04_display_icb (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        cmd_valid,
    output wire        cmd_ready,
    input  wire [11:0] cmd_addr,
    input  wire        cmd_read,
    input  wire [31:0] cmd_wdata,
    input  wire [3:0]  cmd_wmask,
    output reg         rsp_valid,
    input  wire        rsp_ready,
    output reg  [31:0] rsp_rdata,
    output reg         rsp_err,
    output wire [7:0]  seg,
    output wire [3:0]  cc
);
    localparam [11:0] SCAN_PRESCALER = 12'h000;
    localparam [11:0] DIGIT0 = 12'h004;
    localparam [11:0] DIGIT1 = 12'h008;
    localparam [11:0] DIGIT2 = 12'h00c;
    localparam [11:0] DIGIT3 = 12'h010;

    reg [31:0] scan_prescaler;
    reg [31:0] scan_count;
    reg [1:0] scan_digit;
    reg [15:0] digits;
    reg [31:0] read_data;
    reg valid_addr;

    assign cmd_ready = rst_n && (!rsp_valid || rsp_ready);
    wire accept = cmd_valid && cmd_ready;
    wire write_reg = accept && !cmd_read;
    wire write_prescaler = write_reg && cmd_addr == SCAN_PRESCALER && (|cmd_wmask);
    wire scan_tick = scan_prescaler == 0 || scan_count == scan_prescaler - 32'd1;

    always @* begin
        valid_addr = 1'b1;
        case (cmd_addr)
            SCAN_PRESCALER: read_data = scan_prescaler;
            DIGIT0: read_data = {28'b0, digits[3:0]};
            DIGIT1: read_data = {28'b0, digits[7:4]};
            DIGIT2: read_data = {28'b0, digits[11:8]};
            DIGIT3: read_data = {28'b0, digits[15:12]};
            default: begin
                valid_addr = 1'b0;
                read_data = 32'b0;
            end
        endcase
    end

    // One response slot. Hold the response until the ICB master consumes it.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rsp_valid <= 1'b0;
            rsp_rdata <= 32'b0;
            rsp_err <= 1'b0;
        end else if (accept) begin
            rsp_valid <= 1'b1;
            rsp_rdata <= cmd_read ? read_data : 32'b0;
            rsp_err <= !valid_addr;
        end else if (rsp_ready) begin
            rsp_valid <= 1'b0;
        end
    end

    integer byte_index;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scan_prescaler <= 32'd62500; // 25 MHz / 400 digit changes per second.
            digits <= 16'b0;
        end else if (write_prescaler) begin
            for (byte_index = 0; byte_index < 4; byte_index = byte_index + 1) begin
                if (cmd_wmask[byte_index])
                    scan_prescaler[byte_index * 8 +: 8] <= cmd_wdata[byte_index * 8 +: 8];
            end
        end else if (write_reg && cmd_wmask[0]) begin
            case (cmd_addr)
                DIGIT0: digits[3:0] <= cmd_wdata[3:0];
                DIGIT1: digits[7:4] <= cmd_wdata[3:0];
                DIGIT2: digits[11:8] <= cmd_wdata[3:0];
                DIGIT3: digits[15:12] <= cmd_wdata[3:0];
                default: ;
            endcase
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scan_count <= 32'b0;
            scan_digit <= 2'b0;
        end else if (write_prescaler) begin
            scan_count <= 32'b0;
        end else if (scan_tick) begin
            scan_count <= 32'b0;
            scan_digit <= scan_digit + 2'd1;
        end else begin
            scan_count <= scan_count + 32'd1;
        end
    end

    function [6:0] hex_segments;
        input [3:0] digit;
        begin
            case (digit)
                4'h0: hex_segments = 7'h3f;
                4'h1: hex_segments = 7'h06;
                4'h2: hex_segments = 7'h5b;
                4'h3: hex_segments = 7'h4f;
                4'h4: hex_segments = 7'h66;
                4'h5: hex_segments = 7'h6d;
                4'h6: hex_segments = 7'h7d;
                4'h7: hex_segments = 7'h07;
                4'h8: hex_segments = 7'h7f;
                4'h9: hex_segments = 7'h6f;
                4'ha: hex_segments = 7'h77;
                4'hb: hex_segments = 7'h7c;
                4'hc: hex_segments = 7'h39;
                4'hd: hex_segments = 7'h5e;
                4'he: hex_segments = 7'h79;
                4'hf: hex_segments = 7'h71;
                default: hex_segments = 7'h00;
            endcase
        end
    endfunction

    // E04 connects the segments to the anodes and drives CC1–CC4 through NMOS gates.
    // CC1 is leftmost. Register 0 drives the rightmost digit on CC4.
    assign cc = rst_n ? (4'b1000 >> scan_digit) : 4'b0000;
    assign seg = rst_n ? {1'b0, hex_segments(digits[scan_digit * 4 +: 4])} : 8'b0;
endmodule

`default_nettype wire
