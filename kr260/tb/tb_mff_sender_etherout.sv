`timescale 1ns/1ps
`default_nettype none

module tb_mff_sender_etherout;
`include "tb_util.svh"

    logic reset = 1;
    logic ether_frame_we = 0;
    logic [351:0] ether_frame_din = 0;
    wire ether_frame_full;
    logic [63:0] tick_counter = 64'h1122_3344_5566_7700;
    always @(posedge clk) tick_counter <= tick_counter + 1;
    logic [15:0] wait_const = 0;
    logic [63:0] mask = 64'hFFFF_FFFF_FFFF_FFFF;

    wire [11:0] storage_rd_addr;
    wire [127:0] storage_rd_data;
    logic mem_we = 0;
    logic [11:0] mem_addr = 0;
    logic [63:0] mem_wdata = 0;

    wire [127:0] ether_out_data;
    wire ether_out_req, ether_out_en, ether_out_ack;
    logic [7:0] ack_delay = 0;

    mff_sender_etherout dut
      (
       .clk(clk), .reset(reset),
       .ether_frame_we(ether_frame_we), .ether_frame_din(ether_frame_din),
       .ether_frame_full(ether_frame_full),
       .storage_rd_addr(storage_rd_addr), .storage_rd_data(storage_rd_data), .payload_mask(mask),
       .ether_out_data(ether_out_data), .ether_out_req(ether_out_req),
       .ether_out_en(ether_out_en), .ether_out_ack(ether_out_ack),
       .tick_counter(tick_counter), .wait_const(wait_const)
       );

    mff_sender_storage storage
      (
       .clk(clk), .wea(mem_we), .addra(mem_addr), .dina(mem_wdata), .douta(),
       .addrb(storage_rd_addr), .doutb(storage_rd_data)
       );

    ether_sink#(.MAX_FRAMES(512)) sink
      (
       .clk(clk), .reset(reset), .ack_delay(ack_delay),
       .req(ether_out_req), .en(ether_out_en), .data(ether_out_data), .ack(ether_out_ack),
       .tick_counter(tick_counter)
       );

    function automatic [63:0] expected_word(input integer addr);
	expected_word = {~addr[15:0], 16'hA55A, addr[15:0], 16'hC33C} ^ {4{addr[15:0]}};
    endfunction

`include "frame_check.svh"

    function automatic [287:0] make_header(input integer idx);
	make_header = {48'h0011_2233_4455, 48'hFCE4_9810_0001, 16'h3434, 16'h0002,
		       32'hCAFE_0000, idx[31:0], 32'h8765_4321, 32'h0000_0040, 32'h0000_0003};
    endfunction

    task push(input integer idx, input integer bytes, input integer addr);
	ether_frame_we <= 1;
	ether_frame_din <= {make_header(idx), 32'(bytes), 16'((bytes + 7) / 8), 16'(addr)};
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

    integer i, f, w, bytes, addr;

    initial begin
	repeat(5) @(posedge clk);
	reset <= 0;
	for(i = 0; i < 4096; i = i + 1) begin
	    mem_we <= 1; mem_addr <= i; mem_wdata <= expected_word(i);
	    @(posedge clk);
	end
	mem_we <= 0;
	repeat(20) @(posedge clk);
	check_eq("idle: req", ether_out_req, 0);
	check_eq("idle: en", ether_out_en, 0);
	check_eq("no frames", sink.num_frames, 0);

	// all the lengths up to 6 words, and around the maximum, from even and odd addresses,
	// with various ack latencies
	f = 0;
	for(bytes = 1; bytes <= 1000; bytes = (bytes == 48) ? 985 : bytes + 1) begin
	    addr = (bytes * 37) % 4096;
	    ack_delay <= bytes % 7;
	    push(f, bytes, addr);
	    push(f + 1, bytes, addr + 1);
	    wait_frames(f + 2);
	    check_mff_frame(f, make_header(f), bytes, addr, mask);
	    check_mff_frame(f + 1, make_header(f + 1), bytes, addr + 1, mask);
	    f = f + 2;
	end

	// wrap around of the address, at each position of the frame
	for(addr = 4096 - 12; addr < 4096; addr = addr + 1) begin
	    push(addr, 90, addr);
	    wait_frames(f + 1);
	    check_mff_frame(f, make_header(addr), 90, addr, mask);
	    f = f + 1;
	end

	// mask
	mask <= 64'hFFFF_0000_FF00_F00F;
	push(1, 45, 100);
	wait_frames(f + 1);
	check_mff_frame(f, make_header(1), 45, 100, mask);
	mask <= 64'hFFFF_FFFF_FFFF_FFFF;

	// burst of various lengths: queued frames are sent in order, with the interval of
	// wait_const + 1, at least 7 cycles to read the storage
	for(w = 0; w <= 20; w = w + 5) begin
	    f = sink.num_frames;
	    wait_const <= w;
	    ack_delay <= w / 5;
	    push(1000*w, 1, 3); // the wait_const is loaded at the end of this frame
	    for(i = 1; i < 10; i = i + 1) push(1000*w + i, 1 + 13*i, 3 + 100*i);
	    wait_frames(f + 10);
	    for(i = 0; i < 10; i = i + 1) begin
		check_mff_frame(f + i, make_header(1000*w + i), 1 + 13*i, 3 + 100*i, mask);
		if(i > 0) check_eq("interval", sink.req_cycle[f+i] - sink.end_cycle[f+i-1], w + 1 < 7 ? 7 : w + 1);
	    end
	end

	// reset discards queued frames
	f = sink.num_frames;
	wait_const <= 0;
	ack_delay <= 100;
	for(i = 0; i < 5; i = i + 1) push(i, 8, 0);
	repeat(15) @(posedge clk);
	reset <= 1;
	repeat(5) @(posedge clk);
	reset <= 0;
	ack_delay <= 0;
	repeat(200) @(posedge clk);
	check_eq("discarded by reset", sink.num_frames, f);
	push(77, 100, 7);
	wait_frames(f + 1);
	check_mff_frame(f, make_header(77), 100, 7, mask);

	// reset during a frame
	push(78, 1000, 7);
	repeat(40) @(posedge clk);
	check_eq("sending", ether_out_en, 1);
	reset <= 1;
	repeat(5) @(posedge clk);
	reset <= 0;
	repeat(20) @(posedge clk);
	f = sink.num_frames;
	push(79, 1000, 8);
	wait_frames(f + 1);
	check_mff_frame(f, make_header(79), 1000, 8, mask);

	check_eq("protocol errors", sink.protocol_errors, 0);
	finish_test("tb_mff_sender_etherout");
    end

endmodule // tb_mff_sender_etherout

`default_nettype wire
