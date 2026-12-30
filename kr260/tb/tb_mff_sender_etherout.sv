`timescale 1ns/1ps
`default_nettype none

module tb_mff_sender_etherout;
`include "tb_util.svh"

    logic reset = 1;
    logic ether_frame_we = 0;
    logic [351:0] ether_frame_din = 0;
    logic [63:0] tick_counter = 64'h1122_3344_5566_7700;
    always @(posedge clk) tick_counter <= tick_counter + 1;
    logic [15:0] wait_const = 0;

    wire [127:0] ether_out_data;
    wire ether_out_req, ether_out_en, ether_out_ack;
    logic [7:0] ack_delay = 0;

    mff_sender_etherout dut
      (
       .clk(clk), .reset(reset),
       .ether_frame_we(ether_frame_we), .ether_frame_din(ether_frame_din),
       .ether_out_data(ether_out_data), .ether_out_req(ether_out_req),
       .ether_out_en(ether_out_en), .ether_out_ack(ether_out_ack),
       .tick_counter(tick_counter), .wait_const(wait_const)
       );

    ether_sink sink
      (
       .clk(clk), .reset(reset), .ack_delay(ack_delay),
       .req(ether_out_req), .en(ether_out_en), .data(ether_out_data), .ack(ether_out_ack),
       .tick_counter(tick_counter)
       );

    function automatic [351:0] make_frame(input integer idx);
	make_frame = {48'h0011_2233_4455, 48'hFCE4_9810_0001, 16'h3434, 16'h0002,
		      32'hCAFE_0000, idx[31:0], 32'h8765_4321, 32'h0000_0040, 32'h0000_0003,
		      ~idx[31:0], idx[31:0]};
    endfunction

    task push(input integer idx);
	ether_frame_we <= 1;
	ether_frame_din <= make_frame(idx);
	@(posedge clk);
	ether_frame_we <= 0;
	ether_frame_din <= {352{1'b1}};
    endtask

    task wait_frames(input integer num);
	integer n;
	n = 0;
	while(sink.num_frames < num && n < 20000) begin
	    @(posedge clk); #1;
	    n = n + 1;
	end
	repeat(30) @(posedge clk);
	check_eq("number of frames", sink.num_frames, num);
    endtask

    task check_frame(input integer f, input integer idx);
	logic [127:0] b0, b1, b2, b3;
	b0 = sink.get_beat(f, 0);
	b1 = sink.get_beat(f, 1);
	b2 = sink.get_beat(f, 2);
	b3 = sink.get_beat(f, 3);
	check_eq("number of beats", sink.num_beats[f], 5);
	check_eq("length", b0[127:80], 64); // without FCS (44 bytes of MFF, 8 bytes of tick_counter, and padding)
	check_eq("frame", {b0[79:0], b1, b2, b3[127:112]}, make_frame(idx));
	check_eq("tick_counter", b3[111:48], sink.get_tick(f, 3));
	check_eq("padding", {b3[47:0], sink.get_beat(f, 4)}, 0);
    endtask

    integer i, f, w;

    initial begin
	repeat(5) @(posedge clk);
	reset <= 0;
	repeat(20) @(posedge clk);
	check_eq("idle: req", ether_out_req, 0);
	check_eq("idle: en", ether_out_en, 0);
	check_eq("no frames", sink.num_frames, 0);

	// single frames with various ack latencies
	for(i = 0; i < 8; i = i + 1) begin
	    ack_delay <= i * 3;
	    push(i);
	    wait_frames(i + 1);
	    check_frame(i, i);
	end

	// burst: queued frames are sent in order, with the interval of wait_const
	for(w = 0; w <= 20; w = w + 5) begin
	    f = sink.num_frames;
	    wait_const <= w;
	    ack_delay <= w / 5;
	    push(1000*w); // the wait_const is loaded at the end of this frame
	    for(i = 1; i < 10; i = i + 1) push(1000*w + i);
	    wait_frames(f + 10);
	    for(i = 0; i < 10; i = i + 1) begin
		check_frame(f + i, 1000*w + i);
		if(i > 0) check_eq("interval", sink.req_cycle[f+i] - sink.end_cycle[f+i-1], w + 1);
	    end
	end

	// reset discards queued frames
	f = sink.num_frames;
	wait_const <= 0;
	ack_delay <= 100;
	for(i = 0; i < 5; i = i + 1) push(i);
	repeat(10) @(posedge clk);
	reset <= 1;
	repeat(5) @(posedge clk);
	reset <= 0;
	ack_delay <= 0;
	repeat(200) @(posedge clk);
	check_eq("discarded by reset", sink.num_frames, f);
	push(77);
	wait_frames(f + 1);
	check_frame(f, 77);

	check_eq("protocol errors", sink.protocol_errors, 0);
	finish_test("tb_mff_sender_etherout");
    end

endmodule // tb_mff_sender_etherout

`default_nettype wire
