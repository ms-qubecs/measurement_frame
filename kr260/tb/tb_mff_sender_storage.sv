`timescale 1ns/1ps
`default_nettype none

module tb_mff_sender_storage;
`include "tb_util.svh"

    localparam DEPTH = 4096;

    logic wea = 0;
    logic [11:0] addra = 0, addrb = 0;
    logic [63:0] dina = 0;
    wire [63:0] douta;
    wire [127:0] doutb;

    mff_sender_storage dut
      (
       .clk(clk), .wea(wea), .addra(addra), .dina(dina), .douta(douta),
       .addrb(addrb), .doutb(doutb)
       );

    function automatic [63:0] pattern(input integer addr);
	pattern = {16'hC0DE, ~addr[15:0], 16'h55AA, addr[15:0]};
    endfunction

    function automatic [127:0] pair(input integer addr);
	pair = {pattern(addr % DEPTH), pattern((addr + 1) % DEPTH)};
    endfunction

    integer i, k;

    initial begin
	repeat(5) @(posedge clk);

	for(i = 0; i < DEPTH; i = i + 1) begin
	    wea <= 1; addra <= i; dina <= pattern(i);
	    @(posedge clk);
	end
	wea <= 0;

	// port A: a new address in every cycle. The latency is 2
	for(i = 0; i < DEPTH + 2; i = i + 1) begin
	    addra <= i;
	    @(posedge clk);
	    if(i >= 2) check_eq("port A", douta, pattern(i - 2));
	end

	// port B: pairs from any address in every cycle, including the wrap around
	for(k = 1; k <= 3; k = k + 1) begin // step of the address
	    for(i = 0; i < DEPTH + 10; i = i + 1) begin
		addrb <= i * k;
		@(posedge clk);
		if(i >= 2) check_eq("port B", doutb, pair((i - 2) * k));
	    end
	end

	// a write changes only the word
	addra <= 101; dina <= 64'h0123_4567_89AB_CDEF; wea <= 1;
	@(posedge clk);
	wea <= 0;
	for(i = 99; i <= 102; i = i + 1) begin
	    addrb <= i;
	    repeat(4) @(posedge clk);
	    check_eq("write 1 word", doutb, {i == 101 ? 64'h0123_4567_89AB_CDEF : pattern(i),
					     i == 100 ? 64'h0123_4567_89AB_CDEF : pattern(i + 1)});
	end

	finish_test("tb_mff_sender_storage");
    end

endmodule // tb_mff_sender_storage

`default_nettype wire
