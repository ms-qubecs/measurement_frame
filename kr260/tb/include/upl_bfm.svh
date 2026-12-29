// Bus functional model of the UDP side (UPL interface) of the UDP/IP core.
// A packet is one header word {fpga_ip, host_ip, fpga_port, host_port, length}
// followed by the 32-byte payload in two words.
// Requires tb_common.svh.

reg          upl_in_req = 0;
reg          upl_in_en = 0;
reg  [127:0] upl_in_data = 0;
wire         upl_in_ack;
wire         upl_out_req;
wire         upl_out_en;
wire [127:0] upl_out_data;
reg          upl_out_ack = 0;

localparam [127:0] UPL_HEADER = {32'h0a0300f0, 32'h0a030001, 16'h4000, 16'h8765, 32'd32};

reg [127:0] upl_resp0, upl_resp1; // payload of the last response
integer upl_cycle = 0;            // free running cycle counter
integer upl_resp0_cycle;          // when upl_resp0 was observed
always @(posedge clk) upl_cycle <= upl_cycle + 1;

task upl_send(input [127:0] word0, input [127:0] word1);
    begin
	upl_in_req <= 1;
	@(posedge clk);
	while(upl_in_ack !== 1'b1) @(posedge clk);
	upl_in_req <= 0;
	upl_in_en <= 1;
	upl_in_data <= UPL_HEADER;
	@(posedge clk);
	upl_in_data <= word0;
	@(posedge clk);
	upl_in_data <= word1;
	@(posedge clk);
	upl_in_en <= 0;
	upl_in_data <= 0;
    end
endtask

task upl_recv(input integer ack_delay);
    begin
	@(posedge clk);
	while(upl_out_req !== 1'b1) @(posedge clk);
	repeat(ack_delay) begin
	    @(posedge clk);
	    `CHECK(upl_out_req === 1'b1 && upl_out_en === 1'b0, "response waits for Ack")
	end
	upl_out_ack <= 1;
	@(posedge clk);
	upl_out_ack <= 0;
	@(posedge clk);
	`CHECK_EQ(upl_out_req, 1'b0, "response Request is released after Ack")
	`CHECK_EQ(upl_out_en, 1'b1, "response header Enable")
	`CHECK_EQ(upl_out_data, UPL_HEADER, "response header")
	@(posedge clk);
	`CHECK_EQ(upl_out_en, 1'b1, "response word0 Enable")
	upl_resp0 = upl_out_data;
	upl_resp0_cycle = upl_cycle;
	@(posedge clk);
	`CHECK_EQ(upl_out_en, 1'b1, "response word1 Enable")
	upl_resp1 = upl_out_data;
	@(posedge clk);
	`CHECK_EQ(upl_out_en, 1'b0, "response length is 3 words")
    end
endtask

task upl_command(input [127:0] word0, input [127:0] word1);
    begin
	upl_send(word0, word1);
	upl_recv(3);
    end
endtask

// Command without arguments; checks the response as well
task upl_simple(input [23:0] cmd, input [23:0] resp);
    begin
	upl_command({cmd, 104'd0}, 128'd0);
	`CHECK_EQ(upl_resp0, {resp, 104'd0}, "response command")
	`CHECK_EQ(upl_resp1, 128'd0, "response data")
    end
endtask

task upl_mem_write(input [31:0] addr, input [127:0] data);
    begin
	upl_command({24'hE10001, 8'd0, addr, 32'd1, 32'd0}, data);
	`CHECK_EQ(upl_resp0, {24'hE10011, 8'd0, addr, 32'd1, 32'd0}, "memory write response")
	`CHECK_EQ(upl_resp1, data, "memory write response data")
    end
endtask

task upl_set_config(input [15:0] device_id, input [15:0] num_qubits,
		    input [15:0] round_num, input [15:0] qubit_id,
		    input [15:0] num_info, input [15:0] round_unit);
    reg [127:0] data;
    begin
	data = {device_id, num_qubits, round_num, qubit_id, num_info, round_unit, 32'd0};
	upl_command({24'hE10002, 104'd0}, data);
	`CHECK_EQ(upl_resp0, {24'hE10012, 104'd0}, "set config response")
	`CHECK_EQ(upl_resp1, data, "set config response data")
    end
endtask

task upl_set_mac(input [47:0] mac);
    begin
	upl_command({24'hE10003, 104'd0}, {mac, 80'd0});
	`CHECK_EQ(upl_resp0, {24'hE10013, 104'd0}, "set MAC response")
	`CHECK_EQ(upl_resp1, {mac, 80'd0}, "set MAC response data")
    end
endtask
