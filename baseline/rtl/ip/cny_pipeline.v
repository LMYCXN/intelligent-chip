// AI reference, 512 pixels per row. Each valid sample advances one column.
// Centre of a 3x3 window trails its newest pixel by WIDTH+1 samples.
module cny_window #(parameter B=8, WIDTH=512, AW=9)(
    input clk, reset, en, input [B-1:0] din,
    output reg valid,
    output reg [B-1:0] a,b, output wire [B-1:0] c,
    output reg [B-1:0] d,e, output wire [B-1:0] f,
    output reg [B-1:0] g,h, output reg [B-1:0] i
);
`ifdef YOSYS
    (* ram_style = (WIDTH==16 ? "logic" : "block") *)
`endif
    reg [2*B-1:0] lines[0:WIDTH-1];
    reg [AW-1:0] x, wx;
    reg [2*B-1:0] prev;
    assign {c,f}=prev;
    always @(posedge clk) begin
        valid <= en && !reset;
        if(reset) x<=0;
        else if(en) begin
            wx<=x;
            x<=x+1'b1;
            prev<=lines[x];
            i<=din;
        end
        if(valid) begin
            lines[wx]<={f,i};
            a<=b; b<=c; d<=e; e<=f; g<=h; h<=i;
        end
    end
endmodule

module cny_pipeline(
    input clk, reset, en, input [7:0] pixel,
    output reg valid, output reg weak_edge, strong_edge
);
    wire [7:0] a,b,c,d,e,f,g,h,i;
    wire v0,v1,v2;
    cny_window gaussian(clk,reset,en,pixel,v0,a,b,c,d,e,f,g,h,i);
    wire [11:0] sum={4'd0,a}+{4'd0,c}+{4'd0,g}+{4'd0,i}+
                    {3'd0,b,1'b0}+{3'd0,d,1'b0}+{3'd0,f,1'b0}+{3'd0,h,1'b0}+
                    {2'd0,e,2'b0}+12'd8;
    wire [7:0] p,q,r,s,t,u,v,w,z;
    cny_window sobel(clk,reset,v0,sum[11:4],v1,p,q,r,s,t,u,v,w,z);
    wire [9:0] east={2'd0,r}+{1'b0,u,1'b0}+{2'd0,z};
    wire [9:0] west={2'd0,p}+{1'b0,s,1'b0}+{2'd0,v};
    wire [9:0] south={2'd0,v}+{1'b0,w,1'b0}+{2'd0,z};
    wire [9:0] north={2'd0,p}+{1'b0,q,1'b0}+{2'd0,r};
    wire [9:0] x=east>=west ? east-west : west-east;
    wire [9:0] y=south>=north ? south-north : north-south;
    wire [10:0] mag=x+y;
    wire [1:0] dir={y,8'd0}<=x*18'd106 ? 0 :
                   {x,8'd0}<=y*18'd106 ? 1 :
                   (east<west)==(south<north) ? 2 : 3;
    wire [12:0] n0,n1,n2,n3,n4,n5,n6,n7,n8;
    cny_window #(.B(13)) nms(clk,reset,v1,{dir,mag},v2,n0,n1,n2,n3,n4,n5,n6,n7,n8);
    reg [10:0] left_mag,right_mag;
    always @* case(n4[12:11])
        0: {left_mag,right_mag}={n3[10:0],n5[10:0]};
        1: {left_mag,right_mag}={n1[10:0],n7[10:0]};
        2: {left_mag,right_mag}={n0[10:0],n8[10:0]};
        default: {left_mag,right_mag}={n2[10:0],n6[10:0]};
    endcase
    wire [10:0] m=n4[10:0];
    wire peak=m>left_mag && m>=right_mag;
    reg [18:0] index;
    wire inside_frame=index[8:0]>=3 && index[8:0]<509 &&
                      index[17:9]>=3 && index[17:9]<509;
    always @(posedge clk) begin
        if(reset) begin index<=-19'd1539; valid<=0; end
        else begin
            valid<=v2 && !index[18];
            if(v2) begin
                index<=index+1'b1;
                weak_edge<=inside_frame && peak && m>=60;
                strong_edge<=inside_frame && peak && m>=140;
            end
        end
    end
endmodule
