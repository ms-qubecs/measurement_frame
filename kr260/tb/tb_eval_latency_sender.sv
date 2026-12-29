`timescale 1ns/1ps
`default_nettype none

module tb_eval_latency_sender;
`include "tb_util.svh"

    logic reset = 1;
    logic kick = 0;
    wire busy;

    logic [47:0] destination_addr = 0, source_addr = 0;
    logic [15:0] ether_type = 0, mff_version = 0;
    logic [63:0] step_id = 0;
    logic [31:0] device_id = 0, num_qubits = 0, num_info_bits = 0;
    logic [31:0] num_of_bytes = 0;
    logic [63:0] tick_counter = 64'h1122_3344_5566_7700;
    always @(posedge clk) tick_counter <= tick_counter + 1;

    wire [127:0] ether_out_data;
    wire ether_out_req, ether_out_en, ether_out_ack;
    logic [7:0] ack_delay = 0;

    eval_latency_sender dut
      (
       .clk(clk), .reset(reset), .kick(kick), .busy(busy),
       .destination_addr(destination_addr), .source_addr(source_addr),
       .ether_type(ether_type), .mff_version(mff_version), .step_id(step_id),
       .device_id(device_id), .num_qubits(num_qubits), .num_info_bits(num_info_bits),
       .num_of_bytes(num_of_bytes), .tick_counter(tick_counter),
       .ether_out_data(ether_out_data), .ether_out_req(ether_out_req),
       .ether_out_en(ether_out_en), .ether_out_ack(ether_out_ack)
       );

    ether_sink sink
      (
       .clk(clk), .reset(reset), .ack_delay(ack_delay),
       .req(ether_out_req), .en(ether_out_en), .data(ether_out_data), .ack(ether_out_ack),
       .tick_counter(tick_counter)
       );

    task set_fields(input [7:0] tag);
	destination_addr <= {tag, 40'h01_0203_0405};
	source_addr      <= {tag, 40'h11_1213_1415};
	ether_type       <= {tag, 8'h34};
	mff_version      <= {tag, 8'h02};
	step_id          <= {tag, 56'h21_2223_2425_2627};
	device_id        <= {tag, 24'h31_3233};
	num_qubits       <= {tag, 24'h41_4243};
	num_info_bits    <= {tag, 24'h51_5253};
    endtask

    task wait_idle;
	integer n;
	n = 0;
	@(posedge clk);
	while(busy !== 0 && n < 1000) begin
	    @(posedge clk);
	    n = n + 1;
	end
	check_eq("return to idle", busy, 0);
	repeat(3) @(posedge clk);
    endtask

    task check_frame(input integer f, input [7:0] tag, input integer bytes);
	integer payload, nbeats, i;
	logic [287:0] hdr;
	logic [127:0] b0, b1, b2, b3;
	payload = bytes < 24 ? 24 : bytes; // minimum payload = 24 bytes
	// The first 4 beats carry 6(length) + 36(header) + 22(payload) bytes
	nbeats = 4 + (payload - 22 + 15) / 16;
	hdr = {tag, 40'h01_0203_0405, tag, 40'h11_1213_1415, tag, 8'h34, tag, 8'h02,
	       tag, 56'h21_2223_2425_2627, tag, 24'h31_3233, tag, 24'h41_4243, tag, 24'h51_5253};
	b0 = sink.get_beat(f, 0);
	b1 = sink.get_beat(f, 1);
	b2 = sink.get_beat(f, 2);
	b3 = sink.get_beat(f, 3);
	check_eq("number of beats", sink.num_beats[f], nbeats);
	check_eq("length", b0[127:80], 36 + payload + 4);
	check_eq("header", {b0[79:0], b1, b2[127:48]}, hdr);
	// payload[0:7] = tick_counter when ack is accepted
	check_eq("tick_counter", {b2[47:0], b3[127:112]}, sink.get_tick(f, 0));
	check_eq("padding", b3[111:0], 0);
	for(i = 4; i < nbeats; i = i + 1) check_eq("padding", sink.get_beat(f, i), 0);
    endtask

    task send(input [7:0] tag, input integer bytes);
	integer f;
	f = sink.num_frames;
	@(posedge clk);
	set_fields(tag);
	num_of_bytes <= bytes;
	kick <= 1;
	@(posedge clk);
	kick <= 0;
	// inputs are latched by kick
	set_fields(8'hFF);
	num_of_bytes <= 999;
	@(posedge clk);
	#1 check_eq("busy after kick", busy, 1);
	wait_idle;
	check_eq("one frame per kick", sink.num_frames, f + 1);
	check_frame(f, tag, bytes);
    endtask

    integer i, f;

    initial begin
	repeat(5) @(posedge clk);
	check_eq("busy during reset", busy, 1);
	reset <= 0;
	repeat(3) @(posedge clk);
	check_eq("idle after reset", busy, 0);
	check_eq("req after reset", ether_out_req, 0);
	check_eq("en after reset", ether_out_en, 0);

	// around the minimum size and the 16-byte beat boundaries
	send(8'h01, 0);
	send(8'h02, 23);
	send(8'h03, 24);
	send(8'h04, 25);
	for(i = 36; i <= 40; i = i + 1) send(i, i);
	for(i = 52; i <= 56; i = i + 1) send(i, i);
	send(8'h80, 1464); // 1464 + 36 = 1500 bytes

	// latency of ack
	for(i = 1; i <= 10; i = i + 3) begin
	    ack_delay <= i;
	    send(8'h90 + i, 64);
	end

	// kick is edge sensitive: held kick sends only one frame
	ack_delay <= 0;
	f = sink.num_frames;
	@(posedge clk);
	kick <= 1;
	repeat(200) @(posedge clk);
	kick <= 0;
	wait_idle;
	check_eq("held kick", sink.num_frames, f + 1);

	// kick while busy is ignored
	f = sink.num_frames;
	ack_delay <= 20;
	@(posedge clk) kick <= 1;
	@(posedge clk) kick <= 0;
	repeat(5) @(posedge clk);
	kick <= 1;
	@(posedge clk) kick <= 0;
	wait_idle;
	repeat(50) @(posedge clk);
	check_eq("kick while busy", sink.num_frames, f + 1);

	check_eq("protocol errors", sink.protocol_errors, 0);
	finish_test("tb_eval_latency_sender");
    end

endmodule // tb_eval_latency_sender

`default_nettype wire
