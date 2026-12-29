`timescale 1ns/1ps
`default_nettype none

// Memory map of config_memory (32bit words), for each port n = 0..7:
//   6n+0: IP address, 6n+1: netmask, 6n+2: default gateway, 6n+3: target IP address,
//   6n+4: MAC address[47:16], 6n+5: {MAC address[15:0], 16'h0}
//   48  : VERSION
// A zero word means "not configured", then the current value is kept.
module tb_config_memory_wrapper;
`include "tb_util.svh"

    logic reset = 1;

    wire [31:0] myipaddr [0:7];
    wire [31:0] mynetmask [0:7];
    wire [31:0] mydefaultgateway [0:7];
    wire [31:0] mytargetipaddr [0:7];
    wire [47:0] mymacaddr [0:7];

    config_memory_wrapper dut
      (
       .clk(clk), .reset(reset),
       .MYIPADDR0_o(myipaddr[0]), .MYNETMASK0_o(mynetmask[0]), .MYDEFAULTGATEWAY0_o(mydefaultgateway[0]),
       .MYTARGETIPADDR0_o(mytargetipaddr[0]), .MYMACADDR0_o(mymacaddr[0]),
       .MYIPADDR1_o(myipaddr[1]), .MYNETMASK1_o(mynetmask[1]), .MYDEFAULTGATEWAY1_o(mydefaultgateway[1]),
       .MYTARGETIPADDR1_o(mytargetipaddr[1]), .MYMACADDR1_o(mymacaddr[1]),
       .MYIPADDR2_o(myipaddr[2]), .MYNETMASK2_o(mynetmask[2]), .MYDEFAULTGATEWAY2_o(mydefaultgateway[2]),
       .MYTARGETIPADDR2_o(mytargetipaddr[2]), .MYMACADDR2_o(mymacaddr[2]),
       .MYIPADDR3_o(myipaddr[3]), .MYNETMASK3_o(mynetmask[3]), .MYDEFAULTGATEWAY3_o(mydefaultgateway[3]),
       .MYTARGETIPADDR3_o(mytargetipaddr[3]), .MYMACADDR3_o(mymacaddr[3]),
       .MYIPADDR4_o(myipaddr[4]), .MYNETMASK4_o(mynetmask[4]), .MYDEFAULTGATEWAY4_o(mydefaultgateway[4]),
       .MYTARGETIPADDR4_o(mytargetipaddr[4]), .MYMACADDR4_o(mymacaddr[4]),
       .MYIPADDR5_o(myipaddr[5]), .MYNETMASK5_o(mynetmask[5]), .MYDEFAULTGATEWAY5_o(mydefaultgateway[5]),
       .MYTARGETIPADDR5_o(mytargetipaddr[5]), .MYMACADDR5_o(mymacaddr[5]),
       .MYIPADDR6_o(myipaddr[6]), .MYNETMASK6_o(mynetmask[6]), .MYDEFAULTGATEWAY6_o(mydefaultgateway[6]),
       .MYTARGETIPADDR6_o(mytargetipaddr[6]), .MYMACADDR6_o(mymacaddr[6]),
       .MYIPADDR7_o(myipaddr[7]), .MYNETMASK7_o(mynetmask[7]), .MYDEFAULTGATEWAY7_o(mydefaultgateway[7]),
       .MYTARGETIPADDR7_o(mytargetipaddr[7]), .MYMACADDR7_o(mymacaddr[7])
       );

    // expected values
    logic [31:0] exp_ip [0:7];
    logic [31:0] exp_mask [0:7];
    logic [31:0] exp_gw [0:7];
    logic [31:0] exp_target [0:7];
    logic [47:0] exp_mac [0:7];
    logic [31:0] exp_version;

    integer i;

    function automatic [31:0] word(input integer idx, input [7:0] tag);
	word = {tag, 8'h5A, idx[7:0], ~idx[7:0]};
    endfunction

    task check_all(input string name);
	integer n;
	for(n = 0; n < 8; n = n + 1) begin
	    check_eq({name, ": ipaddr"}, myipaddr[n], exp_ip[n]);
	    check_eq({name, ": netmask"}, mynetmask[n], exp_mask[n]);
	    check_eq({name, ": gateway"}, mydefaultgateway[n], exp_gw[n]);
	    check_eq({name, ": target"}, mytargetipaddr[n], exp_target[n]);
	    check_eq({name, ": macaddr"}, mymacaddr[n], exp_mac[n]);
	end
	check_eq({name, ": VERSION"}, dut.VERSION, exp_version);
    endtask

    task reload(input integer cycles);
	@(posedge clk) reset <= 1;
	repeat(5) @(posedge clk);
	reset <= 0;
	repeat(cycles) @(posedge clk);
	#1;
    endtask

    initial begin
	// 1. empty memory: default values are kept
	exp_ip[0] = 32'h0a0300f0; // 10.3.0.240
	exp_ip[1] = 32'h0a0400ff;
	exp_ip[2] = 32'h0aff00ff;
	exp_ip[3] = 32'h0afe00ff;
	exp_ip[4] = 32'h0afd00ff;
	exp_ip[5] = 32'h0afc00ff;
	exp_ip[6] = 32'h0afb00ff;
	exp_ip[7] = 32'h0afa00ff;
	for(i = 0; i < 8; i = i + 1) begin
	    exp_mask[i] = 32'hff000000;
	    exp_gw[i] = 32'h0a000001;
	    exp_target[i] = 32'h0a000001;
	    exp_mac[i] = 48'h001b1affff00 + i;
	end
	exp_version = 32'h20220929;
	reload(100);
	check_all("default");

	// 2. only some words are configured
	dut.config_memory_i.mem[0] = 32'hC0A80010;        // port 0: IP address
	dut.config_memory_i.mem[6*3+5] = 32'hBEEF0000;    // port 3: lower MAC address
	exp_ip[0] = 32'hC0A80010;
	exp_mac[3][15:0] = 16'hBEEF;
	reload(100);
	check_all("partial");

	// 3. all words are configured. words after VERSION must not have any effect
	for(i = 0; i < 1024; i = i + 1) dut.config_memory_i.mem[i] = word(i, 8'hC1);
	for(i = 0; i < 8; i = i + 1) begin
	    exp_ip[i]     = word(6*i+0, 8'hC1);
	    exp_mask[i]   = word(6*i+1, 8'hC1);
	    exp_gw[i]     = word(6*i+2, 8'hC1);
	    exp_target[i] = word(6*i+3, 8'hC1);
	    exp_mac[i]    = (word(6*i+4, 8'hC1) << 16) | (word(6*i+5, 8'hC1) >> 16);
	    exp_mac[i][47:16] = word(6*i+4, 8'hC1);
	end
	exp_version = word(48, 8'hC1);
	reload(100);
	check_all("full");
	repeat(1100) @(posedge clk); // longer than the address wrap-around
	#1;
	check_all("full, after address wrap-around");

	// 4. values are not cleared by reset
	for(i = 0; i < 1024; i = i + 1) dut.config_memory_i.mem[i] = 0;
	reload(100);
	check_all("kept after reset");

	finish_test("tb_config_memory_wrapper");
    end

endmodule // tb_config_memory_wrapper

`default_nettype wire
