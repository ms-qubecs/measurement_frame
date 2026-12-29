`timescale 1ns/1ps
`default_nettype none

module tb_dummy_sender_frame_fifo;
`include "tb_util.svh"

    localparam DEPTH = 512;

    logic srst = 1;
    logic [351:0] din = 0;
    logic wr_en = 0;
    logic rd_en = 0;
    wire [351:0] dout;
    wire full, empty, valid, wr_rst_busy, rd_rst_busy;

    dummy_sender_frame_fifo dut
      (
       .clk(clk), .srst(srst),
       .din(din), .wr_en(wr_en), .rd_en(rd_en), .dout(dout),
       .full(full), .empty(empty), .valid(valid),
       .wr_rst_busy(wr_rst_busy), .rd_rst_busy(rd_rst_busy)
       );

    function automatic [351:0] pattern(input integer idx);
	pattern = {11{idx[31:0] ^ 32'hA5A5_0000}};
    endfunction

    task do_reset;
	@(posedge clk) srst <= 1;
	repeat(5) @(posedge clk);
	srst <= 0;
	@(posedge clk);
	while(wr_rst_busy !== 0 || rd_rst_busy !== 0) @(posedge clk);
	#1;
    endtask

    task push(input [351:0] data);
	@(posedge clk);
	wr_en <= 1; din <= data;
	@(posedge clk);
	wr_en <= 0;
    endtask

    // first-word-fall-through: dout is valid before rd_en
    task pop(input string name, input [351:0] expected);
	integer n;
	n = 0;
	#1;
	while(valid !== 1 && n < 20) begin
	    @(posedge clk); #1;
	    n = n + 1;
	end
	check_eq({name, ": valid"}, valid, 1);
	check_eq({name, ": empty"}, empty, 0);
	check_eq(name, dout, expected);
	rd_en = 1;
	@(posedge clk);
	#1 rd_en = 0;
    endtask

    integer i, num, wr_idx, rd_idx;

    initial begin
	do_reset;
	check_eq("empty after reset", empty, 1);
	check_eq("valid after reset", valid, 0);
	check_eq("full after reset", full, 0);

	// single word. dout must be kept until rd_en
	push(pattern(1));
	repeat(10) @(posedge clk);
	pop("single", pattern(1));
	repeat(5) @(posedge clk);
	#1 check_eq("empty after pop", empty, 1);
	check_eq("valid after pop", valid, 0);

	// fill up, and words written while full are dropped.
	// The FWFT output stage may hold a few extra words.
	num = 0;
	while(full !== 1 && num < DEPTH + 10) begin
	    wr_en = 1;
	    din = pattern(100 + num);
	    num = num + 1;
	    @(posedge clk);
	    #1 wr_en = 0;
	    repeat(3) @(posedge clk); // wait for the flags
	    #1;
	end
	check_eq("full", full, 1);
	check_eq("capacity", (num >= DEPTH && num <= DEPTH + 2), 1);
	push(pattern(9999));
	for(i = 0; i < num; i = i + 1) pop("fill/drain", pattern(100 + i));
	repeat(5) @(posedge clk);
	#1 check_eq("empty after drain", empty, 1);

	// simultaneous read and write
	wr_idx = 0;
	rd_idx = 0;
	for(i = 0; i < 2000; i = i + 1) begin
	    @(posedge clk); #1;
	    // state after this edge decides what the next edge does
	    wr_en = ($urandom % 4 != 0) && !full;
	    din = pattern(5000 + wr_idx);
	    if(wr_en) wr_idx = wr_idx + 1;
	    rd_en = ($urandom % 3 != 0) && valid;
	    if(rd_en) begin
		check_eq("random", dout, pattern(5000 + rd_idx));
		rd_idx = rd_idx + 1;
	    end
	end
	@(posedge clk); #1;
	wr_en = 0;
	rd_en = 0;
	while(rd_idx < wr_idx) begin
	    pop("random drain", pattern(5000 + rd_idx));
	    rd_idx = rd_idx + 1;
	end

	// reset discards contents
	push(pattern(1));
	push(pattern(2));
	repeat(5) @(posedge clk);
	do_reset;
	repeat(5) @(posedge clk);
	#1 check_eq("empty after reset with contents", empty, 1);
	push(pattern(3));
	pop("after reset", pattern(3));

	finish_test("tb_dummy_sender_frame_fifo");
    end

endmodule // tb_dummy_sender_frame_fifo

`default_nettype wire
