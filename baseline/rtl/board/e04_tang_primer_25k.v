module e04_tang_primer_25k (
`ifdef CNY_UART
    input  wire       uart_rx,
    output wire       uart_tx,
`endif
    input  wire       clk_50mhz,
    input  wire [3:0] key_n,
    output wire [7:0] seg,
    output wire [3:0] cc
);
    // Keep the divider feedback off the dedicated 25 MHz clock network.
    reg divide_by_two = 1'b1;
    (* keep = "true" *) reg clk_soc = 1'b0;
    reg [1:0] reset_button_n = 2'b00;
    reg [12:0] reset_delay = 13'd0;

    always @(posedge clk_50mhz) begin
        divide_by_two <= ~divide_by_two;
        clk_soc <= divide_by_two;
    end

    always @(posedge clk_soc) begin
        reset_button_n <= {reset_button_n[0], key_n[3]};
        if (!reset_button_n[1])
            reset_delay <= 13'd0;
        else if (!reset_delay[12])
            reset_delay <= reset_delay + 13'd1;
    end

    wire [31:0] pads;
`ifdef CNY_UART
    wire [31:0] inputs_gpio = {15'h7fff, uart_rx, 12'hfff, key_n};
    assign uart_tx = pads[17];
`else
    wire [31:0] inputs_gpio = {28'hfffffff, key_n};
`endif
    // Allow the AON boot select synchronizer to settle before releasing reset.
    e203_soc_demo #(.E04_BOARD(1)) u_soc (
        .clk_in          (clk_soc),
        .tck             (1'b0),
        .tms             (1'b1),
        .tdi             (1'b1),
        .tdo             (),
        .gpio_in         (inputs_gpio),
        .gpio_out        (pads),
        .qspi_in         (4'hf),
        .qspi_out        (),
        .qspi_sck        (),
        .qspi_cs         (),
        .erstn           (reset_delay[12]),
        .dbgmode0_n      (1'b1),
        .dbgmode1_n      (1'b1),
        .dbgmode3_n      (1'b1),
        .bootrom_n       (1'b0),
        .aon_pmu_dwakeup_n (1'b1),
        .aon_pmu_padrst  (),
        .aon_pmu_vddpaden (),
        .e04_seg         (seg),
        .e04_cc          (cc)
    );
endmodule
