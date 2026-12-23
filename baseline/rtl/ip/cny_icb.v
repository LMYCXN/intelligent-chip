// AI reference. o5 in CNY_UART builds. One outstanding ICB response.
module cny_icb(
    input clk,rst_n,cmd_valid, output wire cmd_ready,
    input [11:0] cmd_addr, input cmd_read, input [31:0] cmd_wdata,
    input [3:0] cmd_wmask, output reg rsp_valid, input rsp_ready,
    output reg [31:0] rsp_rdata, output reg rsp_err,
    output wire [7:0] seg, output wire [3:0] cc
);
    localparam ID=12'h100, CTRL=12'h104, DATA=12'h108, STATUS=12'h10c,
               RESULT=12'h110, CYCLES=12'h114, PASSES=12'h118;
    localparam IDLE=0, LOAD=1, DRAIN=2, CLEAR=3, WALK=4, FINISH=5;
    reg [2:0] state, bytes_left;
    reg [31:0] shift, cycles;
    reg [17:0] passes;
    reg [11:0] words;
    reg [4:0] block_id;
    reg [10:0] tail;
    reg [13:0] out_ptr;
    reg done, fault, pending;
    assign seg=0;
    assign cc=0;
    assign cmd_ready=rst_n && !pending && (!rsp_valid || rsp_ready) &&
                     !(cmd_valid && !cmd_read && (cmd_addr==DATA || cmd_addr==CTRL) && bytes_left!=0);
    wire accept=cmd_valid && cmd_ready;
    wire restart=accept && !cmd_read && cmd_addr==CTRL && cmd_wmask==15 && cmd_wdata==1;
    wire reset=!rst_n || restart;
    wire px=bytes_left!=0;
    wire padding=state==DRAIN && tail!=0;
    wire pv,weak_pixel,strong_pixel;
    cny_pipeline pipe0(clk,reset,px||padding,px ? shift[7:0] : 8'd0,pv,weak_pixel,strong_pixel);

    // Two packed planes: eligible pixels and pixels reached from strong seeds.
    reg [31:0] eligible[0:8191], reached[0:8191];
    reg [17:0] packed_count;
    reg [30:0] weak_pack,strong_pack;
    wire store=pv && packed_count[4:0]==31;
    reg [13:0] fetch;
    reg [13:0] centre;
    reg rd_valid,changed;
    wire scanning=state==WALK && fetch<8209;
    // Alternate direction so either end of a long chain can seed the next row.
    wire reverse_scan=!passes[0];
    wire [12:0] flip={13{reverse_scan}};
    wire [12:0] rd_addr=state==WALK ? (fetch[12:0]^flip) : out_ptr[12:0];
    reg [31:0] sample_word;
    wire window_valid;
    wire [31:0] a,b,c,d,e,f,g,h,i;
    cny_window #(.B(32),.WIDTH(16),.AW(4)) neighbors(
        clk,reset || state!=WALK,rd_valid,sample_word,window_valid,a,b,c,d,e,f,g,h,i);
    // Bit 31 is leftmost. Window overlap across row ends is masked by the border.
    (* ram_style = "logic" *) reg [31:0] previous_row[0:15];
    wire [31:0] fresh=centre>=16 ? previous_row[centre[3:0]] : 32'd0;
    wire [31:0] middle=b|e|h|fresh;
    wire [31:0] lhs=reverse_scan ? (c|f|i) : (a|d|g);
    wire [31:0] rhs=reverse_scan ? (a|d|g) : (c|f|i);
    wire [31:0] around=middle | {lhs[0],middle[31:1]} | {middle[30:0],rhs[31]};
    reg [31:0] mask;
    wire [31:0] expanded=around & mask;
    wire update=state==WALK && window_valid && !centre[13];
    wire altered=expanded!=e;
    wire [13:0] next_centre=centre+{13'd0,window_valid};
    always @(posedge clk) begin
        sample_word<=reached[rd_addr];
        mask<=eligible[next_centre[12:0]^flip];
        if(store) begin
            eligible[packed_count[17:5]]<={weak_pack,weak_pixel};
            reached[packed_count[17:5]]<={strong_pack,strong_pixel};
        end else if(update) begin
            reached[centre[12:0]^flip]<=expanded;
            previous_row[centre[3:0]]<=expanded;
        end
    end
    always @(posedge clk) begin
        if(reset) begin
            packed_count<=0; fetch<=0; centre<=0; rd_valid<=0;
            changed<=0; cycles<=0; passes<=0;
        end else begin
            if(px || state==DRAIN || state==CLEAR || state==WALK) cycles<=cycles+1'b1;
            if(pv) begin
                weak_pack<={weak_pack[29:0],weak_pixel};
                strong_pack<={strong_pack[29:0],strong_pixel};
                packed_count<=packed_count+1'b1;
            end
            rd_valid<=scanning;
            if(state==CLEAR) begin
                centre<=-14'd17; fetch<=0; changed<=0; passes<=passes+1'b1;
            end else if(state==WALK) begin
                if(scanning) fetch<=fetch+1'b1;
                centre<=next_centre;
                if(update && altered) changed<=1;
            end
        end
    end

    always @(posedge clk) begin
        if(!rst_n) begin
            state<=IDLE; rsp_valid<=0; rsp_err<=0; rsp_rdata<=0;
            done<=0; fault<=0; pending<=0; bytes_left<=0;
            words<=0; block_id<=0; tail<=0; out_ptr<=0; shift<=0;
        end else begin
            if(px) begin bytes_left<=bytes_left-1'b1; shift<=shift>>8; end
            if(padding) tail<=tail-1'b1;
            if(state==DRAIN && store && &packed_count) state<=CLEAR;
            if(state==CLEAR) state<=WALK;
            if(update && centre==8191) begin
                if(changed || altered) state<=CLEAR;
                else begin state<=FINISH; done<=1; end
            end
            if(rsp_ready) rsp_valid<=0;
            if(pending) begin
                pending<=0; rsp_valid<=1;
                rsp_rdata<={sample_word[7:0],sample_word[15:8],sample_word[23:16],sample_word[31:24]};
                out_ptr<=out_ptr+1'b1;
            end
            if(accept) begin
                rsp_valid<=1; rsp_rdata<=0; rsp_err<=0;
                if(cmd_read) case(cmd_addr)
                    ID: rsp_rdata<=32'h31594e43;
                    STATUS: rsp_rdata<={30'b0,fault,done};
                    CYCLES: rsp_rdata<=cycles;
                    PASSES: rsp_rdata<={14'd0,passes};
                    RESULT: if(state==FINISH && !out_ptr[13]) begin
                        pending<=1; rsp_valid<=0;
                    end else rsp_err<=1;
                    default: rsp_err<=1;
                endcase
                else if(cmd_wmask!=15) rsp_err<=1;
                else if(restart) begin
                    state<=LOAD; words<=0; block_id<=0; done<=0; fault<=0;
                    tail<=0; out_ptr<=0;
                end else if(cmd_addr==DATA && state==LOAD && words<2048) begin
                    shift<=cmd_wdata; bytes_left<=4; words<=words+1'b1;
                end else if(cmd_addr==CTRL && state==LOAD && words==2048 &&
                            cmd_wdata==(block_id==31 ? 3 : 2)) begin
                    words<=0;
                    if(block_id==31) begin state<=DRAIN; tail<=1539; done<=0; end
                    else begin done<=1; block_id<=block_id+1'b1; end
                end else begin fault<=1; done<=0; end
            end
        end
    end
endmodule
