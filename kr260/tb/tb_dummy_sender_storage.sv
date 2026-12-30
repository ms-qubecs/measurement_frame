`timescale 1ns/1ps
`default_nettype none

module tb_dummy_sender_storage;
`include "tb_util.svh"

    localparam DEPTH = 2048;
    localparam READ_LATENCY = 2;

    // port B runs with an unrelated clock (CLOCKING_MODE = independent_clock)
    logic clkb = 0;
    always #3.3 clkb = ~clkb;

    logic ena = 0, wea = 0, enb = 0, web = 0;
    logic [10:0] addra = 0, addrb = 0;
    logic [63:0] dina = 0, dinb = 0;
    wire [63:0] douta, doutb;

    dummy_sender_storage dut
      (
       .clka(clk), .ena(ena), .wea(wea), .addra(addra), .dina(dina), .douta(douta),
       .clkb(clkb), .enb(enb), .web(web), .addrb(addrb), .dinb(dinb), .doutb(doutb)
       );

    function automatic [63:0] pattern(input integer idx, input [7:0] tag);
	pattern = {tag, 24'h123456, ~idx[15:0], idx[15:0]};
    endfunction

    task write_a(input [10:0] addr, input [63:0] data);
	@(posedge clk);
	ena <= 1; wea <= 1; addra <= addr; dina <= data;
	@(posedge clk);
	wea <= 0;
    endtask

    task write_b(input [10:0] addr, input [63:0] data);
	@(posedge clkb);
	enb <= 1; web <= 1; addrb <= addr; dinb <= data;
	@(posedge clkb);
	web <= 0;
    endtask

    task read_a(input [10:0] addr, output [63:0] data);
	@(posedge clk);
	ena <= 1; wea <= 0; addra <= addr;
	repeat(READ_LATENCY) @(posedge clk);
	#1 data = douta;
    endtask

    task read_b(input [10:0] addr, output [63:0] data);
	@(posedge clkb);
	enb <= 1; web <= 0; addrb <= addr;
	repeat(READ_LATENCY) @(posedge clkb);
	#1 data = doutb;
    endtask

    integer i;
    logic [63:0] d;

    initial begin
	repeat(10) @(posedge clk);

	// initial contents (MEMORY_INIT_PARAM = 0)
	read_a(0, d);   check_eq("initial A[0]", d, 0);
	read_b(DEPTH-1, d); check_eq("initial B[last]", d, 0);

	// write from A, read from both
	for(i = 0; i < DEPTH; i = i + 1) write_a(i, pattern(i, 8'hA0));
	repeat(4) @(posedge clkb);
	for(i = 0; i < DEPTH; i = i + 1) begin
	    read_a(i, d); check_eq("A->A", d, pattern(i, 8'hA0));
	    read_b(i, d); check_eq("A->B", d, pattern(i, 8'hA0));
	end

	// write from B, read from A
	for(i = 0; i < DEPTH; i = i + 1) write_b(i, pattern(i, 8'hB0));
	repeat(4) @(posedge clk);
	for(i = 0; i < DEPTH; i = i + 1) begin
	    read_a(i, d); check_eq("B->A", d, pattern(i, 8'hB0));
	end

	// pipelined read: a new address in every cycle, each result after READ_LATENCY
	for(i = 0; i < 16 + READ_LATENCY; i = i + 1) begin
	    @(posedge clk);
	    addra <= i;
	    #1;
	    if(i >= READ_LATENCY) check_eq("pipelined read", douta, pattern(i - READ_LATENCY, 8'hB0));
	end

	// write_first: written data appears on the same port
	@(posedge clk);
	wea <= 1; addra <= 5; dina <= 64'hFEDC_BA98_7654_3210;
	@(posedge clk);
	wea <= 0; addra <= 6;
	@(posedge clk);
	#1 check_eq("write_first", douta, 64'hFEDC_BA98_7654_3210);

	// no write while ena = 0
	@(posedge clk);
	ena <= 0; wea <= 1; addra <= 7; dina <= 0;
	@(posedge clk);
	wea <= 0;
	read_a(7, d);
	check_eq("no write while disabled", d, pattern(7, 8'hB0));

	finish_test("tb_dummy_sender_storage");
    end

endmodule // tb_dummy_sender_storage

`default_nettype wire
