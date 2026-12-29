// Testbench for dummy_sender_storage (128 x 64bit true dual port RAM)
//  - initial contents are zero
//  - both ports can read what the other port wrote
//  - read latency is 2 clocks and the write mode is write-first
//  - ena/enb = 0 disables write
`timescale 1ns/1ps
`default_nettype none

module tb_dummy_sender_storage;
    reg clk = 0;
    always #2 clk = ~clk;

    `include "tb_common.svh"

    reg ena = 0, enb = 0;
    reg [0:0] wea = 0, web = 0;
    reg [6:0] addra = 0, addrb = 0;
    reg [63:0] dina = 0, dinb = 0;
    wire [63:0] douta, doutb;

    dummy_sender_storage dut
      (
       .clka(clk), .ena(ena), .wea(wea), .addra(addra), .dina(dina), .douta(douta),
       .clkb(clk), .enb(enb), .web(web), .addrb(addrb), .dinb(dinb), .doutb(doutb)
       );

    integer i;

    function [63:0] pattern(input integer seed, input integer addr);
	pattern = {seed[15:0], addr[15:0], ~seed[15:0], ~addr[15:0]};
    endfunction

    task write_a(input [6:0] addr, input [63:0] data);
	begin
	    addra <= addr; dina <= data; wea <= 1;
	    @(posedge clk);
	    wea <= 0;
	end
    endtask

    task write_b(input [6:0] addr, input [63:0] data);
	begin
	    addrb <= addr; dinb <= data; web <= 1;
	    @(posedge clk);
	    web <= 0;
	end
    endtask

    // The address is sampled at the first edge and the data comes out after the second.
    task read_a(input [6:0] addr, input [63:0] expected);
	begin
	    addra <= addr;
	    @(posedge clk);
	    @(posedge clk);
	    #1 `CHECK_EQ(douta, expected, "port A read")
	end
    endtask

    task read_b(input [6:0] addr, input [63:0] expected);
	begin
	    addrb <= addr;
	    @(posedge clk);
	    @(posedge clk);
	    #1 `CHECK_EQ(doutb, expected, "port B read")
	end
    endtask

    initial begin
	wait_clk(10);
	ena <= 1; enb <= 1;
	wait_clk(5);

	for(i = 0; i < 128; i = i + 1) begin
	    read_a(i, 64'd0);
	    read_b(i, 64'd0);
	end

	// A -> A, B
	@(posedge clk);
	for(i = 0; i < 128; i = i + 1) write_a(i, pattern(16'h1234, i));
	wait_clk(2);
	for(i = 0; i < 128; i = i + 1) begin
	    read_a(i, pattern(16'h1234, i));
	    read_b(i, pattern(16'h1234, i));
	end

	// B -> A, B
	@(posedge clk);
	for(i = 0; i < 128; i = i + 1) write_b(i, pattern(16'h0F5A, i));
	wait_clk(2);
	for(i = 0; i < 128; i = i + 1) begin
	    read_a(i, pattern(16'h0F5A, i));
	    read_b(i, pattern(16'h0F5A, i));
	end

	// Latency: a new word every clock, two clocks behind the address
	@(posedge clk);
	for(i = 0; i < 130; i = i + 1) begin
	    addrb <= i;
	    @(posedge clk);
	    #1;
	    if(i >= 1 && i <= 128)
	      `CHECK_EQ(doutb, pattern(16'h0F5A, i - 1), "port B pipelined read")
	end

	// Write-first: the written data appears on the same port with the read latency
	@(posedge clk);
	write_a(7'd5, 64'hCAFE_F00D_0123_4567);
	@(posedge clk);
	#1 `CHECK_EQ(douta, 64'hCAFE_F00D_0123_4567, "port A write-first")
	@(posedge clk);
	write_b(7'd6, 64'h89AB_CDEF_5555_AAAA);
	@(posedge clk);
	#1 `CHECK_EQ(doutb, 64'h89AB_CDEF_5555_AAAA, "port B write-first")

	// Write is ignored while the port is disabled
	@(posedge clk);
	ena <= 0; enb <= 0;
	write_a(7'd10, 64'hFFFF_FFFF_FFFF_FFFF);
	write_b(7'd11, 64'hFFFF_FFFF_FFFF_FFFF);
	ena <= 1; enb <= 1;
	wait_clk(3);
	read_a(7'd10, pattern(16'h0F5A, 10));
	read_b(7'd11, pattern(16'h0F5A, 11));

	tb_finish;
    end

    initial tb_watchdog(100000);

endmodule // tb_dummy_sender_storage

`default_nettype wire
