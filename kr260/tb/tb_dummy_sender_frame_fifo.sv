// Testbench for dummy_sender_frame_fifo (352bit x 512 synchronous FWFT FIFO)
//  - order and contents are kept, the head word is visible before rd_en
//  - full/empty/valid flags, write while full and read while empty are ignored
//  - reset discards the contents
// The exact latency and the capacity margin of FWFT depend on XPM, so they are
// not checked strictly.
`timescale 1ns/1ps
`default_nettype none

module tb_dummy_sender_frame_fifo;
    reg clk = 0;
    always #2 clk = ~clk;

    `include "tb_common.svh"

    reg srst = 0;
    reg [351:0] din = 0;
    reg wr_en = 0, rd_en = 0;
    wire [351:0] dout;
    wire full, empty, valid, wr_rst_busy, rd_rst_busy;

    dummy_sender_frame_fifo dut
      (
       .clk(clk), .srst(srst), .din(din), .wr_en(wr_en), .rd_en(rd_en), .dout(dout),
       .full(full), .empty(empty), .valid(valid),
       .wr_rst_busy(wr_rst_busy), .rd_rst_busy(rd_rst_busy)
       );

    integer wr_num, rd_num, capacity, i;
    reg writer_done;

    function [351:0] pattern(input integer n);
	pattern = {n, ~n, 224'h0123456789ABCDEF_FEDCBA9876543210_0F1E2D3C4B5A6978_87654321, n ^ 32'h5A5A5A5A, n};
    endfunction

    task do_reset;
	begin
	    @(negedge clk) srst = 1;
	    repeat(5) @(negedge clk);
	    srst = 0;
	    @(negedge clk);
	    while(wr_rst_busy !== 1'b0 || rd_rst_busy !== 1'b0) @(negedge clk);
	    repeat(5) @(negedge clk);
	    `CHECK_EQ(empty, 1'b1, "empty after reset")
	    `CHECK_EQ(valid, 1'b0, "not valid after reset")
	    `CHECK_EQ(full, 1'b0, "not full after reset")
	end
    endtask

    // All signals are driven and observed at negedge
    task push(input integer n);
	begin
	    din = pattern(n);
	    wr_en = 1;
	    @(negedge clk);
	    wr_en = 0;
	end
    endtask

    task pop(input integer n);
	begin
	    while(valid !== 1'b1) @(negedge clk);
	    `CHECK_EQ(empty, 1'b0, "not empty while valid")
	    `CHECK_EQ(dout, pattern(n), "read data")
	    rd_en = 1;
	    @(negedge clk);
	    rd_en = 0;
	end
    endtask

    initial begin
	do_reset;

	// Single word: first word fall through
	push(1);
	i = 0;
	while(valid !== 1'b1 && i < 20) begin @(negedge clk); i = i + 1; end
	`CHECK_EQ(valid, 1'b1, "first word falls through")
	repeat(5) begin
	    `CHECK_EQ(dout, pattern(1), "head word is kept until rd_en")
	    @(negedge clk);
	end
	pop(1);
	repeat(5) @(negedge clk);
	`CHECK_EQ(empty, 1'b1, "empty after the last word")
	`CHECK_EQ(valid, 1'b0, "not valid after the last word")

	// Read while empty is ignored
	rd_en = 1;
	repeat(3) @(negedge clk);
	rd_en = 0;
	push(2);
	push(3);
	pop(2);
	pop(3);

	// Fill up. Words written while full must be discarded.
	repeat(5) @(negedge clk);
	capacity = 0;
	while(full !== 1'b1 && capacity < 600) begin
	    push(1000 + capacity);
	    capacity = capacity + 1;
	end
	$display("full after %0d words", capacity);
	`CHECK(capacity >= 512 && capacity <= 514, "capacity")
	repeat(3) push(32'hDEADBEEF);
	for(i = 0; i < capacity; i = i + 1) pop(1000 + i);
	repeat(5) @(negedge clk);
	`CHECK_EQ(empty, 1'b1, "words written while full are discarded")
	`CHECK_EQ(full, 1'b0, "not full after reading out")

	// Concurrent random write/read (wraps around the memory several times)
	writer_done = 0;
	fork
	    begin
		wr_num = 0;
		while(wr_num < 3000) begin
		    if(full === 1'b0 && ($random & 3) != 0) begin
			push(5000 + wr_num);
			wr_num = wr_num + 1;
		    end else begin
			@(negedge clk);
		    end
		end
		writer_done = 1;
	    end
	    begin
		for(rd_num = 0; rd_num < 3000; rd_num = rd_num + 1) begin
		    while(($random & 3) == 0) @(negedge clk);
		    pop(5000 + rd_num);
		end
	    end
	join
	repeat(5) @(negedge clk);
	`CHECK_EQ(empty, 1'b1, "empty after random access")

	// Reset discards the contents
	for(i = 0; i < 10; i = i + 1) push(i);
	do_reset;
	push(77);
	pop(77);
	repeat(5) @(negedge clk);
	`CHECK_EQ(empty, 1'b1, "old words are discarded by reset")

	tb_finish;
    end

    initial tb_watchdog(200000);

endmodule // tb_dummy_sender_frame_fifo

`default_nettype wire
