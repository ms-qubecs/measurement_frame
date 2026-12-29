// Testbench for config_memory_wrapper
//  - default values are kept when the memory is all zero
//  - values are loaded from the memory: 6 words for each of 8 ports
//    {ip, netmask, gateway, target ip, mac[47:16], {mac[15:0], 16'h0}}
//  - a zero word keeps the current value
`timescale 1ns/1ps
`default_nettype none

module tb_config_memory_wrapper;
    reg clk = 0;
    always #2 clk = ~clk;

    reg reset = 1;

    `include "tb_common.svh"

    wire [31:0] ip[0:7], netmask[0:7], gateway[0:7], target[0:7];
    wire [47:0] mac[0:7];

    config_memory_wrapper dut
      (
       .clk(clk), .reset(reset),
       .MYIPADDR0_o(ip[0]), .MYNETMASK0_o(netmask[0]), .MYDEFAULTGATEWAY0_o(gateway[0]), .MYTARGETIPADDR0_o(target[0]), .MYMACADDR0_o(mac[0]),
       .MYIPADDR1_o(ip[1]), .MYNETMASK1_o(netmask[1]), .MYDEFAULTGATEWAY1_o(gateway[1]), .MYTARGETIPADDR1_o(target[1]), .MYMACADDR1_o(mac[1]),
       .MYIPADDR2_o(ip[2]), .MYNETMASK2_o(netmask[2]), .MYDEFAULTGATEWAY2_o(gateway[2]), .MYTARGETIPADDR2_o(target[2]), .MYMACADDR2_o(mac[2]),
       .MYIPADDR3_o(ip[3]), .MYNETMASK3_o(netmask[3]), .MYDEFAULTGATEWAY3_o(gateway[3]), .MYTARGETIPADDR3_o(target[3]), .MYMACADDR3_o(mac[3]),
       .MYIPADDR4_o(ip[4]), .MYNETMASK4_o(netmask[4]), .MYDEFAULTGATEWAY4_o(gateway[4]), .MYTARGETIPADDR4_o(target[4]), .MYMACADDR4_o(mac[4]),
       .MYIPADDR5_o(ip[5]), .MYNETMASK5_o(netmask[5]), .MYDEFAULTGATEWAY5_o(gateway[5]), .MYTARGETIPADDR5_o(target[5]), .MYMACADDR5_o(mac[5]),
       .MYIPADDR6_o(ip[6]), .MYNETMASK6_o(netmask[6]), .MYDEFAULTGATEWAY6_o(gateway[6]), .MYTARGETIPADDR6_o(target[6]), .MYMACADDR6_o(mac[6]),
       .MYIPADDR7_o(ip[7]), .MYNETMASK7_o(netmask[7]), .MYDEFAULTGATEWAY7_o(gateway[7]), .MYTARGETIPADDR7_o(target[7]), .MYMACADDR7_o(mac[7])
       );

    // Expected values
    reg [31:0] exp_ip[0:7], exp_netmask[0:7], exp_gateway[0:7], exp_target[0:7];
    reg [47:0] exp_mac[0:7];

    reg [31:0] w[0:5];
    integer p, i;

    task load;
	begin
	    reset <= 1;
	    wait_clk(5);
	    reset <= 0;
	    wait_clk(60); // 51 words + latency
	end
    endtask

    task check_all(input [8*32-1:0] name);
	begin
	    $display("check: %0s", name);
	    for(p = 0; p < 8; p = p + 1) begin
		`CHECK_EQ(ip[p], exp_ip[p], "ip address")
		`CHECK_EQ(netmask[p], exp_netmask[p], "netmask")
		`CHECK_EQ(gateway[p], exp_gateway[p], "default gateway")
		`CHECK_EQ(target[p], exp_target[p], "target ip address")
		`CHECK_EQ(mac[p], exp_mac[p], "mac address")
	    end
	end
    endtask

    initial begin
	exp_ip[0] = 32'h0a0300f0; // 10.3.0.240
	exp_ip[1] = 32'h0a0400ff;
	exp_ip[2] = 32'h0aff00ff;
	exp_ip[3] = 32'h0afe00ff;
	exp_ip[4] = 32'h0afd00ff;
	exp_ip[5] = 32'h0afc00ff;
	exp_ip[6] = 32'h0afb00ff;
	exp_ip[7] = 32'h0afa00ff;
	for(p = 0; p < 8; p = p + 1) begin
	    exp_netmask[p] = 32'hff000000;
	    exp_gateway[p] = 32'h0a000001;
	    exp_target[p]  = 32'h0a000001;
	    exp_mac[p]     = 48'h001b1affff00 + p;
	end

	#1 check_all("power-on default");
	load;
	check_all("empty memory keeps default");

	// Fill all ports with distinct values
	for(p = 0; p < 8; p = p + 1) begin
	    for(i = 0; i < 6; i = i + 1) begin
		w[i] = 32'hA5000000 + (p << 16) + (i << 8) + 8'h5A;
		dut.config_memory_i.mem[p*6 + i] = w[i];
	    end
	    w[5] = {8'hC0 + p[7:0], 8'h3C, 16'hDEAD}; // lower 16 bits must be ignored
	    dut.config_memory_i.mem[p*6 + 5] = w[5];
	    exp_ip[p]      = w[0];
	    exp_netmask[p] = w[1];
	    exp_gateway[p] = w[2];
	    exp_target[p]  = w[3];
	    exp_mac[p]     = {w[4], w[5][31:16]};
	end
	dut.config_memory_i.mem[48] = 32'h20261229;
	load;
	check_all("load all ports");
	`CHECK_EQ(dut.VERSION, 32'h20261229, "version")

	// Nothing may be loaded twice while the address counter keeps running
	for(i = 0; i < 1024; i = i + 1) dut.config_memory_i.mem[i] = 32'hFFFFFFFF;
	wait_clk(2500);
	check_all("loaded only once after reset");

	// Zero words keep the current values
	for(i = 0; i < 1024; i = i + 1) dut.config_memory_i.mem[i] = 0;
	dut.config_memory_i.mem[3*6 + 0] = 32'hC0A80001;
	exp_ip[3] = 32'hC0A80001;
	dut.config_memory_i.mem[7*6 + 4] = 32'h02000000;
	exp_mac[7][47:16] = 32'h02000000;
	load;
	check_all("zero words are skipped");
	`CHECK_EQ(dut.VERSION, 32'h20261229, "version is kept")

	tb_finish;
    end

    initial tb_watchdog(100000);

endmodule // tb_config_memory_wrapper

`default_nettype wire
