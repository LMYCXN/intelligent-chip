// Simulation-only probes. No changes to the FPGA logic or bus stimulus.
wire [7:0] smooth = dut.pipe0.sum[11:4];
wire [1:0] nms_dir = dut.pipe0.n4[12:11];
wire [12:0] word_index = dut.centre[12:0]^dut.flip;
wire [31:0] newly_connected = dut.expanded & ~dut.e;
wire rsp_fire = rsp_valid && rsp_ready;
integer requests=0,responses=0,writes=0,delivered=0,stalls=0,emitted=0,pads=0;
reg hold=0;
reg [32:0] held;
always @(posedge clk) if(rst_n) begin
    if(hold && (rsp_valid!==1 || {rsp_err,rsp_rdata}!==held))
        $fatal(1,"Unstable stalled response at %t",$time);
    held <= {rsp_err,rsp_rdata};
    hold <= rsp_valid && !rsp_ready;
    if(rsp_valid && !rsp_ready) stalls<=stalls+1;
    if(dut.accept) requests<=requests+1;
    if(rsp_fire) responses<=responses+1;
    if(dut.accept && !cmd_read && cmd_addr=='h108) writes<=writes+1;
    if(dut.accept && cmd_read && cmd_addr=='h110) delivered<=delivered+1;
    if(dut.pv) emitted<=emitted+1;
    if(dut.padding) pads<=pads+1;
end

// Keep a complete VCD for conversion to FST. The report selects exact
// intervals from the original time axis; no clocks are interpolated.
initial begin
    $dumpfile("build/canny.vcd");
    $dumpvars(0,clk,rst_n,cmd_valid,cmd_ready,cmd_read,cmd_addr,cmd_wmask,
        cmd_wdata,rsp_valid,rsp_ready,rsp_fire,rsp_rdata,rsp_err,dut.accept,
        dut.state,dut.fault,dut.done,dut.restart,dut.bytes_left,dut.words,
        dut.block_id,dut.shift,dut.px,dut.padding,dut.tail,dut.pv,
        dut.pipe0.pixel,dut.pipe0.en,dut.pipe0.v0,dut.pipe0.v1,dut.pipe0.v2,
        dut.pipe0.a,dut.pipe0.b,dut.pipe0.c,dut.pipe0.d,dut.pipe0.e,
        dut.pipe0.f,dut.pipe0.g,dut.pipe0.h,dut.pipe0.i,dut.pipe0.sum,smooth,
        dut.pipe0.east,dut.pipe0.west,dut.pipe0.north,dut.pipe0.south,
        dut.pipe0.x,dut.pipe0.y,dut.pipe0.mag,dut.pipe0.dir,dut.pipe0.index,
        dut.pipe0.m,dut.pipe0.left_mag,dut.pipe0.right_mag,nms_dir,
        dut.pipe0.peak,dut.pipe0.inside_frame,dut.weak_pixel,dut.strong_pixel,
        dut.packed_count,dut.store,dut.cycles,dut.passes,dut.reverse_scan,
        dut.update,dut.centre,word_index,dut.e,dut.mask,dut.around,
        dut.expanded,newly_connected,dut.changed,dut.altered,dut.out_ptr,
        dut.pending,dut.sample_word);
end
