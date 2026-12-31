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
    localparam MEM_WORDS = 1 << 18;
    logic [17:0] mem_addr = 0;
    logic [63:0] mem_wdata = 0;
    wire [63:0] mem_rdata;
    logic [15:0] device_id = 16'h1234, num_qubits = 16'd49, num_info = 16'd1, round_num = 0;
    logic debug_tick = 0;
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
       .mff_sender_round_num(round_num), .mff_sender_debug_tick(debug_tick),
       .mff_sender_kick(kick), .mff_sender_busy(busy),
       .ether_out_data(ether_out_data), .ether_out_req(ether_out_req),
       .ether_out_en(ether_out_en), .ether_out_ack(ether_out_ack),
       .tick_counter(tick_counter), .wait_const(wait_const),
       .sender_measure_wait_const(measure_wait), .BASE_SRC_MAC_ADDRESS(SRC_MAC)
       );

    ether_sink#(.MAX_FRAMES(8192), .MAX_BEATS(72)) sink
      (
       .clk(clk), .reset(reset), .ack_delay(8'd2),
       .req(ether_out_req), .en(ether_out_en), .data(ether_out_data), .ack(ether_out_ack),
       .tick_counter(tick_counter)
       );

    // contents of the storage
    function automatic [63:0] expected_word(input integer addr);
	expected_word = {4{addr[15:0]}} ^ 64'h8000_7000_A5A5_5A5A ^ {2{addr[31:16], 16'h0}};
    endfunction

`include "frame_check.svh"

    task pulse_kick;
	@(posedge clk) kick <= 1;
	@(posedge clk) kick <= 0;
	@(posedge clk);
    endtask

    task wait_frames(input integer num);
	integer n;
	n = 0;
	while((sink.num_frames < num || busy !== 0) && n < 1000000) begin
	    @(posedge clk); #1;
	    n = n + 1;
	end
	repeat(50) @(posedge clk);
	check_eq("number of frames", sink.num_frames, num);
	check_eq("not busy", busy, 0);
    endtask

    // Kick and check "rounds" frames. step ID of the first frame = step
    task run(input integer rounds, input integer step);
	integer f, i, bytes, words;
	logic [287:0] header;
	f = sink.num_frames;
	bytes = payload_size(num_qubits, num_info);
	words = (bytes + 7) / 8;
	round_num <= rounds;
	pulse_kick;
	#1 check_eq("busy after kick", busy, 1);
	wait_frames(f + rounds);
	// frames of a kick use successive words from the address 0, cyclically
	for(i = 0; i < rounds; i = i + 1) begin
	    header = {DEST_MAC, SRC_MAC, 32'h3434_0002, 64'(step + i), {16'h0, device_id},
		      {16'h0, num_qubits}, {16'h0, num_info}};
	    check_mff_frame(f + i, debug_tick ? with_tick(f + i, header) : header, bytes, words * i, mask);
	end
    endtask

    // The setting has to be stable before kick, to calculate the payload length
    task set_size(input integer qubits, input integer info);
	num_qubits <= qubits;
	num_info <= info;
	repeat(4) @(posedge clk);
    endtask

    // A kick with an invalid size sends nothing
    task run_invalid(input integer qubits, input integer info);
	integer f;
	f = sink.num_frames;
	set_size(qubits, info);
	round_num <= 3;
	pulse_kick;
	#1 check_eq("not busy with an invalid size", busy, 0);
	wait_frames(f);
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

    integer i, f, k, w, step;
    logic [287:0] hdr;

    initial begin
	repeat(5) @(posedge clk);
	reset <= 0;
	repeat(5) @(posedge clk);
	check_eq("not busy after reset", busy, 0);

	// storage access
	for(i = 0; i < MEM_WORDS; i = i + 1) begin
	    mem_we <= 1; mem_addr <= i; mem_wdata <= expected_word(i);
	    @(posedge clk);
	end
	mem_we <= 0;
	for(i = 0; i < MEM_WORDS; i = i + 4099) begin
	    mem_addr <= i;
	    repeat(11) @(posedge clk);
	    #1 check_eq("storage readback", mem_rdata, expected_word(i));
	end

	run(1, 0);
	run(5, 1);     // step ID continues over kicks, the storage is read from 0
	run(130, 6);

	// other settings
	mask <= 64'hFFFF_0000_FF00_F00F;
	device_id <= 16'hFEDC;
	set_size(64, 3);
	wait_const <= 10;
	run(4, 136);
	mask <= 64'hFFFF_FFFF_FFFF_FFFF;
	set_size(64, 1);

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

	// variable length
	wait_const <= 0;
	step = 175;
	for(k = 0; k < 14; k = k + 1) begin
	    case(k)
		0: set_size(1, 1);       // 1 byte
		1: set_size(64, 1);
		2: set_size(65, 1);      // 9 bytes
		3: set_size(128, 1);
		4: set_size(100, 3);     // 39 bytes
		5: set_size(8, 1000);    // 1000 bytes
		6: set_size(8000, 1);    // 1000 bytes
		7: set_size(7993, 1);    // 1000 bytes
		8: set_size(7992, 1);    // 999 bytes
		9: set_size(3999, 2);    // 1000 bytes
		10: set_size(49, 3);     // 21 bytes
		11: set_size(17, 5);     // 15 bytes
		12: set_size(1, 17);
		default: set_size(200, 1);
	    endcase
	    run(5, step);
	    step = step + 5;
	end

	// longer than the storage: 125 words x 2100 = 262500 words
	set_size(8000, 1);
	measure_wait <= 0;
	run(2100, step);
	measure_wait <= 100;
	step = step + 2100;

	// invalid sizes: 0, and more than 1000 bytes
	run_invalid(0, 1);
	run_invalid(64, 0);
	run_invalid(0, 0);
	run_invalid(8001, 1);
	run_invalid(8, 1001);
	run_invalid(65535, 65535);
	run_invalid(16384, 32768); // 2^26 bytes

	// changes of the size during a kick are not applied until the next kick
	set_size(100, 1);
	f = sink.num_frames;
	round_num <= 4;
	pulse_kick;
	set_size(500, 2);
	wait_frames(f + 4);
	for(i = 0; i < 4; i = i + 1)
	    check_mff_frame(f + i, {DEST_MAC, SRC_MAC, 32'h3434_0002, 64'(step + i), {16'h0, device_id},
				    32'd100, 32'd1}, 13, 2 * i, mask);
	step = step + 4;
	run(4, step);
	step = step + 4;

	// debug_tick: tick_counter in the upper 32 bits of the step ID. The step ID continues
	debug_tick <= 1;
	run(5, step);
	set_size(64, 1);
	run(5, step + 5);
	debug_tick <= 0;
	run(3, step + 10);
	step = step + 13;

	// changes of debug_tick during a kick are not applied until the next kick
	for(k = 0; k < 2; k = k + 1) begin
	    debug_tick <= k;
	    f = sink.num_frames;
	    round_num <= 4;
	    pulse_kick;
	    debug_tick <= 1 - k;
	    wait_frames(f + 4);
	    for(i = 0; i < 4; i = i + 1) begin
		hdr = {DEST_MAC, SRC_MAC, 32'h3434_0002, 64'(step + i), {16'h0, device_id}, 32'd64, 32'd1};
		check_mff_frame(f + i, k == 1 ? with_tick(f + i, hdr) : hdr, 8, i, mask);
	    end
	    step = step + 4;
	end
	debug_tick <= 0;

	// more frames than the FIFO, generated faster than sent: no frames are lost
	set_size(64, 1);
	measure_wait <= 0;
	wait_const <= 16'h20;
	run(1000, step);
	wait_const <= 0;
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
