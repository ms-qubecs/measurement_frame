`timescale 1ns/1ps
`default_nettype none

module tb_mff_sender_storage;
`include "tb_util.svh"

    localparam ADDR_WIDTH = 18;
    localparam DEPTH = 1 << ADDR_WIDTH;
    localparam LATENCY = 10; // NUM_PIPE + 4

    logic reset = 0;
    logic wea = 0, enb = 0;
    logic [ADDR_WIDTH-1:0] addra = 0, addrb = 0;
    logic [63:0] dina = 0;
    wire [63:0] douta;
    wire [127:0] doutb;
    wire validb;

    mff_sender_storage dut
      (
       .clk(clk), .reset(reset), .wea(wea), .addra(addra), .dina(dina), .douta(douta),
       .enb(enb), .addrb(addrb), .validb(validb), .doutb(doutb)
       );

    function automatic [63:0] pattern(input integer addr);
	pattern = {~addr[31:0], addr[31:0]};
    endfunction

    function automatic [127:0] pair(input integer addr);
	pair = {pattern(addr % DEPTH), pattern((addr + 1) % DEPTH)};
    endfunction

    integer i, k, n, num_valid;
    integer queue [0:63];

    initial begin
	reset <= 1;
	repeat(20) @(posedge clk);
	reset <= 0;
	#1 check_eq("validb after reset", validb, 0);

	for(i = 0; i < DEPTH; i = i + 1) begin
	    wea <= 1; addra <= i; dina <= pattern(i);
	    @(posedge clk);
	end
	wea <= 0;

	// port A: a new address in every cycle.
	for(i = 0; i < DEPTH + LATENCY; i = i + 1) begin
	    addra <= i;
	    @(posedge clk);
	    if(i >= LATENCY) check_eq("port A", douta, pattern(i - LATENCY));
	end

	// port B: pairs from any address in every cycle, including the wrap around
	enb <= 1;
	for(k = 1; k <= 3; k = k + 1) begin // step of the address
	    for(i = 0; i < DEPTH + 10 + LATENCY; i = i + 1) begin
		addrb <= i * k;
		@(posedge clk);
		if(i >= LATENCY) begin
		    check_eq("port B", doutb, pair((i - LATENCY) * k));
		    check_eq("port B: valid", validb, 1);
		end
	    end
	end
	enb <= 0;
	repeat(20) @(posedge clk);

	// reads at random cycles: validb is asserted LATENCY cycles after enb
	num_valid = 0;
	for(i = 0; i < 2000; i = i + 1) begin
	    n = $urandom_range(DEPTH - 1);
	    enb <= $urandom_range(1);
	    addrb <= n;
	    @(posedge clk);
	    #1;
	    queue[i % 64] = enb ? n : -1;
	    if(i >= LATENCY - 1) begin
		n = queue[(i - LATENCY + 1) % 64];
		check_eq("random: valid", validb, n >= 0);
		if(n >= 0) begin
		    check_eq("random: data", doutb, pair(n));
		    num_valid = num_valid + 1;
		end
	    end
	end
	check_eq("random: some reads", num_valid > 500, 1);

	// reset discards the reads
	enb <= 1;
	repeat(5) @(posedge clk);
	enb <= 0;
	reset <= 1;
	@(posedge clk);
	reset <= 0;
	for(i = 0; i < 20; i = i + 1) begin
	    @(posedge clk);
	    #1 check_eq("discarded by reset", validb, 0);
	end

	// a write changes only the word
	addra <= 101; dina <= 64'h0123_4567_89AB_CDEF; wea <= 1;
	@(posedge clk);
	wea <= 0;
	enb <= 1;
	for(i = 99; i <= 102; i = i + 1) begin
	    addrb <= i;
	    repeat(LATENCY + 2) @(posedge clk);
	    check_eq("write 1 word", doutb, {i == 101 ? 64'h0123_4567_89AB_CDEF : pattern(i),
					     i == 100 ? 64'h0123_4567_89AB_CDEF : pattern(i + 1)});
	end

	finish_test("tb_mff_sender_storage");
    end

endmodule // tb_mff_sender_storage

`default_nettype wire
