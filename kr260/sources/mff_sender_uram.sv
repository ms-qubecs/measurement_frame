`default_nettype none

// A bank of the data memory of mff_sender, implemented by UltraRAM
//
// Port A: read/write. Port B: read only. The read latency of both ports is NUM_PIPE + 2.
// doutb is updated only for the reads with enb = 1.
//
// The pipeline registers are used by Vivado to divide the cascade of UltraRAM blocks.
// The contents are 0 after configuration. UltraRAM does not support other initial values.
module mff_sender_uram#(
   parameter integer ADDR_WIDTH = 17,
   parameter integer NUM_PIPE = 6 // 1 or more
   )
  (
   input wire clk,

   input wire wea,
   input wire [ADDR_WIDTH-1:0] addra,
   input wire [63:0] dina,
   output reg [63:0] douta,

   input wire enb,
   input wire [ADDR_WIDTH-1:0] addrb,
   output reg [63:0] doutb
   );

    (* ram_style = "ultra" *) reg [63:0] mem [0:(1<<ADDR_WIDTH)-1];

    reg [63:0] mem_rega, mem_regb;
    reg [63:0] pipe_a [0:NUM_PIPE-1];
    reg [63:0] pipe_b [0:NUM_PIPE-1];
    reg [NUM_PIPE:0] en_pipe_b = 0;

    integer i;

    // synthesis translate_off
    initial for(i = 0; i < (1<<ADDR_WIDTH); i = i + 1) mem[i] = 0;
    // synthesis translate_on

    always @(posedge clk) begin
	if(wea == 1) begin
	    mem[addra] <= dina;
	end else begin
	    mem_rega <= mem[addra];
	end
	pipe_a[0] <= mem_rega;
	for(i = 1; i < NUM_PIPE; i = i + 1) pipe_a[i] <= pipe_a[i-1];
	douta <= pipe_a[NUM_PIPE-1];
    end

    always @(posedge clk) begin
	en_pipe_b <= {en_pipe_b[NUM_PIPE-1:0], enb};
	if(enb == 1) mem_regb <= mem[addrb];
	if(en_pipe_b[0] == 1) pipe_b[0] <= mem_regb;
	for(i = 1; i < NUM_PIPE; i = i + 1) begin
	    if(en_pipe_b[i] == 1) pipe_b[i] <= pipe_b[i-1];
	end
	if(en_pipe_b[NUM_PIPE] == 1) doutb <= pipe_b[NUM_PIPE-1];
    end

endmodule // mff_sender_uram

`default_nettype wire
