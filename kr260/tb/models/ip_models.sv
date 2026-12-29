// Models of the Vivado IP cores instantiated by the modules under test.
// Probe widths follow kr260/ipcores/*.xci.
`timescale 1ns/1ps
`default_nettype none

// 1024 x 32bit single port RAM, read latency = 2 (primitive output register enabled)
// Testbenches may write "mem" hierarchically to set the initial contents.
module config_memory
  (
   input  wire clka,
   input  wire ena,
   input  wire [0:0] wea,
   input  wire [9:0] addra,
   input  wire [31:0] dina,
   output reg  [31:0] douta
   );
    reg [31:0] mem [0:1023];
    reg [31:0] q;
    integer i;
    initial for(i = 0; i < 1024; i = i + 1) mem[i] = 0;
    always @(posedge clka) begin
	if(ena) begin
	    if(wea[0]) mem[addra] <= dina;
	    q <= wea[0] ? dina : mem[addra];
	    douta <= q;
	end
    end
endmodule // config_memory

module ila_config_memory
  (
   input wire clk,
   input wire [31:0] probe0, probe1, probe2, probe3,
   input wire [47:0] probe4,
   input wire [9:0] probe5,
   input wire [7:0] probe6,
   input wire [31:0] probe7, probe8, probe9, probe10,
   input wire [47:0] probe11,
   input wire [31:0] probe12, probe13, probe14, probe15,
   input wire [47:0] probe16,
   input wire [31:0] probe17
   );
endmodule // ila_config_memory

module ila_ctrl_upl_parser
  (
   input wire clk,
   input wire [63:0] probe0,
   input wire [130:0] probe1, probe2
   );
endmodule // ila_ctrl_upl_parser

module ila_mff_sender
  (
   input wire clk,
   input wire [0:0] probe0, probe1, probe2
   );
endmodule // ila_mff_sender

module ila_mff_sender_etherout
  (
   input wire clk,
   input wire [0:0] probe0, probe1,
   input wire [351:0] probe2,
   input wire [1:0] probe3,
   input wire [127:0] probe4,
   input wire [2:0] probe5,
   input wire [31:0] probe6
   );
endmodule // ila_mff_sender_etherout

module ila_mff_sender_wrapper
  (
   input wire clk,
   input wire [0:0] probe0, probe1, probe2,
   input wire [31:0] probe3,
   input wire [127:0] probe4,
   input wire [0:0] probe5,
   input wire [127:0] probe6,
   input wire [15:0] probe7, probe8, probe9, probe10, probe11, probe12,
   input wire [47:0] probe13
   );
endmodule // ila_mff_sender_wrapper

`default_nettype wire
