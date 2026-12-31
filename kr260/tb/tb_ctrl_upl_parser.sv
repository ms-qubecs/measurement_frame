`timescale 1ns/1ps
`default_nettype none

module tb_ctrl_upl_parser;
`include "tb_util.svh"

    logic reset = 1;

    wire UPLIn_Request, UPLIn_Enable, UPLIn_Ack;
    wire [127:0] UPLIn_Data;
    wire UPLOut_Request, UPLOut_Enable, UPLOut_Ack;
    wire [127:0] UPLOut_Data;

    wire all_reset_kick, dummy_sender_reset, dummy_sender_kick;
    wire [31:0] memory_addr;
    wire [127:0] memory_dout;
    wire memory_we;
    localparam MEMORY_READ_LATENCY = 10;
    logic [127:0] memory_din = 0;
    wire [15:0] device_id, num_qubits, round_num, qubit_id, num_info, round_unit;
    wire debug_tick;
    wire [47:0] target_dest_mac;

    ctrl_upl_parser#(.DESIGN_ID(7), .MEMORY_READ_LATENCY(MEMORY_READ_LATENCY)) dut
      (
       .clk(clk), .reset(reset),
       .UPLIn_Request(UPLIn_Request), .UPLIn_Enable(UPLIn_Enable),
       .UPLIn_Data(UPLIn_Data), .UPLIn_Ack(UPLIn_Ack),
       .UPLOut_Request(UPLOut_Request), .UPLOut_Enable(UPLOut_Enable),
       .UPLOut_Data(UPLOut_Data), .UPLOut_Ack(UPLOut_Ack),
       .all_reset_kick(all_reset_kick),
       .dummy_sender_reset(dummy_sender_reset), .dummy_sender_kick(dummy_sender_kick),
       .memory_addr(memory_addr), .memory_dout(memory_dout), .memory_we(memory_we),
       .memory_din(memory_din),
       .device_id(device_id), .num_qubits(num_qubits), .round_num(round_num),
       .qubit_id(qubit_id), .num_info(num_info), .round_unit(round_unit),
       .debug_tick(debug_tick),
       .target_dest_mac(target_dest_mac)
       );

    upl_host host
      (
       .clk(clk),
       .UPLIn_Request(UPLIn_Request), .UPLIn_Enable(UPLIn_Enable),
       .UPLIn_Data(UPLIn_Data), .UPLIn_Ack(UPLIn_Ack),
       .UPLOut_Request(UPLOut_Request), .UPLOut_Enable(UPLOut_Enable),
       .UPLOut_Data(UPLOut_Data), .UPLOut_Ack(UPLOut_Ack)
       );

    // memory with the same read latency as mff_sender_storage
    logic [127:0] mem [0:15];
    logic [127:0] mem_q [1:MEMORY_READ_LATENCY-1];
    integer m;
    integer num_we = 0, num_kick = 0, num_sender_reset = 0, num_all_reset = 0;
    logic kick_d = 0, sender_reset_d = 0, all_reset_d = 0;
    always @(posedge clk) begin
	if(memory_we === 1) begin
	    mem[memory_addr[3:0]] <= memory_dout;
	    num_we <= num_we + 1;
	end
	mem_q[1] <= mem[memory_addr[3:0]];
	for(m = 2; m < MEMORY_READ_LATENCY; m = m + 1) mem_q[m] <= mem_q[m-1];
	memory_din <= mem_q[MEMORY_READ_LATENCY-1];

	// count rising edges
	kick_d <= dummy_sender_kick;
	sender_reset_d <= dummy_sender_reset;
	all_reset_d <= all_reset_kick;
	if(dummy_sender_kick === 1 && kick_d === 0) num_kick <= num_kick + 1;
	if(dummy_sender_reset === 1 && sender_reset_d === 0) num_sender_reset <= num_sender_reset + 1;
	if(all_reset_kick === 1 && all_reset_d === 0) num_all_reset <= num_all_reset + 1;
    end

    // cycle when STOP_TIMER is received by the DUT
    integer stop_cycle = 0;
    always @(posedge clk) begin
	if(UPLIn_Enable === 1 && UPLIn_Data[127:104] == 24'hE10005) stop_cycle <= host.cycle;
    end

    logic ok;

    // Send a command and check {UDP header, reply opcode, reply data}
    task run(input string name, input [127:0] data0, input [127:0] data1,
	     input [127:0] exp0, input [127:0] exp1);
	host.command(data0, data1, ok);
	check_eq({name, ": replied"}, ok, 1);
	check_eq({name, ": reply beats"}, host.reply_beats, 3);
	check_eq({name, ": reply header"}, host.reply[0], host.REPLY_HEADER);
	check_eq({name, ": reply data0"}, host.reply[1], exp0);
	check_eq({name, ": reply data1"}, host.reply[2], exp1);
    endtask

    // GET_RESULT. returns the counter value and the cycle when it was observed
    task get_result(output [63:0] value, output integer at);
	host.command({24'hE10006, 104'h0}, 0, ok);
	check_eq("GET_RESULT: replied", ok, 1);
	check_eq("GET_RESULT: reply beats", host.reply_beats, 3);
	check_eq("GET_RESULT: reply header", host.reply[0], host.REPLY_HEADER);
	check_eq("GET_RESULT: opcode", host.reply[1][127:96], 32'hE1001600);
	check_eq("GET_RESULT: reserved", host.reply[1][31:0], 0);
	check_eq("GET_RESULT: data1", host.reply[2], 0);
	value = host.reply[1][95:32];
	at = host.reply_cycle[1];
    endtask

    localparam [127:0] DATA_A = 128'h00112233_44556677_8899AABB_CCDDEEFF;
    localparam [127:0] DATA_B = 128'hF0E1D2C3_B4A59687_78695A4B_3C2D1E0F;
    localparam [127:0] CONFIG = {16'h1111, 16'h2222, 16'h3333, 16'h4444, 16'h5555, 16'h6666, 32'h7777_7777};

    integer i, t0, t1, started;
    logic [63:0] v0, v1;

    initial begin
	repeat(5) @(posedge clk);
	reset <= 0;
	repeat(3) @(posedge clk);
	check_eq("config after reset", {device_id, num_qubits, round_num, qubit_id, num_info, round_unit}, 0);
	check_eq("debug_tick after reset", debug_tick, 0);
	check_eq("mac after reset", target_dest_mac, 0);
	check_eq("ready after reset", UPLIn_Ack, 1);

	// run the command set with different latencies of UPLOut_Ack
	for(i = -1; i < 6; i = i + 3) begin
	    host.reply_ack_delay = i;
	    num_we = 0; num_kick = 0; num_sender_reset = 0; num_all_reset = 0;

	    run("SENDER_RESET", {24'hE10000, 104'h0}, 0, {24'hE10010, 104'h0}, 0);
	    check_eq("dummy_sender_reset", num_sender_reset, 1);

	    // memory: {opcode, 8'h0, addr, 31'h0, we, 32'h0}
	    run("MEM_WRITE 3", {32'hE1000100, 32'd3, 32'd1, 32'd0}, DATA_A ^ i,
		{32'hE1001100, 32'd3, 32'd1, 32'd0}, DATA_A ^ i);
	    run("MEM_WRITE 4", {32'hE1000100, 32'd4, 32'd1, 32'd0}, DATA_B,
		{32'hE1001100, 32'd4, 32'd1, 32'd0}, DATA_B);
	    check_eq("memory_we pulses", num_we, 2);
	    run("MEM_READ 3", {32'hE1000100, 32'd3, 32'd0, 32'd0}, 0,
		{32'hE1001100, 32'd3, 32'd0, 32'd0}, DATA_A ^ i);
	    run("MEM_READ 4", {32'hE1000100, 32'd4, 32'd0, 32'd0}, 0,
		{32'hE1001100, 32'd4, 32'd0, 32'd0}, DATA_B);
	    check_eq("no memory_we by read", num_we, 2);

	    run("SET_CONFIG", {24'hE10002, 104'h0}, CONFIG ^ (128'(i + 1) << 32) ^ 128'(i == 2),
		{24'hE10012, 104'h0}, {CONFIG[127:32] ^ 96'(i + 1), 32'(i != 2)});
	    check_eq("debug_tick", debug_tick, i != 2); // only the bit 0 is used
	    check_eq("config", {device_id, num_qubits, round_num, qubit_id, num_info, round_unit},
		     CONFIG[127:32] ^ 96'(i + 1));

	    run("SET_MAC", {24'hE10003, 104'h0}, {48'hA0B0C0D0E0F0, 80'hFFFF},
		{24'hE10013, 104'h0}, {48'hA0B0C0D0E0F0, 80'h0});
	    check_eq("target_dest_mac", target_dest_mac, 48'hA0B0C0D0E0F0);

	    check_eq("no kick yet", num_kick, 0);
	    run("SENDER_KICK", {24'hE10004, 104'h0}, 0, {24'hE10014, 104'h0}, 0);
	    check_eq("dummy_sender_kick", num_kick, 1);

	    // design ID, version, and BUILD_ID_HEX set by Makefile
	    run("GET_VERSION", {24'hE10007, 104'h0}, 0, {24'hE10017, 104'h0},
		{16'd7, 8'd0, 8'd3, 8'd0, 24'h0, 32'h1234ABC1, 32'h0});

	    run("UNKNOWN", {24'hABCDEF, 104'h0}, 0, {24'hE100FF, 104'h0}, 0);

	    // unrelated commands do not have side effects
	    check_eq("config kept", {device_id, num_qubits, round_num, qubit_id, num_info, round_unit},
		     CONFIG[127:32] ^ 96'(i + 1));
	    check_eq("debug_tick kept", debug_tick, i != 2);
	    check_eq("mac kept", target_dest_mac, 48'hA0B0C0D0E0F0);
	    check_eq("kick once", num_kick, 1);
	    check_eq("sender reset once", num_sender_reset, 1);
	    check_eq("no all_reset_kick", num_all_reset, 0);
	    check_eq("kick deasserted", dummy_sender_kick, 0);
	    check_eq("sender reset deasserted", dummy_sender_reset, 0);
	end

	// internal counter: starts from 0 when the reply of SENDER_KICK is completed
	host.reply_ack_delay = 2;
	run("SENDER_KICK", {24'hE10004, 104'h0}, 0, {24'hE10014, 104'h0}, 0);
	started = host.reply_cycle[2];
	repeat(100) @(posedge clk);
	get_result(v0, t0);
	check_eq("counter value", v0, t0 - started - 2);
	repeat(50) @(posedge clk);
	get_result(v1, t1);
	check_eq("counter is running", v1 - v0, t1 - t0);

	// STOP_TIMER holds the value when the command is received
	run("STOP_TIMER", {24'hE10005, 104'h0}, 0, {24'hE10015, 104'h0}, 0);
	get_result(v0, t0);
	check_eq("stopped value", v0, stop_cycle - started);
	repeat(50) @(posedge clk);
	get_result(v1, t1);
	check_eq("counter is stopped", v1, v0);

	// the next kick restarts the counter
	run("SENDER_KICK", {24'hE10004, 104'h0}, 0, {24'hE10014, 104'h0}, 0);
	started = host.reply_cycle[2];
	get_result(v0, t0);
	check_eq("counter restarted", v0, t0 - started - 2);

	// ALL_RESET: UDP header + 1 beat, without reply
	i = host.num_replies;
	host.send({24'hE00000, 104'h0}, 0, 2);
	repeat(50) @(posedge clk);
	check_eq("all_reset_kick", num_all_reset, 1);
	check_eq("all_reset_kick deasserted", all_reset_kick, 0);
	check_eq("no reply for ALL_RESET", host.num_replies, i);
	run("SENDER_RESET after ALL_RESET", {24'hE10000, 104'h0}, 0, {24'hE10010, 104'h0}, 0);

	// reset clears settings
	reset <= 1;
	repeat(3) @(posedge clk);
	reset <= 0;
	repeat(3) @(posedge clk);
	check_eq("config cleared", {device_id, num_qubits, round_num, qubit_id, num_info, round_unit}, 0);
	check_eq("mac cleared", target_dest_mac, 0);

	finish_test("tb_ctrl_upl_parser");
    end

endmodule // tb_ctrl_upl_parser

`default_nettype wire
