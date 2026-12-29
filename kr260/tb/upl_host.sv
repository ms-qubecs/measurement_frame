`default_nettype none

// Testbench helper: host side of ctrl_upl_parser. Emulates the UDP receive/send
// interface (UPL) of e7UDPIP. Call command() hierarchically.
module upl_host
  (
   input wire clk,

   output logic UPLIn_Request,
   output logic UPLIn_Enable,
   output logic [127:0] UPLIn_Data,
   input  wire UPLIn_Ack,

   input  wire UPLOut_Request,
   input  wire UPLOut_Enable,
   input  wire [127:0] UPLOut_Data,
   output logic UPLOut_Ack
   );

    integer cycle = 0;
    always @(posedge clk) cycle <= cycle + 1;

    integer reply_ack_delay = 3; // negative: UPLOut_Ack is always asserted

    logic [127:0] reply [0:15];
    integer reply_cycle [0:15]; // when each beat is observed
    integer reply_beats = 0;
    integer num_replies = 0;

    integer delay = 0;
    logic en_d = 0;

    initial begin
	UPLIn_Request = 0;
	UPLIn_Enable = 0;
	UPLIn_Data = 0;
	UPLOut_Ack = 0;
    end

    always @(posedge clk) begin
	en_d <= UPLOut_Enable;
	if(reply_ack_delay < 0) begin
	    UPLOut_Ack <= 1;
	end else if(UPLOut_Request === 1 && UPLOut_Ack == 0) begin
	    if(delay >= reply_ack_delay) begin
		UPLOut_Ack <= 1;
		delay <= 0;
	    end else begin
		delay <= delay + 1;
	    end
	end else begin
	    UPLOut_Ack <= 0;
	end

	if(UPLOut_Enable === 1) begin
	    reply[reply_beats] <= UPLOut_Data;
	    reply_cycle[reply_beats] <= cycle;
	    reply_beats <= reply_beats + 1;
	end else if(en_d === 1) begin
	    num_replies <= num_replies + 1;
	end
    end

    // UDP header as seen by the FPGA
    localparam [31:0] FPGA_IP = 32'h0a0300f0;
    localparam [31:0] HOST_IP = 32'h0a000001;
    localparam [15:0] FPGA_PORT = 16'h4000;
    localparam [15:0] HOST_PORT = 16'hC35A;
    // header of replies: the payload is always 32 bytes
    localparam [127:0] REPLY_HEADER = {FPGA_IP, HOST_IP, FPGA_PORT, HOST_PORT, 32'd32};

    // Send {UDP header, data0, data1}. data1 is omitted if beats = 2.
    task send(input [127:0] data0, input [127:0] data1, input integer beats);
	@(posedge clk);
	UPLIn_Request <= 1;
	@(posedge clk);
	while(UPLIn_Ack !== 1) @(posedge clk);
	UPLIn_Request <= 0;
	UPLIn_Enable <= 1;
	UPLIn_Data <= {FPGA_IP, HOST_IP, FPGA_PORT, HOST_PORT, 32'((beats-1)*16)};
	@(posedge clk);
	UPLIn_Data <= data0;
	@(posedge clk);
	if(beats > 2) begin
	    UPLIn_Data <= data1;
	    @(posedge clk);
	end
	UPLIn_Enable <= 0;
	UPLIn_Data <= {4{32'hDEADBEEF}};
    endtask

    // Send a command and wait for its reply. ok = 0 if there is no reply.
    task command(input [127:0] data0, input [127:0] data1, output logic ok);
	integer n, i, num_replies_prev;
	num_replies_prev = num_replies;
	reply_beats = 0;
	for(i = 0; i < 16; i = i + 1) reply[i] = 'x; // do not leave the previous reply
	send(data0, data1, 3);
	n = 0;
	while(num_replies == num_replies_prev && n < 1000) begin
	    @(posedge clk); #1;
	    n = n + 1;
	end
	ok = num_replies != num_replies_prev;
    endtask

endmodule // upl_host

`default_nettype wire
