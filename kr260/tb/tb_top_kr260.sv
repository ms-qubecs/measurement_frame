// Testbench for top_kr260 (top_kr260_mff_sender.vhd)
// IP cores are replaced by models/top_ip_stubs.sv and all other modules are the real RTL.
//  - reset sequence and network settings (default values and override by VIO)
//  - control packets on UDP port 0 -> MFF frames on the raw Ethernet port
//  - transmitted frames are returned to the snoop port and decoded by mff_receiver
//  - echo on UDP port 1
// USER_LED is not checked because the heartbeat counters have no initial value in RTL
// and stay undefined in simulation.
`timescale 1ns/1ps
`default_nettype none

module tb_top_kr260;
    wire clk; // 250MHz, driven by the clk_wiz_0 stub

    `include "tb_common.svh"

    wire [63:0] tick_counter; // driven by the ila_ether_snoop stub

    `include "upl_bfm.svh"    // connected to UDP port 0 by the stub
    `include "ether_sink.svh" // connected to the raw Ethernet port by the stub

    // Signals referred by the stubs
    reg stub_locked = 0;
    reg [15:0] vio_wait_const = 16'h0020;         // initial values of vio_0.xci
    reg [15:0] vio_measure_wait_const = 16'h00fa;
    reg vio_override_en = 0;
    reg [31:0] vio_ip = 32'hC0A80102, vio_netmask = 32'hFFFFFF00;
    reg [31:0] vio_gateway = 32'hC0A80101, vio_target = 32'hC0A80103;
    reg [47:0] vio_mac = 48'h02AABBCCDDEE;

    reg [127:0] udp1_rx_data = 0;
    reg udp1_rx_req = 0, udp1_rx_en = 0, udp1_tx_ack = 0;
    wire udp1_rx_ack, udp1_tx_req, udp1_tx_en;
    wire [127:0] udp1_tx_data;

    wire core_reset_n;
    wire [31:0] core_ip, core_netmask, core_gateway, core_target;
    wire [47:0] core_mac;
    wire [15:0] core_port0, core_port1;

    wire mff_valid;
    wire [543:0] mff_fields;

    // Loop the transmitted frames back to the snoop port
    reg [127:0] snoop_data = 0;
    reg snoop_req = 0, snoop_en = 0;
    always @(posedge clk) begin
	snoop_data <= ether_out_data;
	snoop_req <= ether_out_req;
	snoop_en <= ether_out_en;
    end

    reg sysclk = 0, refclk = 0;
    always #20 sysclk = ~sysclk;      // 25MHz
    always #3.2 refclk = ~refclk;     // 156.25MHz
    wire txp, txn, tx_disable;
    wire [1:0] led;
    wire [7:0] pmod;

    top_kr260 dut
      (
       .gt_rxp_in(1'b0), .gt_rxn_in(1'b1), .gt_txp_out(txp), .gt_txn_out(txn),
       .SFP0_TX_DISABLE_B(tx_disable),
       .gt_refclk_p(refclk), .gt_refclk_n(~refclk), .SYSCLK(sysclk),
       .USER_LED(led), .pmod_a(pmod)
       );

    localparam [47:0] DEST_MAC = 48'h02_00_00_00_00_01;
    localparam [47:0] SRC_MAC = 48'hFC_E4_98_10_00_01;

    function [63:0] pattern(input integer addr);
	pattern = 64'h8000000000000001 | (64'hFF00 << addr);
    endfunction

    // Frames decoded by mff_receiver
    integer mff_num = 0;
    reg [543:0] mff_captured [0:63];
    always @(posedge clk) begin
	if(mff_valid === 1'b1) begin
	    mff_captured[mff_num] <= mff_fields;
	    mff_num <= mff_num + 1;
	end
    end

    integer i, f;
    reg [127:0] w3;

    initial begin
	#100;
	`CHECK_EQ(core_reset_n, 1'b0, "reset while the clock is not locked")
	`CHECK_EQ(tx_disable, 1'b1, "SFP0_TX_DISABLE_B")
	`CHECK_EQ(pmod, 8'd0, "pmod_a")
	stub_locked = 1;
	// resetgen keeps reset for 3700*1000 clocks (14.8ms).
	// Most of the period is skipped by advancing the counter, unless +full_reset is given.
	i = 0;
	if(!$test$plusargs("full_reset")) begin
	    repeat(1000) @(negedge clk);
	    `CHECK_EQ(core_reset_n, 1'b0, "reset is kept")
	    `CHECK(dut.resetgen_i.reset_cnt >= 990 && dut.resetgen_i.reset_cnt <= 1010, "reset counter is running")
	    dut.resetgen_i.reset_cnt = dut.resetgen_i.reset_cnt + 3698*1000;
	    i = 1000 + 3698*1000;
	end
	while(core_reset_n !== 1'b1) begin
	    @(posedge clk);
	    i = i + 1;
	end
	$display("reset is released after %0d clocks", i);
	`CHECK(i >= 3700*1000 && i <= 3700*1000 + 10, "length of reset")
	wait_clk(100);

	// Network settings
	`CHECK_EQ(core_ip, 32'h0a0300f0, "IP address (10.3.0.240)")
	`CHECK_EQ(core_mac, 48'h001b1affff00, "MAC address")
	`CHECK_EQ(core_netmask, 32'hff000000, "netmask")
	`CHECK_EQ(core_gateway, 32'h0a000001, "default gateway")
	`CHECK_EQ(core_target, 32'h0a000001, "target IP address")
	`CHECK_EQ(core_port0, 16'd16384, "UDP port 0")
	`CHECK_EQ(core_port1, 16'd16385, "UDP port 1")
	vio_override_en = 1;
	wait_clk(3);
	`CHECK_EQ(core_ip, vio_ip, "IP address (VIO)")
	`CHECK_EQ(core_mac, vio_mac, "MAC address (VIO)")
	`CHECK_EQ(core_netmask, vio_netmask, "netmask (VIO)")
	`CHECK_EQ(core_gateway, vio_gateway, "default gateway (VIO)")
	`CHECK_EQ(core_target, vio_target, "target IP address (VIO)")
	vio_override_en = 0;
	wait_clk(3);
	`CHECK_EQ(core_ip, 32'h0a0300f0, "IP address (VIO is disabled)")

	// Control packets -> MFF frames
	upl_set_mac(DEST_MAC);
	upl_set_config(16'h0007, 16'd64, 16'd8, 16'd0, 16'd1, 16'd0);
	for(i = 0; i < 8; i = i + 1) upl_mem_write(i, {pattern(i), 64'd0});
	upl_simple(24'hE10004, 24'hE10014);
	ether_wait_frames(8);
	wait_clk(1000);
	`CHECK_EQ(ether_frames, 8, "number of frames")
	`CHECK_EQ(mff_num, 8, "number of frames decoded by mff_receiver")
	for(f = 0; f < 8; f = f + 1) begin
	    ether_check_mff(f, DEST_MAC, SRC_MAC, 16'h3434, 16'h0002, f, 32'd7, 32'd64, 32'd1, pattern(f));
	    w3 = ether_get(f, 3);
	    `CHECK_EQ(mff_captured[f], ({DEST_MAC, SRC_MAC, 16'h3434, 16'h0002, 32'd0, f,
					 32'd7, 32'd64, 32'd1, pattern(f), w3[111:48], 128'd0}), "mff_receiver")
	end
	// VIO probe_out1 is used as sender_measure_wait_const (0x00fa = 250)
	i = ether_req_tick[2] - ether_req_tick[1];
	`CHECK(i >= 250 && i <= 260, "interval of frames")
	vio_measure_wait_const = 16'd400;
	upl_simple(24'hE10004, 24'hE10014);
	ether_wait_frames(16);
	wait_clk(10);
	`CHECK_EQ(ether_req_tick[10] - ether_req_tick[9], 64'd0 + i + 150, "interval of frames (VIO)")

	// VIO probe_out0 is used as wait_const
	vio_measure_wait_const = 16'd0;
	vio_wait_const = 16'd500;
	upl_simple(24'hE10004, 24'hE10014);
	ether_wait_frames(24);
	wait_clk(10);
	i = ether_req_tick[20] - ether_get_tick(19, 4);
	`CHECK(i >= 500 && i <= 505, "wait_const (VIO)")

	// Echo on UDP port 1
	for(i = 0; i < 8; i = i + 1) begin
	    udp1_rx_data = {4{32'h600D0000 + i}};
	    {udp1_rx_req, udp1_rx_en, udp1_tx_ack} = i[2:0];
	    #1;
	    `CHECK_EQ(udp1_tx_data, udp1_rx_data, "UDP port 1: data")
	    `CHECK_EQ(({udp1_tx_req, udp1_tx_en, udp1_rx_ack}), i[2:0], "UDP port 1: Request/Enable/Ack")
	    @(posedge clk);
	end

	tb_finish;
    end

    initial tb_watchdog($test$plusargs("full_reset") ? 5000000 : 100000);

endmodule // tb_top_kr260

`default_nettype wire
