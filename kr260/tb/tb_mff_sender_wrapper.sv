`timescale 1ns/1ps
`default_nettype none

// End-to-end test: control by UDP commands, and check the output frames.
module tb_mff_sender_wrapper;
`include "tb_util.svh"

    localparam [47:0] DEST_MAC = 48'h0011_2233_4455;
    localparam [47:0] SRC_MAC = 48'hFCE4_9810_0001;

    logic reset = 1;

    wire UPLIn_Request, UPLIn_Enable, UPLIn_Ack;
    wire [127:0] UPLIn_Data;
    wire UPLOut_Request, UPLOut_Enable, UPLOut_Ack;
    wire [127:0] UPLOut_Data;
    wire [127:0] ether_out_data;
    wire ether_out_req, ether_out_en, ether_out_ack;
    wire all_reset_kick;
    logic [63:0] tick_counter = 0;
    always @(posedge clk) tick_counter <= tick_counter + 1;

    mff_sender_wrapper dut
      (
       .clk(clk), .reset(reset),
       .UPLIn_Request(UPLIn_Request), .UPLIn_Enable(UPLIn_Enable),
       .UPLIn_Data(UPLIn_Data), .UPLIn_Ack(UPLIn_Ack),
       .UPLOut_Request(UPLOut_Request), .UPLOut_Enable(UPLOut_Enable),
       .UPLOut_Data(UPLOut_Data), .UPLOut_Ack(UPLOut_Ack),
       .ether_out_data(ether_out_data), .ether_out_req(ether_out_req),
       .ether_out_en(ether_out_en), .ether_out_ack(ether_out_ack),
       .ctrl_upl_all_reset_kick(all_reset_kick),
       .tick_counter(tick_counter),
       .wait_const(16'd4), .sender_measure_wait_const(16'd20),
       .BASE_SRC_MAC_ADDRESS(SRC_MAC)
       );

    upl_host host
      (
       .clk(clk),
       .UPLIn_Request(UPLIn_Request), .UPLIn_Enable(UPLIn_Enable),
       .UPLIn_Data(UPLIn_Data), .UPLIn_Ack(UPLIn_Ack),
       .UPLOut_Request(UPLOut_Request), .UPLOut_Enable(UPLOut_Enable),
       .UPLOut_Data(UPLOut_Data), .UPLOut_Ack(UPLOut_Ack)
       );

    ether_sink sink
      (
       .clk(clk), .reset(reset), .ack_delay(8'd1),
       .req(ether_out_req), .en(ether_out_en), .data(ether_out_data), .ack(ether_out_ack),
       .tick_counter(tick_counter)
       );

    integer num_all_reset = 0;
    always @(posedge clk) if(all_reset_kick === 1) num_all_reset <= num_all_reset + 1;

    logic ok;

    task command(input string name, input [127:0] data0, input [127:0] data1, input [23:0] exp_opcode);
	host.command(data0, data1, ok);
	check_eq({name, ": replied"}, ok, 1);
	check_eq({name, ": reply beats"}, host.reply_beats, 3);
	check_eq({name, ": reply header"}, host.reply[0], host.REPLY_HEADER);
	check_eq({name, ": opcode"}, host.reply[1][127:104], exp_opcode);
    endtask

    function automatic [63:0] pattern(input integer idx);
	pattern = {32'hC0DE_0000 + idx[31:0], ~idx[31:0]};
    endfunction

    task check_frames(input integer f, input integer num, input integer step, input debug_tick = 0);
	integer i, n;
	logic [127:0] b0, b1, b2, b3;
	logic [63:0] tick;
	n = 0;
	while(sink.num_frames < f + num && n < 10000) begin
	    @(posedge clk); #1;
	    n = n + 1;
	end
	repeat(100) @(posedge clk);
	check_eq("number of frames", sink.num_frames, f + num);
	for(i = 0; i < num; i = i + 1) begin
	    b0 = sink.get_beat(f+i, 0);
	    b1 = sink.get_beat(f+i, 1);
	    b2 = sink.get_beat(f+i, 2);
	    b3 = sink.get_beat(f+i, 3);
	    tick = sink.get_tick(f+i, 1);
	    check_eq("number of beats", sink.num_beats[f+i], 5);
	    check_eq("length", b0[127:80], 64);
	    check_eq("header", {b0[79:0], b1, b2[127:48]},
		     {DEST_MAC, SRC_MAC, 16'h3434, 16'h0002, debug_tick ? tick[31:0] : 32'h0, 32'(step + i),
		      32'h0000_00A1, 32'd49, 32'd1});
	    // 49 qubits: 7 bytes are sent, and the last byte of the word is cleared
	    check_eq("payload", {b2[47:0], b3[127:112]}, pattern(i) & 64'hFFFF_FFFF_FFFF_FF00);
	    check_eq("padding", {b3[111:0], sink.get_beat(f+i, 4)}, 0);
	end
    endtask

    integer i, j;
    logic [767:0] long_frame;

    initial begin
	repeat(5) @(posedge clk);
	reset <= 0;
	repeat(5) @(posedge clk);

	// storage: only the upper 64 bits of a 128-bit word are implemented
	for(i = 0; i < 16; i = i + 1)
	    command("MEM_WRITE", {32'hE1000100, i[31:0], 32'd1, 32'd0}, {pattern(i), 64'h0}, 24'hE10011);
	for(i = 0; i < 16; i = i + 1) begin
	    command("MEM_READ", {32'hE1000100, i[31:0], 32'd0, 32'd0}, 0, 24'hE10011);
	    check_eq("readback", host.reply[2][127:64], pattern(i));
	end

	// design ID = 1 (top_kr260), version, and the build ID when it is not given
	command("GET_VERSION", {24'hE10007, 104'h0}, 0, 24'hE10017);
	check_eq("version", host.reply[2], {16'd1, 8'd0, 8'd3, 8'd0, 24'h0, 32'hFFFFFFFF, 32'h0});

	// kick before configuration (round_num = 0) sends nothing
	command("SENDER_KICK", {24'hE10004, 104'h0}, 0, 24'hE10014);
	check_frames(0, 0, 0);

	// {device_id = device ID, num_qubits = #. of qubits, round_num, qubit_id,
	//  num_info = #. of info bits, round_unit, 32'h0}
	command("SET_CONFIG", {24'hE10002, 104'h0},
		{16'h00A1, 16'd49, 16'd16, 16'hBBBB, 16'd1, 16'hCCCC, 32'h0}, 24'hE10012);
	command("SET_MAC", {24'hE10003, 104'h0}, {DEST_MAC, 80'h0}, 24'hE10013);
	command("SENDER_KICK", {24'hE10004, 104'h0}, 0, 24'hE10014);
	check_frames(0, 16, 0);

	// step ID continues over kicks, and is cleared by SENDER_RESET
	command("SENDER_KICK", {24'hE10004, 104'h0}, 0, 24'hE10014);
	check_frames(16, 16, 16);
	command("SENDER_RESET", {24'hE10000, 104'h0}, 0, 24'hE10010);
	command("SENDER_KICK", {24'hE10004, 104'h0}, 0, 24'hE10014);
	check_frames(32, 16, 0);

	// debug_tick is set by the last bit of SET_CONFIG, and cleared by the next one
	command("SET_CONFIG", {24'hE10002, 104'h0},
		{16'h00A1, 16'd49, 16'd16, 16'hBBBB, 16'd1, 16'hCCCC, 32'h1}, 24'hE10012);
	check_eq("SET_CONFIG: debug_tick", host.reply[2][31:0], 1);
	command("SENDER_KICK", {24'hE10004, 104'h0}, 0, 24'hE10014);
	check_frames(48, 16, 16, 1);
	command("SET_CONFIG", {24'hE10002, 104'h0},
		{16'h00A1, 16'd49, 16'd16, 16'hBBBB, 16'd1, 16'hCCCC, 32'hFFFF_FFFE}, 24'hE10012);
	check_eq("SET_CONFIG: no debug_tick", host.reply[2][31:0], 0);
	command("SENDER_KICK", {24'hE10004, 104'h0}, 0, 24'hE10014);
	check_frames(64, 16, 32);

	// variable length: 100 qubits x 3 = 39 bytes = 5 words per frame
	for(i = 0; i < 15; i = i + 1)
	    command("MEM_WRITE", {32'hE1000100, i[31:0], 32'd1, 32'd0}, {pattern(1000 + i), 64'h0}, 24'hE10011);
	// all the 18bit of the address are valid
	for(i = 4; i < 18; i = i + 1)
	    command("MEM_WRITE", {32'hE1000100, 32'(1 << i), 32'd1, 32'd0}, {pattern(2000 + i), 64'h0}, 24'hE10011);
	command("MEM_WRITE", {32'hE1000100, 32'd262143, 32'd1, 32'd0}, {pattern(262143), 64'h0}, 24'hE10011);
	for(i = 4; i < 18; i = i + 1) begin
	    command("MEM_READ", {32'hE1000100, 32'(1 << i), 32'd0, 32'd0}, 0, 24'hE10011);
	    check_eq("readback 2^i", host.reply[2][127:64], pattern(2000 + i));
	end
	command("MEM_READ", {32'hE1000100, 32'd262143, 32'd0, 32'd0}, 0, 24'hE10011);
	check_eq("readback 262143", host.reply[2][127:64], pattern(262143));
	command("MEM_READ", {32'hE1000100, 32'd14, 32'd0, 32'd0}, 0, 24'hE10011);
	check_eq("readback 14", host.reply[2][127:64], pattern(1014));
	command("SET_CONFIG", {24'hE10002, 104'h0},
		{16'h00A1, 16'd100, 16'd3, 16'h0, 16'd3, 16'h0, 32'h0}, 24'hE10012);
	command("SENDER_KICK", {24'hE10004, 104'h0}, 0, 24'hE10014);
	repeat(300) @(posedge clk);
	check_eq("number of long frames", sink.num_frames, 83);
	for(i = 0; i < 3; i = i + 1) begin
	    // 6(length) + 36(header) + 39(payload) = 81 bytes = 6 beats
	    check_eq("long: number of beats", sink.num_beats[80+i], 6);
	    for(j = 0; j < 6; j = j + 1) long_frame[767 - 128*j -: 128] = sink.get_beat(80+i, j);
	    check_eq("long: length", long_frame[767 -: 48], 75);
	    check_eq("long: header", long_frame[719 -: 288],
		     {DEST_MAC, SRC_MAC, 16'h3434, 16'h0002, 64'(48 + i), 32'h0000_00A1, 32'd100, 32'd3});
	    for(j = 0; j < 5; j = j + 1)
		check_eq("long: payload", long_frame[431 - 64*j -: 64],
			 pattern(1000 + 5*i + j) & (j == 4 ? 64'hFFFF_FFFF_FFFF_FF00 : 64'hFFFF_FFFF_FFFF_FFFF));
	    check_eq("long: padding", long_frame[119:0], 0);
	end

	check_eq("no all_reset_kick", num_all_reset, 0);
	host.send({24'hE00000, 104'h0}, 0, 2);
	repeat(20) @(posedge clk);
	check_eq("all_reset_kick", num_all_reset, 1);

	check_eq("protocol errors", sink.protocol_errors, 0);
	finish_test("tb_mff_sender_wrapper");
    end

endmodule // tb_mff_sender_wrapper

`default_nettype wire
