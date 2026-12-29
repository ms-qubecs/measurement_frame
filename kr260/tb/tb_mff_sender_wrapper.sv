// Testbench for mff_sender_wrapper (ctrl_upl_parser + mff_sender)
// The sender is controlled only by control packets, in the procedure described in
// docs/kr260_control_packet_format.md, and transmitted MFF frames are checked.
`timescale 1ns/1ps
`default_nettype none

module tb_mff_sender_wrapper;
    reg clk = 0;
    always #2 clk = ~clk;

    `include "tb_common.svh"

    reg [63:0] tick_counter = 0;
    always @(posedge clk) tick_counter <= tick_counter + 1;

    `include "upl_bfm.svh"
    `include "ether_sink.svh"

    localparam [47:0] SRC_MAC = 48'hFC_E4_98_10_00_01;
    localparam [47:0] DEST_MAC = 48'h02_00_00_00_00_01;

    reg reset = 1;
    wire all_reset_kick;

    mff_sender_wrapper dut
      (
       .clk(clk), .reset(reset),
       .UPLIn_Request(upl_in_req), .UPLIn_Enable(upl_in_en), .UPLIn_Data(upl_in_data), .UPLIn_Ack(upl_in_ack),
       .UPLOut_Request(upl_out_req), .UPLOut_Enable(upl_out_en), .UPLOut_Data(upl_out_data), .UPLOut_Ack(upl_out_ack),
       .ether_out_data(ether_out_data), .ether_out_req(ether_out_req),
       .ether_out_en(ether_out_en), .ether_out_ack(ether_out_ack),
       .ctrl_upl_all_reset_kick(all_reset_kick),
       .tick_counter(tick_counter),
       .wait_const(16'h0020), .sender_measure_wait_const(16'h00fa), // initial values of VIO
       .BASE_SRC_MAC_ADDRESS(SRC_MAC)
       );

    function [63:0] pattern(input integer addr);
	pattern = 64'h0123456789ABCDEF ^ {8{addr[7:0]}};
    endfunction

    task check_frames(input integer f, input integer num, input integer step,
		      input [15:0] id, input [15:0] qubits, input [15:0] info);
	integer k;
	for(k = 0; k < num; k = k + 1)
	  ether_check_mff(f + k, DEST_MAC, SRC_MAC, 16'h3434, 16'h0002, step + k,
			  {16'd0, id}, {16'd0, qubits}, {16'd0, info}, pattern(k % 128));
    endtask

    integer i;

    initial begin
	wait_clk(5);
	reset <= 0;
	wait_clk(30);

	upl_set_mac(DEST_MAC);
	upl_set_config(16'h0000, 16'd64, 16'd4, 16'd0, 16'd1, 16'd0);
	// Only the upper 64 bits are stored
	for(i = 0; i < 128; i = i + 1)
	  upl_mem_write(i, {pattern(i), 64'hFFFF_FFFF_FFFF_FFFF});
	for(i = 0; i < 128; i = i + 1) begin
	    upl_command({24'hE10001, 8'd0, i, 32'd0, 32'd0}, 128'd0);
	    `CHECK_EQ(upl_resp0, ({24'hE10011, 8'd0, i, 32'd0, 32'd0}), "memory read response")
	    `CHECK_EQ(upl_resp1[127:64], pattern(i), "memory read data")
	end
	// Only the lower 7 bits of the address are valid
	upl_command({24'hE10001, 8'd0, 32'd128 + 32'd5, 32'd0, 32'd0}, 128'd0);
	`CHECK_EQ(upl_resp1[127:64], pattern(5), "address wraps at 128")
	`CHECK_EQ(ether_frames, 0, "nothing is sent before kick")

	// Kick
	upl_simple(24'hE10004, 24'hE10014);
	ether_wait_frames(4);
	wait_clk(1000);
	`CHECK_EQ(ether_frames, 4, "round_num = 4")
	check_frames(0, 4, 0, 16'h0000, 16'd64, 16'd1);

	// Second kick with another configuration, step_id continues
	upl_set_config(16'h00AB, 16'd49, 16'd130, 16'd0, 16'd3, 16'd0);
	upl_simple(24'hE10004, 24'hE10014);
	ether_wait_frames(10);
	// Kick while sending: responded, but no additional frames
	upl_simple(24'hE10004, 24'hE10014);
	ether_wait_frames(134);
	wait_clk(1000);
	`CHECK_EQ(ether_frames, 134, "round_num = 130")
	check_frames(4, 130, 4, 16'h00AB, 16'd49, 16'd3);

	// round_num = 0
	upl_set_config(16'h0001, 16'd64, 16'd0, 16'd0, 16'd1, 16'd0);
	upl_simple(24'hE10004, 24'hE10014);
	wait_clk(1000);
	`CHECK_EQ(ether_frames, 134, "round_num = 0")

	// Sender reset clears step_id only
	upl_set_config(16'h0002, 16'd64, 16'd2, 16'd0, 16'd1, 16'd0);
	upl_simple(24'hE10000, 24'hE10010);
	upl_simple(24'hE10004, 24'hE10014);
	ether_wait_frames(136);
	wait_clk(1000);
	`CHECK_EQ(ether_frames, 136, "after sender reset")
	check_frames(134, 2, 0, 16'h0002, 16'd64, 16'd1);

	// all_reset_kick is brought out
	`CHECK_EQ(all_reset_kick, 1'b0, "all_reset_kick is not asserted")
	fork
	    upl_send({24'hE00000, 104'd0}, 128'd0);
	    begin
		i = 0;
		repeat(20) begin
		    @(posedge clk);
		    if(all_reset_kick === 1'b1) i = i + 1;
		end
	    end
	join
	`CHECK(i > 0, "all_reset_kick by E00000")

	tb_finish;
    end

    initial tb_watchdog(500000);

endmodule // tb_mff_sender_wrapper

`default_nettype wire
