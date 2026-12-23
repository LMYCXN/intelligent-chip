// Simulation only. Zero serial wire delay, real CPU loads and stores.
module cny_sim_io(input clk,rst_n,i_icb_cmd_valid,output i_icb_cmd_ready,
    input [31:0] i_icb_cmd_addr,input i_icb_cmd_read,input [31:0] i_icb_cmd_wdata,
    output i_icb_rsp_valid,input i_icb_rsp_ready,output reg [31:0] i_icb_rsp_rdata,
    output io_interrupts_0_0,io_port_txd,input io_port_rxd);
    reg [7:0] stream[0:262307];
    integer src,dst,fd;
    initial begin
        $readmemh("build/request.hex", stream);
        fd=$fopen("build/reply.hex","w");
    end
    assign io_interrupts_0_0=0;
    assign io_port_txd=1;
    assign i_icb_cmd_ready=i_icb_rsp_ready;
    assign i_icb_rsp_valid=i_icb_cmd_valid;
    always @* case(i_icb_cmd_addr[4:0])
        4: i_icb_rsp_rdata={24'd0,stream[src]};
        20: i_icb_rsp_rdata=src<262308 ? 2 : 0;
        default: i_icb_rsp_rdata=0;
    endcase
    always @(posedge clk) begin
        if(!rst_n) begin src<=0; dst<=0; end
        else if(i_icb_cmd_valid && i_icb_cmd_ready) begin
            if(i_icb_cmd_read && i_icb_cmd_addr[4:0]==4) src<=src+1;
            if(!i_icb_cmd_read && i_icb_cmd_addr[4:0]==0) begin
                $fdisplay(fd,"%02x",i_icb_cmd_wdata[7:0]);
                if(dst<65 && (dst==0 || dst[0])) begin
                    $display("tx %0d src %0d status %h",dst,src,i_icb_cmd_wdata[7:0]);
                    if(i_icb_cmd_wdata[7:0]!=(dst==0 ? 8'h52 : 8'h41)) $fatal;
                end
                if(dst==32840) begin $fclose(fd); $finish; end
                dst<=dst+1;
            end
        end
    end
endmodule
