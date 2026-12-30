`default_nettype none

// Data memory of mff_sender: 64bit x 4096 words
//
// Port A: read/write a word by the host. The read latency is 2.
// Port B: read 2 successive words from any address in every cycle, to send 128bit/cycle
//         without gaps. The read latency is 2.
//
// Even and odd addresses are stored in separate banks.
module mff_sender_storage
  (
   input wire clk,

   input wire wea,
   input wire [11:0] addra,
   input wire [63:0] dina,
   output wire [63:0] douta,

   input wire [11:0] addrb,
   output wire [127:0] doutb // {word at addrb, word at addrb + 1}, the address is wrapped around
   );

    wire [63:0] douta_even, douta_odd;
    wire [63:0] doutb_even, doutb_odd;

    // addrb is even: addrb is in the even bank, and addrb + 1 is in the odd bank
    // addrb is odd : addrb is in the odd bank, and addrb + 1 is in the even bank
    wire [11:0] addrb_next = addrb + 12'd1;

    // to select the bank of the output
    reg [1:0] addra_odd_d;
    reg [1:0] addrb_odd_d;

    always @(posedge clk) begin
	addra_odd_d <= {addra_odd_d[0], addra[0]};
	addrb_odd_d <= {addrb_odd_d[0], addrb[0]};
    end

    assign douta = addra_odd_d[1] ? douta_odd : douta_even;
    assign doutb = addrb_odd_d[1] ? {doutb_odd, doutb_even} : {doutb_even, doutb_odd};

    dummy_sender_storage bank_even_i
      (
       .clka(clk),
       .ena(1'b1),
       .wea(wea & ~addra[0]),
       .addra(addra[11:1]),
       .dina(dina),
       .douta(douta_even),
       .clkb(clk),
       .enb(1'b1),
       .web(1'b0),
       .addrb(addrb_next[11:1]),
       .dinb(64'd0),
       .doutb(doutb_even)
       );

    dummy_sender_storage bank_odd_i
      (
       .clka(clk),
       .ena(1'b1),
       .wea(wea & addra[0]),
       .addra(addra[11:1]),
       .dina(dina),
       .douta(douta_odd),
       .clkb(clk),
       .enb(1'b1),
       .web(1'b0),
       .addrb(addrb[11:1]),
       .dinb(64'd0),
       .doutb(doutb_odd)
       );

endmodule // mff_sender_storage

`default_nettype wire
