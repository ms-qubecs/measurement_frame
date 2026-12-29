// Stubs of the IP cores instantiated directly by top_kr260.
// They exchange values with the testbench through signals of tb_top_kr260.
`timescale 1ns/1ps
`default_nettype none

module clk_wiz_0
  (
   output reg clk_out1, // 250MHz
   output reg clk_out2, // 100MHz
   output reg clk_out3, // 125MHz
   input wire reset,
   output wire locked,
   input wire clk_in1
   );
    initial begin clk_out1 = 0; forever #2 clk_out1 = ~clk_out1; end
    initial begin clk_out2 = 0; forever #5 clk_out2 = ~clk_out2; end
    initial begin clk_out3 = 0; forever #4 clk_out3 = ~clk_out3; end
    assign locked = tb_top_kr260.stub_locked;
    assign tb_top_kr260.clk = clk_out1;
endmodule // clk_wiz_0

// The PCS/PMA is outside the scope of the testbench. Only clocks are supplied.
module xxv_ethernet_0
  (
   output wire [0:0] gt_txp_out, gt_txn_out,
   input  wire [0:0] gt_rxp_in, gt_rxn_in,
   input  wire rx_core_clk_0,
   input  wire [2:0] txoutclksel_in_0, rxoutclksel_in_0,
   input  wire gtwiz_reset_tx_datapath_0, gtwiz_reset_rx_datapath_0,
   output wire rxrecclkout_0,
   input  wire sys_reset, dclk,
   output wire tx_mii_clk_0, rx_clk_out_0,
   input  wire gt_refclk_p, gt_refclk_n,
   output wire gt_refclk_out, gtpowergood_out_0,
   input  wire rx_reset_0,
   output wire user_rx_reset_0,
   output wire [63:0] rx_mii_d_0,
   output wire [7:0] rx_mii_c_0,
   input  wire ctl_rx_test_pattern_0, ctl_rx_data_pattern_select_0,
   input  wire ctl_rx_test_pattern_enable_0, ctl_rx_prbs31_test_pattern_enable_0,
   output wire stat_rx_framing_err_0, stat_rx_framing_err_valid_0,
   output wire stat_rx_local_fault_0, stat_rx_block_lock_0,
   output wire stat_rx_valid_ctrl_code_0, stat_rx_status_0, stat_rx_hi_ber_0,
   output wire stat_rx_bad_code_0, stat_rx_bad_code_valid_0,
   output wire [7:0] stat_rx_error_0,
   output wire stat_rx_error_valid_0, stat_rx_fifo_error_0,
   input  wire tx_reset_0,
   output wire user_tx_reset_0,
   input  wire [63:0] tx_mii_d_0,
   input  wire [7:0] tx_mii_c_0,
   output wire stat_tx_local_fault_0,
   input  wire ctl_tx_test_pattern_0, ctl_tx_test_pattern_enable_0,
   input  wire ctl_tx_test_pattern_select_0, ctl_tx_data_pattern_select_0,
   input  wire [57:0] ctl_tx_test_pattern_seed_a_0, ctl_tx_test_pattern_seed_b_0,
   input  wire ctl_tx_prbs31_test_pattern_enable_0,
   input  wire [2:0] gt_loopback_in_0,
   input  wire ctl_rx_wdt_disable_0, qpllreset_in_0
   );
    assign gt_txp_out = 1'b0;
    assign gt_txn_out = 1'b1;
    assign tx_mii_clk_0 = gt_refclk_p;
    assign rx_clk_out_0 = gt_refclk_p;
    assign gt_refclk_out = gt_refclk_p;
    assign gtpowergood_out_0 = 1'b1;
    assign rx_mii_d_0 = 64'h0707070707070707; // XGMII idle
    assign rx_mii_c_0 = 8'hff;
    assign stat_rx_status_0 = 1'b1;
    assign stat_rx_block_lock_0 = 1'b1;
endmodule // xxv_ethernet_0

// UDP/IP core: the user side interfaces are connected to the testbench.
module e7udpip10G_independent_clk_with_user_ether_tx
  (
   input  wire xgmii_rx_clk, xgmii_tx_clk,
   output wire [63:0] xgmii_txd,
   output wire [7:0] xgmii_txc,
   input  wire [63:0] xgmii_rxd,
   input  wire [7:0] xgmii_rxc,
   input  wire linkup, Reset_n, pUPLGlobalClk,
   input  wire [127:0] pUdp0Send_Data,
   input  wire pUdp0Send_Request,
   output wire pUdp0Send_Ack,
   input  wire pUdp0Send_Enable,
   input  wire [127:0] pUdp1Send_Data,
   input  wire pUdp1Send_Request,
   output wire pUdp1Send_Ack,
   input  wire pUdp1Send_Enable,
   input  wire [127:0] pEther_Send_Data,
   input  wire pEther_Send_Request,
   output wire pEther_Send_Ack,
   input  wire pEther_Send_Enable,
   output wire [127:0] pUdp0Receive_Data,
   output wire pUdp0Receive_Request,
   input  wire pUdp0Receive_Ack,
   output wire pUdp0Receive_Enable,
   output wire [127:0] pUdp1Receive_Data,
   output wire pUdp1Receive_Request,
   input  wire pUdp1Receive_Ack,
   output wire pUdp1Receive_Enable,
   output wire [127:0] pEther_Snoop_Data,
   output wire pEther_Snoop_Request, pEther_Snoop_Enable,
   input  wire [31:0] pMyIpAddr,
   input  wire [47:0] pMyMacAddr,
   input  wire [31:0] pMyNetmask, pDefaultGateway, pTargetIPAddr,
   input  wire [15:0] pMyUdpPort0, pMyUdpPort1,
   input  wire pStatus_clk,
   output wire [63:0] pStatus_RxByteCount,
   output wire [31:0] pStatus_RxPacketCount,
   output wire [15:0] pStatus_RxErrorPacketCount,
   output wire [31:0] pStatus_RxDropPacketCount,
   output wire [15:0] pStatus_RxARPRequestPacketCount, pStatus_RxARPReplyPacketCount,
   output wire [15:0] pStatus_RxICMPPacketCount,
   output wire [15:0] pStatus_RxUDP0PacketCount, pStatus_RxUDP1PacketCount,
   output wire [15:0] pStatus_RxIPErrorPacketCount, pStatus_RxUDPErrorPacketCount,
   output wire [63:0] pStatus_TxByteCount,
   output wire [31:0] pStatus_TxPacketCount,
   output wire [15:0] pStatus_TxARPRequestPacketCount, pStatus_TxARPReplyPacketCount,
   output wire [15:0] pStatus_TxICMPReplyPacketCount,
   output wire [15:0] pStatus_TxUDP0PacketCount, pStatus_TxUDP1PacketCount,
   output wire [15:0] pStatus_TxMulticastPacketCount,
   output wire [63:0] pdebug
   );
    assign xgmii_txd = 64'h0707070707070707;
    assign xgmii_txc = 8'hff;

    // UDP port 0: control packets
    assign pUdp0Receive_Data    = tb_top_kr260.upl_in_data;
    assign pUdp0Receive_Request = tb_top_kr260.upl_in_req;
    assign pUdp0Receive_Enable  = tb_top_kr260.upl_in_en;
    assign tb_top_kr260.upl_in_ack = pUdp0Receive_Ack;
    assign tb_top_kr260.upl_out_data = pUdp0Send_Data;
    assign tb_top_kr260.upl_out_req  = pUdp0Send_Request;
    assign tb_top_kr260.upl_out_en   = pUdp0Send_Enable;
    assign pUdp0Send_Ack = tb_top_kr260.upl_out_ack;

    // UDP port 1: echo
    assign pUdp1Receive_Data    = tb_top_kr260.udp1_rx_data;
    assign pUdp1Receive_Request = tb_top_kr260.udp1_rx_req;
    assign pUdp1Receive_Enable  = tb_top_kr260.udp1_rx_en;
    assign tb_top_kr260.udp1_rx_ack = pUdp1Receive_Ack;
    assign tb_top_kr260.udp1_tx_data = pUdp1Send_Data;
    assign tb_top_kr260.udp1_tx_req  = pUdp1Send_Request;
    assign tb_top_kr260.udp1_tx_en   = pUdp1Send_Enable;
    assign pUdp1Send_Ack = tb_top_kr260.udp1_tx_ack;

    // Raw Ethernet
    assign tb_top_kr260.ether_out_data = pEther_Send_Data;
    assign tb_top_kr260.ether_out_req  = pEther_Send_Request;
    assign tb_top_kr260.ether_out_en   = pEther_Send_Enable;
    assign pEther_Send_Ack = tb_top_kr260.ether_out_ack;
    assign pEther_Snoop_Data    = tb_top_kr260.snoop_data;
    assign pEther_Snoop_Request = tb_top_kr260.snoop_req;
    assign pEther_Snoop_Enable  = tb_top_kr260.snoop_en;

    // Setup
    assign tb_top_kr260.core_reset_n = Reset_n;
    assign tb_top_kr260.core_ip      = pMyIpAddr;
    assign tb_top_kr260.core_mac     = pMyMacAddr;
    assign tb_top_kr260.core_netmask = pMyNetmask;
    assign tb_top_kr260.core_gateway = pDefaultGateway;
    assign tb_top_kr260.core_target  = pTargetIPAddr;
    assign tb_top_kr260.core_port0   = pMyUdpPort0;
    assign tb_top_kr260.core_port1   = pMyUdpPort1;
endmodule // e7udpip10G_independent_clk_with_user_ether_tx

module vio_0
  (
   input  wire clk,
   output wire [15:0] probe_out0, probe_out1,
   output wire [0:0] probe_out2,
   output wire [31:0] probe_out3, probe_out4, probe_out5, probe_out6,
   output wire [47:0] probe_out7,
   input  wire [31:0] probe_in0, probe_in1, probe_in2, probe_in3,
   input  wire [47:0] probe_in4
   );
    assign probe_out0 = tb_top_kr260.vio_wait_const;
    assign probe_out1 = tb_top_kr260.vio_measure_wait_const;
    assign probe_out2 = tb_top_kr260.vio_override_en;
    assign probe_out3 = tb_top_kr260.vio_ip;
    assign probe_out4 = tb_top_kr260.vio_netmask;
    assign probe_out5 = tb_top_kr260.vio_gateway;
    assign probe_out6 = tb_top_kr260.vio_target;
    assign probe_out7 = tb_top_kr260.vio_mac;
endmodule // vio_0

module ila_ether_snoop
  (
   input wire clk,
   input wire [63:0] probe0,
   input wire [129:0] probe1
   );
    assign tb_top_kr260.tick_counter = probe0;
endmodule // ila_ether_snoop

module ila_mff_receiver
  (
   input wire clk,
   input wire [0:0] probe0,
   input wire [47:0] probe1, probe2,
   input wire [15:0] probe3, probe4,
   input wire [63:0] probe5,
   input wire [31:0] probe6, probe7, probe8,
   input wire [255:0] probe9
   );
    assign tb_top_kr260.mff_valid = probe0[0];
    assign tb_top_kr260.mff_fields = {probe1, probe2, probe3, probe4, probe5,
				      probe6, probe7, probe8, probe9};
endmodule // ila_mff_receiver

`default_nettype wire
