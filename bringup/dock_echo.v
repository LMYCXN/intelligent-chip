module dock_echo(input wire clk, input wire uart_rx, output wire uart_tx);
    reg [1:0] sync = 2'b11;
    reg [8:0] ticks = 0;
    reg [13:0] phase = 0;
    always @(posedge clk) begin
        sync <= {sync[0], uart_rx};
        if (ticks == 433) begin
            ticks <= 0;
            phase <= phase + 1;
        end else ticks <= ticks + 1;
    end
    assign uart_tx = phase < 10 ? phase[0] : sync[1];
endmodule
