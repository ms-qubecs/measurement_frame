`default_nettype none

// Data memory of mff_sender: 64bit x 2^ADDR_WIDTH words
//
// Port A: read/write a word by the host.
// Port B: read 2 successive words from any address in every cycle, to send 128bit/cycle
//         without gaps. validb is 1 when the data of a read with enb = 1 is output.
//
// The read latency of both ports is NUM_PIPE + 4.
// Even and odd addresses are stored in separate banks.
// (+ 1 bit of the address = twice the UltraRAM blocks. ADDR_WIDTH = 18 uses 64 blocks)
module mff_sender_storage#(
   parameter integer ADDR_WIDTH = 18,
   parameter integer NUM_PIPE = 6
   )
  (
   input wire clk,
   input wire reset,

   input wire wea,
   input wire [ADDR_WIDTH-1:0] addra,
   input wire [63:0] dina,
   output reg [63:0] douta,

   input wire enb,
   input wire [ADDR_WIDTH-1:0] addrb,
   output wire validb,
   output reg [127:0] doutb // {word at addrb, word at addrb + 1}, the address is wrapped around
   );

    localparam BANK_LATENCY = NUM_PIPE + 2;

    // input registers
    reg wea_even, wea_odd;
    reg [ADDR_WIDTH-1:0] addra_r;
    reg [63:0] dina_r;
    reg enb_r;
    reg [ADDR_WIDTH-2:0] addrb_even, addrb_odd;
    reg addrb_is_odd;

    wire [63:0] douta_even, douta_odd;
    wire [63:0] doutb_even, doutb_odd;

    // to select the bank of the output
    reg [BANK_LATENCY-1:0] addra_odd_d;
    reg [BANK_LATENCY-1:0] addrb_odd_d;
    reg [BANK_LATENCY:0] validb_d;

    // addrb is even: addrb is in the even bank, and addrb + 1 is in the odd bank
    // addrb is odd : addrb is in the odd bank, and addrb + 1 is in the even bank
    wire [ADDR_WIDTH-1:0] addrb_next = addrb + 1'b1;

    always @(posedge clk) begin
	wea_even <= wea & ~addra[0];
	wea_odd  <= wea & addra[0];
	addra_r  <= addra;
	dina_r   <= dina;

	enb_r <= enb;
	addrb_even   <= addrb_next[ADDR_WIDTH-1:1];
	addrb_odd    <= addrb[ADDR_WIDTH-1:1];
	addrb_is_odd <= addrb[0];

	addra_odd_d <= {addra_odd_d[BANK_LATENCY-2:0], addra_r[0]};
	addrb_odd_d <= {addrb_odd_d[BANK_LATENCY-2:0], addrb_is_odd};

	douta <= addra_odd_d[BANK_LATENCY-1] ? douta_odd : douta_even;
	doutb <= addrb_odd_d[BANK_LATENCY-1] ? {doutb_odd, doutb_even} : {doutb_even, doutb_odd};

	if(reset == 1) begin
	    validb_d <= 0;
	    enb_r <= 0;
	end else begin
	    validb_d <= {validb_d[BANK_LATENCY-1:0], enb_r};
	end
    end

    assign validb = validb_d[BANK_LATENCY];

    mff_sender_uram#(.ADDR_WIDTH(ADDR_WIDTH-1), .NUM_PIPE(NUM_PIPE)) bank_even_i
      (
       .clk(clk),
       .wea(wea_even),
       .addra(addra_r[ADDR_WIDTH-1:1]),
       .dina(dina_r),
       .douta(douta_even),
       .enb(enb_r),
       .addrb(addrb_even),
       .doutb(doutb_even)
       );

    mff_sender_uram#(.ADDR_WIDTH(ADDR_WIDTH-1), .NUM_PIPE(NUM_PIPE)) bank_odd_i
      (
       .clk(clk),
       .wea(wea_odd),
       .addra(addra_r[ADDR_WIDTH-1:1]),
       .dina(dina_r),
       .douta(douta_odd),
       .enb(enb_r),
       .addrb(addrb_odd),
       .doutb(doutb_odd)
       );

endmodule // mff_sender_storage

`default_nettype wire
