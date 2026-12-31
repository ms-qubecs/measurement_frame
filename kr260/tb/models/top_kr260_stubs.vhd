-- Stubs of all the components instantiated in top_kr260 and top_kr260_mff_eval_latency,
-- for tb_top_kr260 and tb_top_kr260_mff_eval_latency.
-- DO NOT add this file to Vivado projects.
--
-- GHDL can handle neither the Verilog modules nor the Xilinx/e7UDPIP cores. So the
-- stubs only expose the ports via the signals in top_kr260_stub_pkg:
--   stim: driven by the testbench, output from the stubs into top_kr260
--   mon : inputs of the stubs, i.e. what top_kr260 connects to the components
library ieee;
use ieee.std_logic_1164.all;

package top_kr260_stub_pkg is

  type stim_t is record
    xgmii_rxd : std_logic_vector(63 downto 0);
    xgmii_rxc : std_logic_vector(7 downto 0);
    gt_txp : std_logic;
    gt_txn : std_logic;
    xgmii_txd : std_logic_vector(63 downto 0);
    xgmii_txc : std_logic_vector(7 downto 0);
    udp0_rx_data : std_logic_vector(127 downto 0);
    udp0_rx_req : std_logic;
    udp0_rx_en : std_logic;
    udp1_rx_data : std_logic_vector(127 downto 0);
    udp1_rx_req : std_logic;
    udp1_rx_en : std_logic;
    udp0_tx_ack : std_logic;
    udp1_tx_ack : std_logic;
    ether_tx_ack : std_logic;
    snoop_data : std_logic_vector(127 downto 0);
    snoop_req : std_logic;
    snoop_en : std_logic;
    sender_in_ack : std_logic;
    sender_out_req : std_logic;
    sender_out_en : std_logic;
    sender_out_data : std_logic_vector(127 downto 0);
    sender_ether_data : std_logic_vector(127 downto 0);
    sender_ether_req : std_logic;
    sender_ether_en : std_logic;
    vio_wait_const : std_logic_vector(15 downto 0);
    vio_measure_wait_const : std_logic_vector(15 downto 0);
    vio_override_en : std_logic;
    target_dest_mac : std_logic_vector(47 downto 0);
  end record;

  type mon_t is record
    clk_wiz_clk_in1 : std_logic;
    clk_wiz_reset : std_logic;
    gt_rxp : std_logic;
    gt_rxn : std_logic;
    gt_refclk_p : std_logic;
    gt_refclk_n : std_logic;
    xgmii_txd : std_logic_vector(63 downto 0);
    xgmii_txc : std_logic_vector(7 downto 0);
    xxv_sys_reset : std_logic;
    xxv_rx_reset : std_logic;
    xxv_tx_reset : std_logic;
    xxv_loopback : std_logic_vector(2 downto 0);
    xxv_txoutclksel : std_logic_vector(2 downto 0);
    xxv_rxoutclksel : std_logic_vector(2 downto 0);
    xgmii_rxd : std_logic_vector(63 downto 0);
    xgmii_rxc : std_logic_vector(7 downto 0);
    udpip_reset_n : std_logic;
    udp0_rx_ack : std_logic;
    udp1_rx_ack : std_logic;
    udp0_tx_data : std_logic_vector(127 downto 0);
    udp0_tx_req : std_logic;
    udp0_tx_en : std_logic;
    udp1_tx_data : std_logic_vector(127 downto 0);
    udp1_tx_req : std_logic;
    udp1_tx_en : std_logic;
    ether_tx_data : std_logic_vector(127 downto 0);
    ether_tx_req : std_logic;
    ether_tx_en : std_logic;
    my_ip : std_logic_vector(31 downto 0);
    my_mac : std_logic_vector(47 downto 0);
    my_netmask : std_logic_vector(31 downto 0);
    my_gateway : std_logic_vector(31 downto 0);
    my_target : std_logic_vector(31 downto 0);
    my_port0 : std_logic_vector(15 downto 0);
    my_port1 : std_logic_vector(15 downto 0);
    config_reset : std_logic;
    sender_reset : std_logic;
    sender_in_req : std_logic;
    sender_in_en : std_logic;
    sender_in_data : std_logic_vector(127 downto 0);
    sender_out_ack : std_logic;
    sender_ether_ack : std_logic;
    sender_tick_counter : std_logic_vector(63 downto 0);
    sender_wait_const : std_logic_vector(15 downto 0);
    sender_measure_wait_const : std_logic_vector(15 downto 0);
    sender_src_mac : std_logic_vector(47 downto 0);
    receiver_reset : std_logic;
    receiver_req : std_logic;
    receiver_en : std_logic;
    receiver_data : std_logic_vector(127 downto 0);
    vio_ip : std_logic_vector(31 downto 0);
    vio_netmask : std_logic_vector(31 downto 0);
    vio_gateway : std_logic_vector(31 downto 0);
    vio_target : std_logic_vector(31 downto 0);
    vio_mac : std_logic_vector(47 downto 0);
    ila_snoop_tick : std_logic_vector(63 downto 0);
    ila_snoop : std_logic_vector(129 downto 0);
    ila_receiver : std_logic_vector(544 downto 0);
    -- eval_latency_sender and ctrl_upl_parser (only in top_kr260_mff_eval_latency)
    eval_reset : std_logic;
    parser_reset : std_logic;
    parser_memory_din : std_logic_vector(127 downto 0);
    parser_design_id : std_logic_vector(15 downto 0);
    eval_kick : std_logic;
    eval_repeat_run : std_logic;
    eval_gap_value : std_logic_vector(31 downto 0);
    eval_destination_addr : std_logic_vector(47 downto 0);
    eval_source_addr : std_logic_vector(47 downto 0);
    eval_ether_type : std_logic_vector(15 downto 0);
    eval_mff_version : std_logic_vector(15 downto 0);
    eval_step_id : std_logic_vector(63 downto 0);
    eval_device_id : std_logic_vector(31 downto 0);
    eval_num_qubits : std_logic_vector(31 downto 0);
    eval_num_info : std_logic_vector(31 downto 0);
    eval_num_of_bytes : std_logic_vector(31 downto 0);
    eval_tick_counter : std_logic_vector(63 downto 0);
    eval_ether_ack : std_logic;
  end record;

  signal stim : stim_t := (
    xgmii_rxd => (others => '0'),
    xgmii_rxc => (others => '0'),
    gt_txp => '0',
    gt_txn => '0',
    xgmii_txd => (others => '0'),
    xgmii_txc => (others => '0'),
    udp0_rx_data => (others => '0'),
    udp0_rx_req => '0',
    udp0_rx_en => '0',
    udp1_rx_data => (others => '0'),
    udp1_rx_req => '0',
    udp1_rx_en => '0',
    udp0_tx_ack => '0',
    udp1_tx_ack => '0',
    ether_tx_ack => '0',
    snoop_data => (others => '0'),
    snoop_req => '0',
    snoop_en => '0',
    sender_in_ack => '0',
    sender_out_req => '0',
    sender_out_en => '0',
    sender_out_data => (others => '0'),
    sender_ether_data => (others => '0'),
    sender_ether_req => '0',
    sender_ether_en => '0',
    vio_wait_const => (others => '0'),
    vio_measure_wait_const => (others => '0'),
    vio_override_en => '0',
    target_dest_mac => (others => '0')
    );
  signal mon : mon_t;

  -- outputs of config_memory_wrapper
  constant CONFIG_IP      : std_logic_vector(31 downto 0) := X"0A0300F0";
  constant CONFIG_NETMASK : std_logic_vector(31 downto 0) := X"FF000000";
  constant CONFIG_GATEWAY : std_logic_vector(31 downto 0) := X"0A000001";
  constant CONFIG_TARGET  : std_logic_vector(31 downto 0) := X"0A000002";
  constant CONFIG_MAC     : std_logic_vector(47 downto 0) := X"001B1AFFFF00";

  -- outputs of vio_0
  constant OVERRIDE_IP      : std_logic_vector(31 downto 0) := X"C0A80010";
  constant OVERRIDE_NETMASK : std_logic_vector(31 downto 0) := X"FFFFFF00";
  constant OVERRIDE_GATEWAY : std_logic_vector(31 downto 0) := X"C0A80001";
  constant OVERRIDE_TARGET  : std_logic_vector(31 downto 0) := X"C0A80002";
  constant OVERRIDE_MAC     : std_logic_vector(47 downto 0) := X"A0B0C0D0E0F0";

  -- outputs of mff_receiver
  constant RECV_DEST_MAC   : std_logic_vector(47 downto 0) := X"001122334455";
  constant RECV_SRC_MAC    : std_logic_vector(47 downto 0) := X"66778899AABB";
  constant RECV_ETHER_TYPE : std_logic_vector(15 downto 0) := X"3434";
  constant RECV_VERSION    : std_logic_vector(15 downto 0) := X"0002";
  constant RECV_STEP_ID    : std_logic_vector(63 downto 0) := X"0123456789ABCDEF";
  constant RECV_DEVICE_ID  : std_logic_vector(31 downto 0) := X"11111111";
  constant RECV_NUM_QUBITS : std_logic_vector(31 downto 0) := X"22222222";
  constant RECV_NUM_INFO   : std_logic_vector(31 downto 0) := X"33333333";
  constant RECV_PAYLOAD    : std_logic_vector(255 downto 0) :=
    X"000102030405060708090A0B0C0D0E0F101112131415161718191A1B1C1D1E1F";

end package top_kr260_stub_pkg;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.top_kr260_stub_pkg.all;

entity clk_wiz_0 is
    port (
      clk_out1 : out std_logic;
      clk_out2 : out std_logic;
      clk_out3 : out std_logic;
      reset    : in  std_logic;
      locked   : out std_logic;
      clk_in1  : in  std_logic
      );
end entity clk_wiz_0;

architecture stub of clk_wiz_0 is
  signal c250, c100, c125 : std_logic := '0';
begin
  c250 <= not c250 after 2 ns;
  c100 <= not c100 after 5 ns;
  c125 <= not c125 after 4 ns;
  clk_out1 <= c250;
  clk_out2 <= c100;
  clk_out3 <= c125;
  locked   <= '0', '1' after 100 ns;
  mon.clk_wiz_clk_in1 <= clk_in1;
  mon.clk_wiz_reset <= reset;
end architecture stub;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.top_kr260_stub_pkg.all;

entity resetgen is
    generic (
      RESET_NUM : integer := 3700*1000
      );
    port (
      clk : in std_logic;
      reset_n : in std_logic;
      reset_out : out std_logic
      );
end entity resetgen;

architecture stub of resetgen is
begin
  process(clk)
    variable cnt : integer := 0;
  begin
    if rising_edge(clk) then
      if reset_n = '0' then
        cnt := 0;
      elsif cnt < 10 then
        cnt := cnt + 1;
      end if;
    end if;
    if cnt < 10 then
      reset_out <= '1';
    else
      reset_out <= '0';
    end if;
  end process;
end architecture stub;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.top_kr260_stub_pkg.all;

entity xxv_ethernet_0 is
    PORT (
      gt_txp_out : OUT STD_LOGIC_VECTOR(0 DOWNTO 0);
      gt_txn_out : OUT STD_LOGIC_VECTOR(0 DOWNTO 0);
      gt_rxp_in : IN STD_LOGIC_VECTOR(0 DOWNTO 0);
      gt_rxn_in : IN STD_LOGIC_VECTOR(0 DOWNTO 0);
      rx_core_clk_0 : IN STD_LOGIC;
      txoutclksel_in_0 : IN STD_LOGIC_VECTOR(2 DOWNTO 0);
      rxoutclksel_in_0 : IN STD_LOGIC_VECTOR(2 DOWNTO 0);
      gtwiz_reset_tx_datapath_0 : IN STD_LOGIC;
      gtwiz_reset_rx_datapath_0 : IN STD_LOGIC;
      rxrecclkout_0 : OUT STD_LOGIC;
      sys_reset : IN STD_LOGIC;
      dclk : IN STD_LOGIC;
      tx_mii_clk_0 : OUT STD_LOGIC;
      rx_clk_out_0 : OUT STD_LOGIC;
      gt_refclk_p : IN STD_LOGIC;
      gt_refclk_n : IN STD_LOGIC;
      gt_refclk_out : OUT STD_LOGIC;
      gtpowergood_out_0 : OUT STD_LOGIC;
      rx_reset_0 : IN STD_LOGIC;
      user_rx_reset_0 : OUT STD_LOGIC;
      rx_mii_d_0 : OUT STD_LOGIC_VECTOR(63 DOWNTO 0);
      rx_mii_c_0 : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
      ctl_rx_test_pattern_0 : IN STD_LOGIC;
      ctl_rx_data_pattern_select_0 : IN STD_LOGIC;
      ctl_rx_test_pattern_enable_0 : IN STD_LOGIC;
      ctl_rx_prbs31_test_pattern_enable_0 : IN STD_LOGIC;
      stat_rx_framing_err_0 : OUT STD_LOGIC;
      stat_rx_framing_err_valid_0 : OUT STD_LOGIC;
      stat_rx_local_fault_0 : OUT STD_LOGIC;
      stat_rx_block_lock_0 : OUT STD_LOGIC;
      stat_rx_valid_ctrl_code_0 : OUT STD_LOGIC;
      stat_rx_status_0 : OUT STD_LOGIC;
      stat_rx_hi_ber_0 : OUT STD_LOGIC;
      stat_rx_bad_code_0 : OUT STD_LOGIC;
      stat_rx_bad_code_valid_0 : OUT STD_LOGIC;
      stat_rx_error_0 : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
      stat_rx_error_valid_0 : OUT STD_LOGIC;
      stat_rx_fifo_error_0 : OUT STD_LOGIC;
      tx_reset_0 : IN STD_LOGIC;
      user_tx_reset_0 : OUT STD_LOGIC;
      tx_mii_d_0 : IN STD_LOGIC_VECTOR(63 DOWNTO 0);
      tx_mii_c_0 : IN STD_LOGIC_VECTOR(7 DOWNTO 0);
      stat_tx_local_fault_0 : OUT STD_LOGIC;
      ctl_tx_test_pattern_0 : IN STD_LOGIC;
      ctl_tx_test_pattern_enable_0 : IN STD_LOGIC;
      ctl_tx_test_pattern_select_0 : IN STD_LOGIC;
      ctl_tx_data_pattern_select_0 : IN STD_LOGIC;
      ctl_tx_test_pattern_seed_a_0 : IN STD_LOGIC_VECTOR(57 DOWNTO 0);
      ctl_tx_test_pattern_seed_b_0 : IN STD_LOGIC_VECTOR(57 DOWNTO 0);
      ctl_tx_prbs31_test_pattern_enable_0 : IN STD_LOGIC;
      gt_loopback_in_0 : IN STD_LOGIC_VECTOR(2 DOWNTO 0);
      ctl_rx_wdt_disable_0 : in STD_LOGIC;
      qpllreset_in_0 : IN STD_LOGIC
      );
end entity xxv_ethernet_0;

architecture stub of xxv_ethernet_0 is
  signal clk156 : std_logic := '0';
begin
  clk156 <= not clk156 after 3.2 ns;
  tx_mii_clk_0 <= clk156;
  rx_clk_out_0 <= clk156;
  rx_mii_d_0 <= stim.xgmii_rxd;
  rx_mii_c_0 <= stim.xgmii_rxc;
  gt_txp_out(0) <= stim.gt_txp;
  gt_txn_out(0) <= stim.gt_txn;
  mon.gt_rxp <= gt_rxp_in(0);
  mon.gt_rxn <= gt_rxn_in(0);
  mon.gt_refclk_p <= gt_refclk_p;
  mon.gt_refclk_n <= gt_refclk_n;
  mon.xgmii_txd <= tx_mii_d_0;
  mon.xgmii_txc <= tx_mii_c_0;
  mon.xxv_sys_reset <= sys_reset;
  mon.xxv_rx_reset <= rx_reset_0;
  mon.xxv_tx_reset <= tx_reset_0;
  mon.xxv_loopback <= gt_loopback_in_0;
  mon.xxv_txoutclksel <= txoutclksel_in_0;
  mon.xxv_rxoutclksel <= rxoutclksel_in_0;
end architecture stub;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.top_kr260_stub_pkg.all;

entity e7udpip10G_independent_clk_with_user_ether_tx is
    port (
      xgmii_rx_clk : in  std_logic;
      xgmii_tx_clk : in  std_logic;
      xgmii_txd    : out std_logic_vector(63 downto 0);
      xgmii_txc    : out std_logic_vector(7 downto 0);
      xgmii_rxd    : in  std_logic_vector(63 downto 0);
      xgmii_rxc    : in  std_logic_vector(7 downto 0);
      linkup       : in  std_logic;
      Reset_n : in std_logic;
      pUPLGlobalClk     : in  std_logic;
      pUdp0Send_Data    : in  std_logic_vector(127 downto 0);
      pUdp0Send_Request : in  std_logic;
      pUdp0Send_Ack     : out std_logic;
      pUdp0Send_Enable  : in  std_logic;
      pUdp1Send_Data    : in  std_logic_vector(127 downto 0);
      pUdp1Send_Request : in  std_logic;
      pUdp1Send_Ack     : out std_logic;
      pUdp1Send_Enable  : in  std_logic;
      pEther_Send_Data       : in  std_logic_vector( 127 downto 0 );
      pEther_Send_Request    : in  std_logic;
      pEther_Send_Ack        : out std_logic;
      pEther_Send_Enable     : in  std_logic;
      pUdp0Receive_Data    : out std_logic_vector(127 downto 0);
      pUdp0Receive_Request : out std_logic;
      pUdp0Receive_Ack     : in  std_logic;
      pUdp0Receive_Enable  : out std_logic;
      pUdp1Receive_Data    : out std_logic_vector(127 downto 0);
      pUdp1Receive_Request : out std_logic;
      pUdp1Receive_Ack     : in  std_logic;
      pUdp1Receive_Enable  : out std_logic;
      pEther_Snoop_Data    : out std_logic_vector(127 downto 0);
      pEther_Snoop_Request : out std_logic;
      pEther_Snoop_Enable  : out std_logic;
      pMyIpAddr       : in std_logic_vector(31 downto 0);
      pMyMacAddr      : in std_logic_vector(47 downto 0);
      pMyNetmask      : in std_logic_vector(31 downto 0);
      pDefaultGateway : in std_logic_vector(31 downto 0);
      pTargetIPAddr   : in std_logic_vector(31 downto 0);
      pMyUdpPort0     : in std_logic_vector(15 downto 0);
      pMyUdpPort1     : in std_logic_vector(15 downto 0);
      pStatus_clk                     : in  std_logic;
      pStatus_RxByteCount             : out std_logic_vector( 63 downto 0 );
      pStatus_RxPacketCount           : out std_logic_vector( 31 downto 0 );
      pStatus_RxErrorPacketCount      : out std_logic_vector( 15 downto 0 );
      pStatus_RxDropPacketCount       : out std_logic_vector( 31 downto 0 );
      pStatus_RxARPRequestPacketCount : out std_logic_vector( 15 downto 0 );
      pStatus_RxARPReplyPacketCount   : out std_logic_vector( 15 downto 0 );
      pStatus_RxICMPPacketCount       : out std_logic_vector( 15 downto 0 );
      pStatus_RxUDP0PacketCount       : out std_logic_vector( 15 downto 0 );
      pStatus_RxUDP1PacketCount       : out std_logic_vector( 15 downto 0 );
      pStatus_RxIPErrorPacketCount    : out std_logic_vector( 15 downto 0 );
      pStatus_RxUDPErrorPacketCount   : out std_logic_vector( 15 downto 0 );
      pStatus_TxByteCount             : out std_logic_vector(63 downto 0);
      pStatus_TxPacketCount           : out std_logic_vector(31 downto 0);
      pStatus_TxARPRequestPacketCount : out std_logic_vector(15 downto 0);
      pStatus_TxARPReplyPacketCount   : out std_logic_vector(15 downto 0);
      pStatus_TxICMPReplyPacketCount  : out std_logic_vector(15 downto 0);
      pStatus_TxUDP0PacketCount       : out std_logic_vector(15 downto 0);
      pStatus_TxUDP1PacketCount       : out std_logic_vector(15 downto 0);
      pStatus_TxMulticastPacketCount  : out std_logic_vector(15 downto 0);
      pdebug : out std_logic_vector(63 downto 0)
      );
end entity e7udpip10G_independent_clk_with_user_ether_tx;

architecture stub of e7udpip10G_independent_clk_with_user_ether_tx is
begin
  xgmii_txd <= stim.xgmii_txd;
  xgmii_txc <= stim.xgmii_txc;
  mon.xgmii_rxd <= xgmii_rxd;
  mon.xgmii_rxc <= xgmii_rxc;
  mon.udpip_reset_n <= Reset_n;

  pUdp0Receive_Data    <= stim.udp0_rx_data;
  pUdp0Receive_Request <= stim.udp0_rx_req;
  pUdp0Receive_Enable  <= stim.udp0_rx_en;
  mon.udp0_rx_ack      <= pUdp0Receive_Ack;
  pUdp1Receive_Data    <= stim.udp1_rx_data;
  pUdp1Receive_Request <= stim.udp1_rx_req;
  pUdp1Receive_Enable  <= stim.udp1_rx_en;
  mon.udp1_rx_ack      <= pUdp1Receive_Ack;

  mon.udp0_tx_data <= pUdp0Send_Data;
  mon.udp0_tx_req  <= pUdp0Send_Request;
  mon.udp0_tx_en   <= pUdp0Send_Enable;
  pUdp0Send_Ack    <= stim.udp0_tx_ack;
  mon.udp1_tx_data <= pUdp1Send_Data;
  mon.udp1_tx_req  <= pUdp1Send_Request;
  mon.udp1_tx_en   <= pUdp1Send_Enable;
  pUdp1Send_Ack    <= stim.udp1_tx_ack;
  mon.ether_tx_data <= pEther_Send_Data;
  mon.ether_tx_req  <= pEther_Send_Request;
  mon.ether_tx_en   <= pEther_Send_Enable;
  pEther_Send_Ack   <= stim.ether_tx_ack;

  pEther_Snoop_Data    <= stim.snoop_data;
  pEther_Snoop_Request <= stim.snoop_req;
  pEther_Snoop_Enable  <= stim.snoop_en;

  mon.my_ip      <= pMyIpAddr;
  mon.my_mac     <= pMyMacAddr;
  mon.my_netmask <= pMyNetmask;
  mon.my_gateway <= pDefaultGateway;
  mon.my_target  <= pTargetIPAddr;
  mon.my_port0   <= pMyUdpPort0;
  mon.my_port1   <= pMyUdpPort1;
end architecture stub;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.top_kr260_stub_pkg.all;

entity config_memory_wrapper is
    port (
      clk : in std_logic;
      reset : in std_logic;
      MYIPADDR0_o : out std_logic_vector(31 downto 0);
      MYNETMASK0_o : out std_logic_vector(31 downto 0);
      MYDEFAULTGATEWAY0_o : out std_logic_vector(31 downto 0);
      MYTARGETIPADDR0_o : out std_logic_vector(31 downto 0);
      MYMACADDR0_o : out std_logic_vector(47 downto 0);
      MYIPADDR1_o : out std_logic_vector(31 downto 0);
      MYNETMASK1_o : out std_logic_vector(31 downto 0);
      MYDEFAULTGATEWAY1_o : out std_logic_vector(31 downto 0);
      MYTARGETIPADDR1_o : out std_logic_vector(31 downto 0);
      MYMACADDR1_o : out std_logic_vector(47 downto 0);
      MYIPADDR2_o : out std_logic_vector(31 downto 0);
      MYNETMASK2_o : out std_logic_vector(31 downto 0);
      MYDEFAULTGATEWAY2_o : out std_logic_vector(31 downto 0);
      MYTARGETIPADDR2_o : out std_logic_vector(31 downto 0);
      MYMACADDR2_o : out std_logic_vector(47 downto 0);
      MYIPADDR3_o : out std_logic_vector(31 downto 0);
      MYNETMASK3_o : out std_logic_vector(31 downto 0);
      MYDEFAULTGATEWAY3_o : out std_logic_vector(31 downto 0);
      MYTARGETIPADDR3_o : out std_logic_vector(31 downto 0);
      MYMACADDR3_o : out std_logic_vector(47 downto 0);
      MYIPADDR4_o : out std_logic_vector(31 downto 0);
      MYNETMASK4_o : out std_logic_vector(31 downto 0);
      MYDEFAULTGATEWAY4_o : out std_logic_vector(31 downto 0);
      MYTARGETIPADDR4_o : out std_logic_vector(31 downto 0);
      MYMACADDR4_o : out std_logic_vector(47 downto 0);
      MYIPADDR5_o : out std_logic_vector(31 downto 0);
      MYNETMASK5_o : out std_logic_vector(31 downto 0);
      MYDEFAULTGATEWAY5_o : out std_logic_vector(31 downto 0);
      MYTARGETIPADDR5_o : out std_logic_vector(31 downto 0);
      MYMACADDR5_o : out std_logic_vector(47 downto 0);
      MYIPADDR6_o : out std_logic_vector(31 downto 0);
      MYNETMASK6_o : out std_logic_vector(31 downto 0);
      MYDEFAULTGATEWAY6_o : out std_logic_vector(31 downto 0);
      MYTARGETIPADDR6_o : out std_logic_vector(31 downto 0);
      MYMACADDR6_o : out std_logic_vector(47 downto 0);
      MYIPADDR7_o : out std_logic_vector(31 downto 0);
      MYNETMASK7_o : out std_logic_vector(31 downto 0);
      MYDEFAULTGATEWAY7_o : out std_logic_vector(31 downto 0);
      MYTARGETIPADDR7_o : out std_logic_vector(31 downto 0);
      MYMACADDR7_o : out std_logic_vector(47 downto 0)
      );
end entity config_memory_wrapper;

architecture stub of config_memory_wrapper is
begin
  MYIPADDR0_o         <= CONFIG_IP;
  MYNETMASK0_o        <= CONFIG_NETMASK;
  MYDEFAULTGATEWAY0_o <= CONFIG_GATEWAY;
  MYTARGETIPADDR0_o   <= CONFIG_TARGET;
  MYMACADDR0_o        <= CONFIG_MAC;
  mon.config_reset <= reset;
end architecture stub;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.top_kr260_stub_pkg.all;

entity mff_sender_wrapper is
    port (
      clk   : in std_logic;
      reset : in std_logic;
      UPLIn_Request : in  std_logic;
      UPLIn_Enable  : in  std_logic;
      UPLIn_Data    : in  std_logic_vector(127 downto 0);
      UPLIn_Ack     : out std_logic;
      UPLOut_Request : out std_logic;
      UPLOut_Enable  : out std_logic;
      UPLOut_Data    : out std_logic_vector(127 downto 0);
      UPLOut_Ack     : in  std_logic;
      ether_out_data : out std_logic_vector(127 downto 0);
      ether_out_req  : out std_logic;
      ether_out_en   : out std_logic;
      ether_out_ack  : in  std_logic;
      ctrl_upl_all_reset_kick  : out std_logic;
      tick_counter             : in  std_logic_vector(63 downto 0);
      wait_const               : in  std_logic_vector(15 downto 0);
      sender_measure_wait_const : in  std_logic_vector(15 downto 0);
      BASE_SRC_MAC_ADDRESS     : in  std_logic_vector(47 downto 0)
      );
end entity mff_sender_wrapper;

architecture stub of mff_sender_wrapper is
begin
  mon.sender_reset   <= reset;
  mon.sender_in_req  <= UPLIn_Request;
  mon.sender_in_en   <= UPLIn_Enable;
  mon.sender_in_data <= UPLIn_Data;
  UPLIn_Ack          <= stim.sender_in_ack;
  UPLOut_Request     <= stim.sender_out_req;
  UPLOut_Enable      <= stim.sender_out_en;
  UPLOut_Data        <= stim.sender_out_data;
  mon.sender_out_ack <= UPLOut_Ack;
  ether_out_data       <= stim.sender_ether_data;
  ether_out_req        <= stim.sender_ether_req;
  ether_out_en         <= stim.sender_ether_en;
  mon.sender_ether_ack <= ether_out_ack;
  ctrl_upl_all_reset_kick <= '0';
  mon.sender_tick_counter       <= tick_counter;
  mon.sender_wait_const         <= wait_const;
  mon.sender_measure_wait_const <= sender_measure_wait_const;
  mon.sender_src_mac            <= BASE_SRC_MAC_ADDRESS;
end architecture stub;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.top_kr260_stub_pkg.all;

entity mff_receiver is
    port (
      clk   : in std_logic;
      reset : in std_logic;
      ether_in_req  : in std_logic;
      ether_in_en   : in std_logic;
      ether_in_data : in std_logic_vector(127 downto 0);
      mff_valid         : out std_logic;
      dest_mac          : out std_logic_vector(47 downto 0);
      src_mac           : out std_logic_vector(47 downto 0);
      ether_type        : out std_logic_vector(15 downto 0);
      mff_version       : out std_logic_vector(15 downto 0);
      mff_step_id       : out std_logic_vector(63 downto 0);
      mff_device_id     : out std_logic_vector(31 downto 0);
      mff_num_qubits : out std_logic_vector(31 downto 0);
      mff_num_info   : out std_logic_vector(31 downto 0);
      mff_payload       : out std_logic_vector(255 downto 0)
      );
end entity mff_receiver;

architecture stub of mff_receiver is
begin
  mon.receiver_reset <= reset;
  mon.receiver_req   <= ether_in_req;
  mon.receiver_en    <= ether_in_en;
  mon.receiver_data  <= ether_in_data;
  mff_valid         <= '1';
  dest_mac          <= RECV_DEST_MAC;
  src_mac           <= RECV_SRC_MAC;
  ether_type        <= RECV_ETHER_TYPE;
  mff_version       <= RECV_VERSION;
  mff_step_id       <= RECV_STEP_ID;
  mff_device_id     <= RECV_DEVICE_ID;
  mff_num_qubits <= RECV_NUM_QUBITS;
  mff_num_info   <= RECV_NUM_INFO;
  mff_payload       <= RECV_PAYLOAD;
end architecture stub;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.top_kr260_stub_pkg.all;

entity vio_0 is
    PORT (
      clk : IN STD_LOGIC;
      probe_out0 : OUT STD_LOGIC_VECTOR(15 DOWNTO 0);
      probe_out1 : OUT STD_LOGIC_VECTOR(15 DOWNTO 0);
      probe_out2 : OUT STD_LOGIC_VECTOR(0 DOWNTO 0);
      probe_out3 : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
      probe_out4 : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
      probe_out5 : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
      probe_out6 : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
      probe_out7 : OUT STD_LOGIC_VECTOR(47 DOWNTO 0);
      probe_in0 : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
      probe_in1 : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
      probe_in2 : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
      probe_in3 : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
      probe_in4 : IN STD_LOGIC_VECTOR(47 DOWNTO 0)
      );
end entity vio_0;

architecture stub of vio_0 is
begin
  probe_out0    <= stim.vio_wait_const;
  probe_out1    <= stim.vio_measure_wait_const;
  probe_out2(0) <= stim.vio_override_en;
  probe_out3    <= OVERRIDE_IP;
  probe_out4    <= OVERRIDE_NETMASK;
  probe_out5    <= OVERRIDE_GATEWAY;
  probe_out6    <= OVERRIDE_TARGET;
  probe_out7    <= OVERRIDE_MAC;
  mon.vio_ip      <= probe_in0;
  mon.vio_netmask <= probe_in1;
  mon.vio_gateway <= probe_in2;
  mon.vio_target  <= probe_in3;
  mon.vio_mac     <= probe_in4;
end architecture stub;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.top_kr260_stub_pkg.all;

entity ila_ether_snoop is
    port (
      clk     : in std_logic;
      probe0  : in std_logic_vector(63 downto 0);
      probe1  : in std_logic_vector(129 downto 0)
      );
end entity ila_ether_snoop;

architecture stub of ila_ether_snoop is
begin
  mon.ila_snoop_tick <= probe0;
  mon.ila_snoop      <= probe1;
end architecture stub;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.top_kr260_stub_pkg.all;

entity ila_mff_receiver is
    port (
      clk     : in std_logic;
      probe0  : in std_logic_vector(0 downto 0);
      probe1  : in std_logic_vector(47 downto 0);
      probe2  : in std_logic_vector(47 downto 0);
      probe3  : in std_logic_vector(15 downto 0);
      probe4  : in std_logic_vector(15 downto 0);
      probe5  : in std_logic_vector(63 downto 0);
      probe6  : in std_logic_vector(31 downto 0);
      probe7  : in std_logic_vector(31 downto 0);
      probe8  : in std_logic_vector(31 downto 0);
      probe9  : in std_logic_vector(255 downto 0)
      );
end entity ila_mff_receiver;

architecture stub of ila_mff_receiver is
begin
  mon.ila_receiver <= probe0 & probe1 & probe2 & probe3 & probe4 &
                      probe5 & probe6 & probe7 & probe8 & probe9;
end architecture stub;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.top_kr260_stub_pkg.all;

entity eval_latency_sender is
    port (
      clk   : in std_logic;
      reset : in std_logic;

      kick : in  std_logic;
      busy : out std_logic;
      repeat_run : in std_logic;
      gap_value  : in std_logic_vector(31 downto 0);

      destination_addr : in std_logic_vector(47 downto 0);
      source_addr      : in std_logic_vector(47 downto 0);
      ether_type       : in std_logic_vector(15 downto 0);
      mff_version      : in std_logic_vector(15 downto 0);
      step_id          : in std_logic_vector(63 downto 0);
      device_id        : in std_logic_vector(31 downto 0);
      num_qubits       : in std_logic_vector(31 downto 0);
      num_info         : in std_logic_vector(31 downto 0);

      num_of_bytes : in std_logic_vector(31 downto 0);
      tick_counter : in std_logic_vector(63 downto 0);

      ether_out_data : out std_logic_vector(127 downto 0);
      ether_out_req  : out std_logic;
      ether_out_en   : out std_logic;
      ether_out_ack  : in  std_logic
      );
end entity eval_latency_sender;

architecture stub of eval_latency_sender is
begin
  mon.eval_reset <= reset;
  mon.eval_kick <= kick;
  mon.eval_repeat_run <= repeat_run;
  mon.eval_gap_value <= gap_value;
  mon.eval_destination_addr <= destination_addr;
  mon.eval_source_addr <= source_addr;
  mon.eval_ether_type <= ether_type;
  mon.eval_mff_version <= mff_version;
  mon.eval_step_id <= step_id;
  mon.eval_device_id <= device_id;
  mon.eval_num_qubits <= num_qubits;
  mon.eval_num_info <= num_info;
  mon.eval_num_of_bytes <= num_of_bytes;
  mon.eval_tick_counter <= tick_counter;
  mon.eval_ether_ack <= ether_out_ack;
  busy           <= '0';
  ether_out_data <= stim.sender_ether_data;
  ether_out_req  <= stim.sender_ether_req;
  ether_out_en   <= stim.sender_ether_en;
end architecture stub;

----------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.top_kr260_stub_pkg.all;

entity ctrl_upl_parser is
    generic (
      DESIGN_ID : integer := 1
      );
    port (
      clk                : in  std_logic;
      reset              : in  std_logic;
      UPLIn_Request      : in  std_logic;
      UPLIn_Enable       : in  std_logic;
      UPLIn_Data         : in  std_logic_vector(127 downto 0);
      UPLIn_Ack          : out std_logic;
      UPLOut_Request     : out std_logic;
      UPLOut_Enable      : out std_logic;
      UPLOut_Data        : out std_logic_vector(127 downto 0);
      UPLOut_Ack         : in  std_logic;
      all_reset_kick     : out std_logic;
      dummy_sender_reset : out std_logic;
      dummy_sender_kick  : out std_logic;
      memory_addr        : out std_logic_vector(31 downto 0);
      memory_dout        : out std_logic_vector(127 downto 0);
      memory_we          : out std_logic;
      memory_din         : in  std_logic_vector(127 downto 0);
      device_id          : out std_logic_vector(15 downto 0);
      num_qubits         : out std_logic_vector(15 downto 0);
      round_num          : out std_logic_vector(15 downto 0);
      qubit_id           : out std_logic_vector(15 downto 0);
      num_info           : out std_logic_vector(15 downto 0);
      round_unit         : out std_logic_vector(15 downto 0);
      debug_tick         : out std_logic;
      target_dest_mac    : out std_logic_vector(47 downto 0)
      );
end entity ctrl_upl_parser;

architecture stub of ctrl_upl_parser is
begin
  mon.parser_reset   <= reset;
  mon.parser_design_id <= std_logic_vector(to_unsigned(DESIGN_ID, 16));
  mon.sender_in_req  <= UPLIn_Request;
  mon.sender_in_en   <= UPLIn_Enable;
  mon.sender_in_data <= UPLIn_Data;
  UPLIn_Ack          <= stim.sender_in_ack;
  UPLOut_Request     <= stim.sender_out_req;
  UPLOut_Enable      <= stim.sender_out_en;
  UPLOut_Data        <= stim.sender_out_data;
  mon.sender_out_ack <= UPLOut_Ack;
  mon.parser_memory_din <= memory_din;
  all_reset_kick <= '0';
  dummy_sender_reset <= '0';
  dummy_sender_kick <= '0';
  memory_addr <= (others => '0');
  memory_dout <= (others => '0');
  memory_we <= '0';
  device_id <= (others => '0');
  num_qubits <= (others => '0');
  round_num <= (others => '0');
  qubit_id <= (others => '0');
  num_info <= (others => '0');
  round_unit <= (others => '0');
  target_dest_mac <= stim.target_dest_mac;
end architecture stub;
