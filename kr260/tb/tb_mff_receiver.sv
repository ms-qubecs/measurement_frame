`timescale 1ns/1ps
`default_nettype none

module tb_mff_receiver;
`include "tb_util.svh"

    logic reset = 1;
    logic ether_in_req = 0;
    logic ether_in_en = 0;
    logic [127:0] ether_in_data = 0;

    wire mff_valid;
    wire [47:0] dest_mac, src_mac;
    wire [15:0] ether_type, mff_version;
    wire [63:0] mff_step_id;
    wire [31:0] mff_device_id, mff_num_qubits, mff_num_info;
    wire [255:0] mff_payload;

    mff_receiver dut
      (
       .clk(clk), .reset(reset),
       .ether_in_req(ether_in_req), .ether_in_en(ether_in_en), .ether_in_data(ether_in_data),
       .mff_valid(mff_valid),
       .dest_mac(dest_mac), .src_mac(src_mac), .ether_type(ether_type),
       .mff_version(mff_version), .mff_step_id(mff_step_id), .mff_device_id(mff_device_id),
       .mff_num_qubits(mff_num_qubits), .mff_num_info(mff_num_info),
       .mff_payload(mff_payload)
       );

    // the same input with a different EtherType parameter
    wire mff_valid_alt;
    mff_receiver#(.MFF_ETHER_TYPE(16'h88B5)) dut_alt
      (
       .clk(clk), .reset(reset),
       .ether_in_req(ether_in_req), .ether_in_en(ether_in_en), .ether_in_data(ether_in_data),
       .mff_valid(mff_valid_alt),
       .dest_mac(), .src_mac(), .ether_type(),
       .mff_version(), .mff_step_id(), .mff_device_id(),
       .mff_num_qubits(), .mff_num_info(), .mff_payload()
       );

    integer num_valid = 0;
    integer num_valid_alt = 0;
    logic [543:0] captured; // fields at mff_valid
    logic [543:0] captured_log [0:15]; // indexed by num_valid
    always @(posedge clk) begin
	if(mff_valid === 1) begin
	    num_valid <= num_valid + 1;
	    captured <= {dest_mac, src_mac, ether_type, mff_version, mff_step_id,
			 mff_device_id, mff_num_qubits, mff_num_info, mff_payload};
	    captured_log[num_valid] <= {dest_mac, src_mac, ether_type, mff_version, mff_step_id,
					mff_device_id, mff_num_qubits, mff_num_info, mff_payload};
	end
	if(mff_valid_alt === 1) num_valid_alt <= num_valid_alt + 1;
    end

    // e7UDPIP format: {length(48bit), Ethernet frame}. The tail is padded with 0xEE.
    // header = 288bit, payload = 256bit
    task send_frame(input [543:0] frame, input integer num_beats);
	send_beats(frame, num_beats, num_beats);
	@(posedge clk); // minimum gap = 1 cycle
    endtask

    // Send only the first beats of a frame which has num_beats beats, and deassert en
    task send_beats(input [543:0] frame, input integer num_beats, input integer beats_to_send);
	logic [127:0] beat;
	integer i;
	for(i = 0; i < beats_to_send; i = i + 1) begin
	    case(i)
		0: beat = {48'(num_beats*16 - 6), frame[543:464]};
		1: beat = frame[463:336];
		2: beat = frame[335:208];
		3: beat = frame[207:80];
		4: beat = {frame[79:0], {6{8'hEE}}};
		default: beat = {16{8'hEE}};
	    endcase
	    ether_in_en <= 1;
	    ether_in_data <= beat;
	    @(posedge clk);
	end
	ether_in_en <= 0;
	ether_in_data <= {16{8'hDD}};
    endtask

    function automatic [543:0] make_frame(input [15:0] etype, input [63:0] step, input [255:0] payload);
	make_frame = {48'h0011_2233_4455, 48'hFCE4_9810_0001, etype, 16'h0002, step,
		      32'h8765_4321, 32'h0000_0040, 32'h0000_0003, payload};
    endfunction

    localparam [255:0] PAYLOAD0 = 256'h00010203_04050607_08090A0B_0C0D0E0F_10111213_14151617_18191A1B_1C1D1E1F;
    localparam [255:0] PAYLOAD1 = 256'hF0E1D2C3_B4A59687_78695A4B_3C2D1E0F_0123_4567_89AB_CDEF_FEDC_BA98_7654_3210;

    logic [543:0] frame;
    integer i;

    task check_captured(input string name, input [543:0] exp);
	check_eq({name, ": dest_mac"}, captured[543:496], exp[543:496]);
	check_eq({name, ": src_mac"}, captured[495:448], exp[495:448]);
	check_eq({name, ": ether_type"}, captured[447:432], exp[447:432]);
	check_eq({name, ": version"}, captured[431:416], exp[431:416]);
	check_eq({name, ": step_id"}, captured[415:352], exp[415:352]);
	check_eq({name, ": device_id"}, captured[351:320], exp[351:320]);
	check_eq({name, ": num_of_qubits"}, captured[319:288], exp[319:288]);
	check_eq({name, ": num_of_info"}, captured[287:256], exp[287:256]);
	check_eq({name, ": payload"}, captured[255:0], exp[255:0]);
    endtask

    initial begin
	repeat(5) @(posedge clk);
	reset <= 0;
	repeat(5) @(posedge clk);
	check_eq("no valid at idle", num_valid, 0);

	// minimum frame (5 beats) and longer frames. valid is asserted once, after the frame
	for(i = 5; i <= 12; i = i + 1) begin
	    frame = make_frame(16'h3434, 64'h0123_4567_89AB_CD00 + i, i[0] ? PAYLOAD0 : PAYLOAD1);
	    send_frame(frame, i);
	    repeat(5) @(posedge clk);
	    check_eq("valid once per frame", num_valid, i - 4);
	    check_captured("single", frame);
	end

	// frames with other EtherTypes are ignored
	num_valid = 0;
	send_frame(make_frame(16'h0800, 1, PAYLOAD0), 5);
	repeat(5) @(posedge clk);
	check_eq("ignore other EtherType", num_valid, 0);
	check_eq("alt: ignore so far", num_valid_alt, 0);
	send_frame(make_frame(16'h88B5, 1, PAYLOAD0), 5);
	repeat(5) @(posedge clk);
	check_eq("ignore EtherType of alt", num_valid, 0);
	check_eq("MFF_ETHER_TYPE parameter", num_valid_alt, 1);

	// back-to-back frames with a 1-cycle gap
	for(i = 0; i < 10; i = i + 1) begin
	    frame = make_frame(16'h3434, 1000 + i, PAYLOAD1 ^ i);
	    send_frame(frame, 5);
	end
	repeat(5) @(posedge clk);
	check_eq("back-to-back", num_valid, 10);
	for(i = 0; i < 10; i = i + 1) begin
	    captured = captured_log[i];
	    check_captured("back-to-back", make_frame(16'h3434, 1000 + i, PAYLOAD1 ^ i));
	end

	// reset after each beat of a valid frame aborts it, and the next frame is received
	for(i = 1; i <= 5; i = i + 1) begin
	    num_valid = 0;
	    send_beats(make_frame(16'h3434, 2000 + i, PAYLOAD1), 5, i);
	    reset <= 1;
	    repeat(3) @(posedge clk);
	    reset <= 0;
	    repeat(10) @(posedge clk);
	    check_eq("aborted by reset", num_valid, 0);
	    frame = make_frame(16'h3434, 64'hFFFF_FFFF_FFFF_FF00 + i, PAYLOAD0);
	    send_frame(frame, 5);
	    repeat(5) @(posedge clk);
	    check_eq("valid after reset", num_valid, 1);
	    check_captured("after reset", frame);
	end

	finish_test("tb_mff_receiver");
    end

endmodule // tb_mff_receiver

`default_nettype wire
