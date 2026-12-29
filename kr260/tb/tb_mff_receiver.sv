// Testbench for mff_receiver
//  - fields of an MFF frame are extracted, and mff_valid is a single pulse after the frame
//  - frames of other EtherTypes do not assert mff_valid
//  - back-to-back frames, long frames and reset
`timescale 1ns/1ps
`default_nettype none

module tb_mff_receiver;
    reg clk = 0;
    always #2 clk = ~clk;

    `include "tb_common.svh"

    reg reset = 1;
    reg ether_in_req = 0, ether_in_en = 0;
    reg [127:0] ether_in_data = 0;

    wire mff_valid;
    wire [47:0] dest_mac, src_mac;
    wire [15:0] ether_type, mff_version;
    wire [63:0] mff_step_id;
    wire [31:0] mff_device_id, mff_num_of_qubits, mff_num_of_info;
    wire [255:0] mff_payload;

    mff_receiver dut
      (
       .clk(clk), .reset(reset),
       .ether_in_req(ether_in_req), .ether_in_en(ether_in_en), .ether_in_data(ether_in_data),
       .mff_valid(mff_valid), .dest_mac(dest_mac), .src_mac(src_mac),
       .ether_type(ether_type), .mff_version(mff_version), .mff_step_id(mff_step_id),
       .mff_device_id(mff_device_id), .mff_num_of_qubits(mff_num_of_qubits),
       .mff_num_of_info(mff_num_of_info), .mff_payload(mff_payload)
       );

    // Another instance with a different header type
    wire alt_valid;
    mff_receiver #(.MFF_HEADER_TYPE(16'h88B5)) dut_alt
      (
       .clk(clk), .reset(reset),
       .ether_in_req(ether_in_req), .ether_in_en(ether_in_en), .ether_in_data(ether_in_data),
       .mff_valid(alt_valid), .dest_mac(), .src_mac(),
       .ether_type(), .mff_version(), .mff_step_id(),
       .mff_device_id(), .mff_num_of_qubits(), .mff_num_of_info(), .mff_payload()
       );

    // All fields in the order of the frame format
    localparam W = 48 + 48 + 16 + 16 + 64 + 32 + 32 + 32 + 256; // 544
    wire [W-1:0] fields = {dest_mac, src_mac, ether_type, mff_version, mff_step_id,
			   mff_device_id, mff_num_of_qubits, mff_num_of_info, mff_payload};

    // Capture at every mff_valid
    integer valid_num = 0, alt_valid_num = 0;
    reg [W-1:0] captured [0:63];
    reg en_d = 0;
    always @(posedge clk) begin
	en_d <= ether_in_en;
	if(mff_valid === 1'b1) begin
	    `CHECK_EQ(en_d, 1'b0, "valid is asserted after the end of the frame")
	    captured[valid_num] <= fields;
	    valid_num <= valid_num + 1;
	end
	if(alt_valid === 1'b1) alt_valid_num <= alt_valid_num + 1;
    end

    function [W-1:0] make_frame(input [15:0] type_, input integer n);
	make_frame = {48'h020000000000 + n, 48'hFCE498100001 + n, type_, 16'h0002,
		      32'h01234567, n, 32'h89ABCDEF ^ n, 32'd64 + n, 32'd1 + n,
		      64'h1111222233334444 ^ {n, n}, 64'h5555666677778888, 64'h9999AAAABBBBCCCC, 64'hDDDDEEEEFFFF0001 + {32'd0, n}};
    endfunction

    // words >= 5; the frame body is followed by non-zero padding
    task send(input [W-1:0] f, input integer words, input integer idle);
	reg [48+W+48-1:0] v;
	integer i;
	begin
	    v = {48'd36 + 48'd32 + 48'd4, f, 48'hEEEEEEEEEEEE}; // length, frame, padding
	    ether_in_en <= 1;
	    for(i = 0; i < words; i = i + 1) begin
		ether_in_data <= (i < 5) ? v[639 - i*128 -: 128] : {4{32'hBAD00000 + i}};
		@(posedge clk);
	    end
	    ether_in_en <= 0;
	    ether_in_data <= {4{32'hBADC0FFE}};
	    wait_clk(idle);
	end
    endtask

    integer i, base;

    initial begin
	wait_clk(5);
	reset <= 0;
	wait_clk(5);
	`CHECK_EQ(mff_valid, 1'b0, "no valid after reset")

	// Single frame. mff_valid is asserted for one clock after the end of the frame.
	fork
	    send(make_frame(16'h3434, 0), 5, 10);
	    begin
		repeat(6) begin
		    @(posedge clk);
		    `CHECK_EQ(mff_valid, 1'b0, "no valid during the frame")
		end
	    end
	join
	`CHECK_EQ(valid_num, 1, "valid is a single pulse")
	`CHECK_EQ(captured[0], make_frame(16'h3434, 0), "fields")
	`CHECK_EQ(fields, make_frame(16'h3434, 0), "fields are kept after valid")

	// Other EtherType
	send(make_frame(16'h0800, 1), 5, 10);
	`CHECK_EQ(valid_num, 1, "other EtherType is ignored")
	send(make_frame(16'h3435, 1), 5, 10);
	`CHECK_EQ(valid_num, 1, "similar EtherType is ignored")

	// MFF_HEADER_TYPE parameter
	`CHECK_EQ(alt_valid_num, 0, "MFF_HEADER_TYPE: not matched")
	send(make_frame(16'h88B5, 1), 5, 10);
	`CHECK_EQ(alt_valid_num, 1, "MFF_HEADER_TYPE: matched")
	`CHECK_EQ(valid_num, 1, "MFF_HEADER_TYPE: default instance")

	// Long frames: words after the 32-byte payload are ignored
	send(make_frame(16'h3434, 2), 6, 10);
	send(make_frame(16'h3434, 3), 94, 10);
	`CHECK_EQ(valid_num, 3, "long frames")
	`CHECK_EQ(captured[1], make_frame(16'h3434, 2), "long frame: fields")
	`CHECK_EQ(captured[2], make_frame(16'h3434, 3), "long frame: fields")

	// Back-to-back frames with one idle clock, mixed with other frames
	base = valid_num;
	for(i = 0; i < 20; i = i + 1)
	  send(make_frame((i % 5 == 4) ? 16'h0806 : 16'h3434, 100 + i), 5 + i % 3, 1);
	wait_clk(10);
	`CHECK_EQ(valid_num - base, 16, "back-to-back: number of frames")
	for(i = 0; i < 16; i = i + 1)
	  `CHECK_EQ(captured[base + i], make_frame(16'h3434, 100 + i + i / 4), "back-to-back: fields")

	// Reset in the middle of a frame
	base = valid_num;
	ether_in_en <= 1;
	ether_in_data <= 128'd0;
	wait_clk(3);
	reset <= 1;
	ether_in_en <= 0;
	wait_clk(3);
	reset <= 0;
	wait_clk(10);
	`CHECK_EQ(valid_num, base, "aborted by reset")
	send(make_frame(16'h3434, 200), 5, 10);
	`CHECK_EQ(valid_num, base + 1, "received after reset")
	`CHECK_EQ(captured[base], make_frame(16'h3434, 200), "after reset: fields")

	tb_finish;
    end

    initial tb_watchdog(100000);

endmodule // tb_mff_receiver

`default_nettype wire
