// Testbench for mff_sender
//  - memory port, frame contents (device_id, step_id, payload, mask, ...)
//  - round_num frames are sent for one kick, step_id continues over kicks
//  - sender_measure_wait_const, mff_sender_reset, kick while busy
`timescale 1ns/1ps
`default_nettype none

module tb_mff_sender;
    reg clk = 0;
    always #2 clk = ~clk;

    `include "tb_common.svh"

    reg [63:0] tick_counter = 64'd1000;
    always @(posedge clk) tick_counter <= tick_counter + 1;

    `include "ether_sink.svh"

    localparam [47:0] SRC_MAC = 48'hFC_E4_98_10_00_01;

    reg reset = 1;
    reg [63:0] mask = 64'hFFFFFFFF_FFFFFFFF;
    reg sender_reset = 0;
    reg mem_we = 0;
    reg [6:0] mem_addr = 0;
    reg [63:0] mem_wdata = 0;
    wire [63:0] mem_rdata;
    reg [47:0] dest_mac = 48'h02_00_00_00_00_01;
    reg [15:0] device_id = 0, num_qubits = 0, num_info = 0, round_num = 0;
    reg kick = 0;
    wire busy;
    reg [15:0] wait_const = 0, measure_wait_const = 0;

    mff_sender dut
      (
       .clk(clk), .reset(reset),
       .mff_sender_mask(mask), .mff_sender_reset(sender_reset),
       .mff_sender_mem_we(mem_we), .mff_sender_mem_addr(mem_addr),
       .mff_sender_mem_wdata(mem_wdata), .mff_sender_mem_rdata(mem_rdata),
       .mff_sender_dest_mac(dest_mac), .mff_sender_device_id(device_id),
       .mff_sender_num_qubits(num_qubits), .mff_sender_num_info(num_info),
       .mff_sender_round_num(round_num),
       .mff_sender_kick(kick), .mff_sender_busy(busy),
       .ether_out_data(ether_out_data), .ether_out_req(ether_out_req),
       .ether_out_en(ether_out_en), .ether_out_ack(ether_out_ack),
       .tick_counter(tick_counter), .wait_const(wait_const),
       .sender_measure_wait_const(measure_wait_const),
       .BASE_SRC_MAC_ADDRESS(SRC_MAC)
       );

    function [63:0] pattern(input integer addr);
	pattern = {32'hA5A50000 + addr[31:0], 32'h12345678 ^ {addr[7:0], 24'd0}};
    endfunction

    task set_config(input [15:0] id, input [15:0] qubits, input [15:0] info, input [15:0] rounds);
	begin
	    device_id <= id;
	    num_qubits <= qubits;
	    num_info <= info;
	    round_num <= rounds;
	    @(posedge clk);
	end
    endtask

    task do_kick;
	begin
	    kick <= 1;
	    @(posedge clk);
	    kick <= 0;
	    @(posedge clk);
	end
    endtask

    // Check frames [f, f+num) whose step_id starts from step
    task check_frames(input integer f, input integer num, input integer step);
	integer k;
	for(k = 0; k < num; k = k + 1)
	  ether_check_mff(f + k, dest_mac, SRC_MAC, 16'h3434, 16'h0002, step + k,
			  {16'd0, device_id}, {16'd0, num_qubits}, {16'd0, num_info},
			  pattern(k % 128) & mask);
    endtask

    integer i, base, interval;

    initial begin
	wait_clk(5);
	reset <= 0;
	wait_clk(30);
	`CHECK_EQ(busy, 1'b0, "idle after reset")

	// Memory
	for(i = 0; i < 128; i = i + 1) begin
	    mem_we <= 1;
	    mem_addr <= i;
	    mem_wdata <= pattern(i);
	    @(posedge clk);
	end
	mem_we <= 0;
	for(i = 0; i < 128; i = i + 1) begin
	    mem_addr <= i;
	    wait_clk(4);
	    `CHECK_EQ(mem_rdata, pattern(i), "memory read back")
	end

	// One frame
	set_config(16'h1234, 16'd64, 16'd1, 16'd1);
	do_kick;
	`CHECK_EQ(busy, 1'b1, "busy after kick")
	ether_wait_frames(1);
	wait_clk(100);
	`CHECK_EQ(busy, 1'b0, "idle after sending")
	`CHECK_EQ(ether_frames, 1, "round_num = 1")
	check_frames(0, 1, 0);

	// step_id continues, memory address restarts from 0
	set_config(16'hFEDC, 16'd49, 16'd3, 16'd4);
	do_kick;
	ether_wait_frames(5);
	wait_clk(100);
	`CHECK_EQ(ether_frames, 5, "round_num = 4")
	check_frames(1, 4, 1);

	// round_num = 0: nothing is sent
	set_config(16'h0001, 16'd64, 16'd1, 16'd0);
	do_kick;
	`CHECK_EQ(busy, 1'b0, "round_num = 0: not busy")
	wait_clk(200);
	`CHECK_EQ(ether_frames, 5, "round_num = 0")

	// mask
	mask <= 64'hFFFF0000_00FF00F1;
	dest_mac <= 48'hAA_BB_CC_DD_EE_FF;
	set_config(16'h0002, 16'd64, 16'd1, 16'd3);
	do_kick;
	ether_wait_frames(8);
	wait_clk(100);
	check_frames(5, 3, 5);
	mask <= 64'hFFFFFFFF_FFFFFFFF;

	// More than 128 rounds: memory address wraps around
	set_config(16'h0003, 16'd64, 16'd1, 16'd300);
	do_kick;
	ether_wait_frames(8 + 300);
	wait_clk(100);
	`CHECK_EQ(ether_frames, 308, "round_num = 300")
	check_frames(8, 300, 8);

	// Interval of frames is controlled by sender_measure_wait_const
	base = ether_frames;
	measure_wait_const <= 100;
	set_config(16'h0004, 16'd64, 16'd1, 16'd4);
	do_kick;
	ether_wait_frames(base + 4);
	wait_clk(10);
	interval = ether_req_tick[base + 1] - ether_req_tick[base];
	$display("interval: %0d clocks (sender_measure_wait_const=100)", interval);
	`CHECK(interval >= 100 && interval <= 110, "sender_measure_wait_const = 100")
	`CHECK_EQ(ether_req_tick[base + 3] - ether_req_tick[base + 2], interval, "interval is constant")
	measure_wait_const <= 250;
	do_kick;
	ether_wait_frames(base + 8);
	wait_clk(10);
	`CHECK_EQ(ether_req_tick[base + 5] - ether_req_tick[base + 4], interval + 150, "sender_measure_wait_const = 250")
	check_frames(base, 4, 308);
	check_frames(base + 4, 4, 312);

	// Kick while busy is ignored
	base = ether_frames;
	do_kick;
	wait_clk(300);
	`CHECK_EQ(busy, 1'b1, "busy between rounds")
	do_kick;
	ether_wait_frames(base + 4);
	wait_clk(1000);
	`CHECK_EQ(ether_frames, base + 4, "kick is ignored while busy")
	check_frames(base, 4, 316);

	// Holding kick starts the sequence only once
	base = ether_frames;
	kick <= 1;
	wait_clk(3000);
	kick <= 0;
	wait_clk(1000);
	`CHECK_EQ(ether_frames, base + 4, "kick is edge sensitive")

	// mff_sender_reset aborts the sequence and clears step_id. The memory is kept.
	base = ether_frames;
	set_config(16'h0005, 16'd64, 16'd1, 16'd10);
	do_kick;
	ether_wait_frames(base + 3);
	sender_reset <= 1;
	wait_clk(3);
	sender_reset <= 0;
	wait_clk(1000);
	`CHECK_EQ(busy, 1'b0, "aborted by mff_sender_reset")
	`CHECK_EQ(ether_frames, base + 3, "no more frames after mff_sender_reset")
	base = ether_frames;
	set_config(16'h0006, 16'd64, 16'd1, 16'd2);
	do_kick;
	ether_wait_frames(base + 2);
	wait_clk(10);
	check_frames(base, 2, 0);

	tb_finish;
    end

    initial tb_watchdog(200000);

endmodule // tb_mff_sender

`default_nettype wire
