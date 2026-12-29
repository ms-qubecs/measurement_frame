// Testbench for ctrl_upl_parser
// Every command of docs/kr260_control_packet_format.md is sent and
// both the response and the outputs to the sender are checked.
`timescale 1ns/1ps
`default_nettype none

module tb_ctrl_upl_parser;
    reg clk = 0;
    always #2 clk = ~clk;

    `include "tb_common.svh"
    `include "upl_bfm.svh"

    reg reset = 1;
    wire all_reset_kick, sender_reset, sender_kick;
    wire [31:0] memory_addr;
    wire [127:0] memory_dout;
    wire memory_we;
    reg [127:0] memory_din = 0;
    wire [15:0] device_id, num_qubits, round_num, qubit_id, num_info, round_unit;
    wire [47:0] target_dest_mac;

    ctrl_upl_parser dut
      (
       .clk(clk), .reset(reset),
       .UPLIn_Request(upl_in_req), .UPLIn_Enable(upl_in_en), .UPLIn_Data(upl_in_data), .UPLIn_Ack(upl_in_ack),
       .UPLOut_Request(upl_out_req), .UPLOut_Enable(upl_out_en), .UPLOut_Data(upl_out_data), .UPLOut_Ack(upl_out_ack),
       .all_reset_kick(all_reset_kick),
       .dummy_sender_reset(sender_reset), .dummy_sender_kick(sender_kick),
       .memory_addr(memory_addr), .memory_dout(memory_dout), .memory_we(memory_we), .memory_din(memory_din),
       .device_id(device_id), .num_qubits(num_qubits), .round_num(round_num),
       .qubit_id(qubit_id), .num_info(num_info), .round_unit(round_unit),
       .target_dest_mac(target_dest_mac)
       );

    // Memory with 2 clocks of read latency, like dummy_sender_storage
    reg [127:0] mem [0:127];
    reg [127:0] mem_q;
    integer we_num = 0;
    always @(posedge clk) begin
	if(memory_we === 1'b1) begin
	    mem[memory_addr[6:0]] <= memory_dout;
	    we_num <= we_num + 1;
	end
	mem_q <= mem[memory_addr[6:0]];
	memory_din <= mem_q;
    end

    // Count rising edges of the pulses
    integer reset_num = 0, kick_num = 0, all_reset_num = 0;
    reg sender_reset_d = 0, sender_kick_d = 0, all_reset_d = 0;
    always @(posedge clk) begin
	sender_reset_d <= sender_reset;
	sender_kick_d <= sender_kick;
	all_reset_d <= all_reset_kick;
	if(sender_reset === 1'b1 && !sender_reset_d) reset_num <= reset_num + 1;
	if(sender_kick === 1'b1 && !sender_kick_d) kick_num <= kick_num + 1;
	if(all_reset_kick === 1'b1 && !all_reset_d) all_reset_num <= all_reset_num + 1;
    end

    wire [95:0] config_out = {device_id, num_qubits, round_num, qubit_id, num_info, round_unit};

    task check_pulses(input integer resets, input integer kicks, input integer writes);
	begin
	    wait_clk(5);
	    `CHECK_EQ(reset_num, resets, "number of dummy_sender_reset")
	    `CHECK_EQ(kick_num, kicks, "number of dummy_sender_kick")
	    `CHECK_EQ(we_num, writes, "number of memory_we")
	    `CHECK_EQ({sender_reset, sender_kick, memory_we, all_reset_kick}, 4'd0, "pulses are released")
	end
    endtask

    task get_counter(output [63:0] value);
	begin
	    upl_command({24'hE10006, 104'd0}, 128'd0);
	    `CHECK_EQ(upl_resp0[127:96], 32'hE1001600, "get counter response")
	    `CHECK_EQ(upl_resp0[31:0], 32'd0, "get counter response: reserved")
	    `CHECK_EQ(upl_resp1, 128'd0, "get counter response: data")
	    value = upl_resp0[95:32];
	end
    endtask

    integer i, t0, t1;
    reg [31:0] addr;
    reg [63:0] c0, c1;

    initial begin
	wait_clk(5);
	`CHECK_EQ({upl_in_ack, upl_out_req, upl_out_en}, 3'd0, "interfaces are idle during reset")
	reset <= 0;
	wait_clk(5);
	`CHECK_EQ(upl_in_ack, 1'b1, "ready after reset")
	`CHECK_EQ(config_out, 96'd0, "config after reset")
	`CHECK_EQ(target_dest_mac, 48'd0, "MAC after reset")

	// Set config (E10002): the example in the document, then distinct values
	upl_set_config(16'd0, 16'd64, 16'd4, 16'd0, 16'd1, 16'd0);
	`CHECK_EQ(config_out, ({16'd0, 16'd64, 16'd4, 16'd0, 16'd1, 16'd0}), "config")
	upl_set_config(16'h1122, 16'h3344, 16'h5566, 16'h7788, 16'h99AA, 16'hBBCC);
	`CHECK_EQ(config_out, 96'h1122_3344_5566_7788_99AA_BBCC, "config")
	check_pulses(0, 0, 0);

	// Set MAC address (E10003)
	upl_set_mac(48'h02_13_24_35_46_57);
	`CHECK_EQ(target_dest_mac, 48'h02_13_24_35_46_57, "target_dest_mac")
	`CHECK_EQ(config_out, 96'h1122_3344_5566_7788_99AA_BBCC, "config is kept")
	check_pulses(0, 0, 0);

	// Memory write/read (E10001)
	for(i = 0; i < 16; i = i + 1)
	  upl_mem_write(i * 8, {4{32'hC0DE0000 + i}} ^ 128'h0123456789ABCDEF);
	check_pulses(0, 0, 16);
	for(i = 0; i < 16; i = i + 1) begin
	    addr = i * 8;
	    `CHECK_EQ(mem[i * 8], {4{32'hC0DE0000 + i}} ^ 128'h0123456789ABCDEF, "memory contents")
	    upl_command({24'hE10001, 8'd0, addr, 32'd0, 32'd0}, 128'd0);
	    `CHECK_EQ(upl_resp0, ({24'hE10011, 8'd0, addr, 32'd0, 32'd0}), "memory read response")
	    `CHECK_EQ(upl_resp1, {4{32'hC0DE0000 + i}} ^ 128'h0123456789ABCDEF, "memory read data")
	end
	check_pulses(0, 0, 16);

	// Sender reset (E10000): settings are kept
	upl_simple(24'hE10000, 24'hE10010);
	check_pulses(1, 0, 16);
	`CHECK_EQ(config_out, 96'h1122_3344_5566_7788_99AA_BBCC, "config is kept over sender reset")
	`CHECK_EQ(target_dest_mac, 48'h02_13_24_35_46_57, "MAC is kept over sender reset")

	// Kick (E10004)
	upl_simple(24'hE10004, 24'hE10014);
	check_pulses(1, 1, 16);

	// Counter (E10006): advances every clock, small just after kick
	get_counter(c0);
	t0 = upl_resp0_cycle;
	`CHECK(c0 < 64'd100, "counter is cleared by kick")
	wait_clk(1000);
	get_counter(c1);
	t1 = upl_resp0_cycle;
	`CHECK_EQ(c1 - c0, 64'd0 + (t1 - t0), "counter counts clocks")

	// Stop counter (E10005): the value is held until the next kick
	upl_simple(24'hE10005, 24'hE10015);
	get_counter(c0);
	`CHECK(c0 > c1, "stopped value")
	wait_clk(500);
	get_counter(c1);
	`CHECK_EQ(c1, c0, "counter is held")
	upl_simple(24'hE10004, 24'hE10014);
	wait_clk(200);
	get_counter(c0);
	`CHECK(c0 >= 64'd200 && c0 < 64'd300, "counter restarts by kick")
	check_pulses(1, 2, 16);

	// Undefined command
	upl_simple(24'hE10007, 24'hE100FF);
	upl_simple(24'h000000, 24'hE100FF);
	upl_simple(24'hE20001, 24'hE100FF);
	check_pulses(1, 2, 16);
	`CHECK_EQ(config_out, 96'h1122_3344_5566_7788_99AA_BBCC, "config is kept over undefined commands")

	// Response waits for a slow Ack
	upl_send({24'hE10004, 104'd0}, 128'd0);
	upl_recv(200);
	`CHECK_EQ(upl_resp0, {24'hE10014, 104'd0}, "slow Ack: response")
	check_pulses(1, 3, 16);

	// All reset (E00000). No normal response is defined, so only the pulse is
	// checked and the parser is initialized by reset afterwards.
	`CHECK_EQ(all_reset_num, 0, "no all_reset_kick by other commands")
	upl_send({24'hE00000, 104'd0}, 128'd0);
	wait_clk(5);
	`CHECK_EQ(all_reset_num, 1, "all_reset_kick")
	`CHECK_EQ(all_reset_kick, 1'b0, "all_reset_kick is released")

	// Reset clears the settings
	reset <= 1;
	wait_clk(3);
	reset <= 0;
	wait_clk(3);
	`CHECK_EQ(config_out, 96'd0, "config is cleared by reset")
	`CHECK_EQ(target_dest_mac, 48'd0, "MAC is cleared by reset")
	upl_set_mac(48'h02_00_00_00_00_01);

	tb_finish;
    end

    initial tb_watchdog(100000);

endmodule // tb_ctrl_upl_parser

`default_nettype wire
