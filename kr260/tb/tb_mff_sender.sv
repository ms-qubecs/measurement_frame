`timescale 1ns/1ps
`default_nettype none

module tb_mff_sender;
`include "tb_util.svh"

    localparam [47:0] DEST_MAC = 48'h0011_2233_4455;
    localparam [47:0] SRC_MAC = 48'hFCE4_9810_0001;

    logic reset = 1;
    logic [63:0] mask = 64'hFFFF_FFFF_FFFF_FFFF;
    logic sender_reset = 0;
    logic mem_we = 0;
    logic [6:0] mem_addr = 0;
    logic [63:0] mem_wdata = 0;
    wire [63:0] mem_rdata;
    logic [15:0] device_id = 16'h1234, num_qubits = 16'd49, num_info = 16'd1, round_num = 0;
    logic kick = 0;
    wire busy;
    logic [63:0] tick_counter = 0;
    always @(posedge clk) tick_counter <= tick_counter + 1;
    logic [15:0] wait_const = 0, measure_wait = 0;

    wire [127:0] ether_out_data;
    wire ether_out_req, ether_out_en, ether_out_ack;

    mff_sender dut
      (
       .clk(clk), .reset(reset),
       .mff_sender_mask(mask), .mff_sender_reset(sender_reset),
       .mff_sender_mem_we(mem_we), .mff_sender_mem_addr(mem_addr),
       .mff_sender_mem_wdata(mem_wdata), .mff_sender_mem_rdata(mem_rdata),
       .mff_sender_dest_mac(DEST_MAC), .mff_sender_device_id(device_id),
       .mff_sender_num_qubits(num_qubits), .mff_sender_num_info(num_info),
       .mff_sender_round_num(round_num),
       .mff_sender_kick(kick), .mff_sender_busy(busy),
       .ether_out_data(ether_out_data), .ether_out_req(ether_out_req),
       .ether_out_en(ether_out_en), .ether_out_ack(ether_out_ack),
       .tick_counter(tick_counter), .wait_const(wait_const),
       .sender_measure_wait_const(measure_wait), .BASE_SRC_MAC_ADDRESS(SRC_MAC)
       );

    ether_sink#(.MAX_FRAMES(512), .MAX_BEATS(8)) sink
      (
       .clk(clk), .reset(reset), .ack_delay(8'd2),
       .req(ether_out_req), .en(ether_out_en), .data(ether_out_data), .ack(ether_out_ack),
       .tick_counter(tick_counter)
       );

    function automatic [63:0] pattern(input integer idx);
	pattern = {8{idx[7:0]}} ^ 64'h8000_0000_A5A5_5A5A;
    endfunction

    task pulse_kick;
	@(posedge clk) kick <= 1;
	@(posedge clk) kick <= 0;
	@(posedge clk);
    endtask

    task wait_frames(input integer num);
	integer n;
	n = 0;
	while((sink.num_frames < num || busy !== 0) && n < 50000) begin
	    @(posedge clk); #1;
	    n = n + 1;
	end
	repeat(50) @(posedge clk);
	check_eq("number of frames", sink.num_frames, num);
	check_eq("not busy", busy, 0);
    endtask

    // Kick and check "rounds" frames. step ID of the first frame = step
    task run(input integer rounds, input integer step);
	integer f, i;
	logic [127:0] b0, b1, b2, b3;
	f = sink.num_frames;
	round_num <= rounds;
	pulse_kick;
	#1 check_eq("busy after kick", busy, 1);
	wait_frames(f + rounds);
	for(i = 0; i < rounds; i = i + 1) begin
	    b0 = sink.get_beat(f+i, 0);
	    b1 = sink.get_beat(f+i, 1);
	    b2 = sink.get_beat(f+i, 2);
	    b3 = sink.get_beat(f+i, 3);
	    check_eq("number of beats", sink.num_beats[f+i], 5);
	    check_eq("MAC addresses", {b0[79:0], b1[127:112]}, {DEST_MAC, SRC_MAC});
	    check_eq("EtherType, version", b1[111:80], 32'h3434_0002);
	    check_eq("step ID", b1[79:16], step + i);
	    check_eq("device ID", {b1[15:0], b2[127:112]}, {16'h0, device_id});
	    check_eq("num of qubits", b2[111:80], {16'h0, num_qubits});
	    check_eq("num of info", b2[79:48], {16'h0, num_info});
	    // the storage has 128 words and is read cyclically
	    check_eq("payload", {b2[47:0], b3[127:112]}, pattern(i % 128) & mask);
	    check_eq("tick_counter", b3[111:48], sink.get_tick(f+i, 3));
	end
    endtask

    // when each round is generated
    integer num_gen = 0;
    integer gen_cycle [0:255];
    always @(posedge clk) begin
	if(dut.ether_frame_we === 1) begin
	    if(num_gen < 256) gen_cycle[num_gen] <= cycle;
	    num_gen <= num_gen + 1;
	end
    end

    integer i, f, k, w;

    initial begin
	repeat(5) @(posedge clk);
	reset <= 0;
	repeat(5) @(posedge clk);
	check_eq("not busy after reset", busy, 0);

	// storage access
	for(i = 0; i < 128; i = i + 1) begin
	    mem_we <= 1; mem_addr <= i; mem_wdata <= pattern(i);
	    @(posedge clk);
	end
	mem_we <= 0;
	for(i = 0; i < 128; i = i + 1) begin
	    mem_addr <= i;
	    repeat(3) @(posedge clk);
	    #1 check_eq("storage readback", mem_rdata, pattern(i));
	end

	run(1, 0);
	run(5, 1);     // step ID continues over kicks, the storage is read from 0
	run(130, 6);   // longer than the storage

	// other settings
	mask <= 64'hFFFF_0000_FF00_F00F;
	device_id <= 16'hFEDC;
	num_qubits <= 16'd64;
	num_info <= 16'd3;
	wait_const <= 10;
	run(4, 136);

	// interval of rounds = sender_measure_wait_const + 5 cycles.
	// Transmission is slower than generation if the constant is small, so check the
	// time when frames are written to the FIFO. It is also seen at the output if large.
	wait_const <= 0;
	for(k = 0; k < 7; k = k + 1) begin
	    case(k)
		0: w = 0;
		1: w = 1;
		2: w = 10;
		3: w = 100;
		4: w = 255;
		5: w = 256;
		default: w = 1000;
	    endcase
	    measure_wait <= w;
	    num_gen = 0;
	    f = sink.num_frames;
	    run(5, 140 + 5*k);
	    check_eq("number of generated rounds", num_gen, 5);
	    for(i = 1; i < 5; i = i + 1) begin
		check_eq("interval of generation", gen_cycle[i] - gen_cycle[i-1], w + 5);
		if(w >= 100)
		    check_eq("interval of requests", sink.req_cycle[f+i] - sink.req_cycle[f+i-1], w + 5);
	    end
	end
	measure_wait <= 100;

	// round_num = 0 sends nothing
	f = sink.num_frames;
	round_num <= 0;
	pulse_kick;
	#1 check_eq("not busy with round_num = 0", busy, 0);
	wait_frames(f);

	// kick while busy is ignored, and held kick starts only once
	round_num <= 3;
	pulse_kick;
	repeat(50) @(posedge clk);
	kick <= 1;
	repeat(1000) @(posedge clk);
	kick <= 0;
	wait_frames(f + 3);

	// mff_sender_reset stops generating, and clears step ID
	f = sink.num_frames;
	round_num <= 100;
	pulse_kick;
	repeat(250) @(posedge clk); // the 3rd round is waiting
	sender_reset <= 1;
	@(posedge clk);
	sender_reset <= 0;
	@(posedge clk);
	#1 check_eq("not busy after mff_sender_reset", busy, 0);
	repeat(500) @(posedge clk);
	check_eq("stopped by mff_sender_reset", sink.num_frames, f + 3);
	run(2, 0);

	check_eq("protocol errors", sink.protocol_errors, 0);
	finish_test("tb_mff_sender");
    end

endmodule // tb_mff_sender

`default_nettype wire
