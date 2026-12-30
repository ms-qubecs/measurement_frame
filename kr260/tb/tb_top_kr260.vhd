-- Connectivity test of top_kr260. All the components are replaced with the stubs
-- in models/top_kr260_stubs.vhd, so the behavior of the submodules is not tested here.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.top_kr260_stub_pkg.all;

entity tb_top_kr260 is
end entity tb_top_kr260;

architecture sim of tb_top_kr260 is

  signal gt_rxp_in, gt_rxn_in     : std_logic := '0';
  signal gt_txp_out, gt_txn_out   : std_logic;
  signal SFP0_TX_DISABLE_B        : std_logic;
  signal gt_refclk_p, gt_refclk_n : std_logic := '0';
  signal SYSCLK                   : std_logic := '0';
  signal USER_LED                 : std_logic_vector(1 downto 0);
  signal pmod_a                   : std_logic_vector(7 downto 0);

begin

  dut : entity work.top_kr260 port map(
    gt_rxp_in => gt_rxp_in, gt_rxn_in => gt_rxn_in,
    gt_txp_out => gt_txp_out, gt_txn_out => gt_txn_out,
    SFP0_TX_DISABLE_B => SFP0_TX_DISABLE_B,
    gt_refclk_p => gt_refclk_p, gt_refclk_n => gt_refclk_n,
    SYSCLK => SYSCLK,
    USER_LED => USER_LED, -- not checked: the counters have no initial values
    pmod_a => pmod_a
    );

  process
    variable num_checks, num_errors : integer := 0;
    variable tick : unsigned(63 downto 0);
    variable ctrl : std_logic_vector(13 downto 0);

    procedure check(name : string; actual, expected : std_logic_vector) is
    begin
      num_checks := num_checks + 1;
      -- "=" on std_logic_vector is false if 'U' or 'X' is in actual
      if actual /= expected then
        num_errors := num_errors + 1;
        report "[ERROR] " & name & ": actual=" & to_hstring(actual) &
          " expected=" & to_hstring(expected) severity warning;
      end if;
    end procedure;

    procedure check(name : string; actual, expected : std_logic) is
    begin
      check(name, std_logic_vector'(0 => actual), std_logic_vector'(0 => expected));
    end procedure;

    -- {data, req, en} and ack are combinational paths.
    -- c: values of all the control signals, which are independent of each other
    procedure check_paths(c : std_logic_vector(13 downto 0); seed : std_logic_vector(7 downto 0)) is
      function data(k : integer) return std_logic_vector is
        variable d : std_logic_vector(127 downto 0);
      begin
        for i in 0 to 15 loop
          d(8*i+7 downto 8*i) := seed xor std_logic_vector(to_unsigned(16*k + i, 8));
        end loop;
        return d;
      end function;
    begin
      stim.udp0_rx_data <= data(0); stim.udp0_rx_req <= c(0); stim.udp0_rx_en <= c(1);
      stim.sender_in_ack <= c(2);
      stim.sender_out_data <= data(1); stim.sender_out_req <= c(3); stim.sender_out_en <= c(4);
      stim.udp0_tx_ack <= c(5);
      stim.sender_ether_data <= data(2); stim.sender_ether_req <= c(6); stim.sender_ether_en <= c(7);
      stim.ether_tx_ack <= c(8);
      stim.udp1_rx_data <= data(3); stim.udp1_rx_req <= c(9); stim.udp1_rx_en <= c(10);
      stim.udp1_tx_ack <= c(11);
      stim.snoop_data <= data(4); stim.snoop_req <= c(12); stim.snoop_en <= c(13);
      wait for 1 ns;
      check("UDP0 rx -> sender: data", mon.sender_in_data, data(0));
      check("UDP0 rx -> sender: req", mon.sender_in_req, c(0));
      check("UDP0 rx -> sender: en", mon.sender_in_en, c(1));
      check("UDP0 rx -> sender: ack", mon.udp0_rx_ack, c(2));
      check("sender -> UDP0 tx: data", mon.udp0_tx_data, data(1));
      check("sender -> UDP0 tx: req", mon.udp0_tx_req, c(3));
      check("sender -> UDP0 tx: en", mon.udp0_tx_en, c(4));
      check("sender -> UDP0 tx: ack", mon.sender_out_ack, c(5));
      check("sender -> Ether tx: data", mon.ether_tx_data, data(2));
      check("sender -> Ether tx: req", mon.ether_tx_req, c(6));
      check("sender -> Ether tx: en", mon.ether_tx_en, c(7));
      check("sender -> Ether tx: ack", mon.sender_ether_ack, c(8));
      check("UDP1 loopback: data", mon.udp1_tx_data, data(3));
      check("UDP1 loopback: req", mon.udp1_tx_req, c(9));
      check("UDP1 loopback: en", mon.udp1_tx_en, c(10));
      check("UDP1 loopback: ack", mon.udp1_rx_ack, c(11));
      check("snoop -> receiver: data", mon.receiver_data, data(4));
      check("snoop -> receiver: req", mon.receiver_req, c(12));
      check("snoop -> receiver: en", mon.receiver_en, c(13));
      check("snoop -> ILA", mon.ila_snoop, c(12) & c(13) & data(4));
    end procedure;

    procedure check_resets(name : string; value : std_logic) is
    begin
      check(name & ": xxv sys_reset", mon.xxv_sys_reset, value);
      check(name & ": xxv rx_reset", mon.xxv_rx_reset, value);
      check(name & ": xxv tx_reset", mon.xxv_tx_reset, value);
      check(name & ": e7udpip Reset_n", mon.udpip_reset_n, not value);
      check(name & ": config_memory_wrapper", mon.config_reset, value);
      check(name & ": mff_sender_wrapper", mon.sender_reset, value);
      check(name & ": mff_receiver", mon.receiver_reset, value);
    end procedure;

    procedure check_network(name : string; ip, netmask, gateway, target, mac : std_logic_vector) is
    begin
      check(name & ": ip", mon.my_ip, ip);
      check(name & ": netmask", mon.my_netmask, netmask);
      check(name & ": gateway", mon.my_gateway, gateway);
      check(name & ": target", mon.my_target, target);
      check(name & ": mac", mon.my_mac, mac);
      check(name & ": VIO ip", mon.vio_ip, ip);
      check(name & ": VIO netmask", mon.vio_netmask, netmask);
      check(name & ": VIO gateway", mon.vio_gateway, gateway);
      check(name & ": VIO target", mon.vio_target, target);
      check(name & ": VIO mac", mon.vio_mac, mac);
      check(name & ": source MAC address of MFF", mon.sender_src_mac, mac);
    end procedure;

  begin
    wait for 50 ns; -- before clk_wiz_0 is locked
    check_resets("before locked", '1');
    wait for 150 ns;
    check_resets("after locked", '0');
    check("clk_wiz_0 reset", mon.clk_wiz_reset, '0');

    -- constants
    check("SFP0_TX_DISABLE_B", SFP0_TX_DISABLE_B, '1');
    check("pmod_a", pmod_a, X"00");
    check("UDP port 0", mon.my_port0, X"4000");
    check("UDP port 1", mon.my_port1, X"4001");
    check("gt_loopback", mon.xxv_loopback, "000");
    check("txoutclksel", mon.xxv_txoutclksel, "101");
    check("rxoutclksel", mon.xxv_rxoutclksel, "101");

    -- external pins
    for i in std_logic range '0' to '1' loop
      SYSCLK <= i;
      gt_rxp_in <= i; gt_rxn_in <= not i;
      gt_refclk_p <= i; gt_refclk_n <= not i;
      stim.gt_txp <= i; stim.gt_txn <= not i;
      wait for 1 ns;
      check("SYSCLK", mon.clk_wiz_clk_in1, i);
      check("gt_rxp", mon.gt_rxp, i);
      check("gt_rxn", mon.gt_rxn, not i);
      check("gt_refclk_p", mon.gt_refclk_p, i);
      check("gt_refclk_n", mon.gt_refclk_n, not i);
      check("gt_txp", gt_txp_out, i);
      check("gt_txn", gt_txn_out, not i);
    end loop;

    -- XGMII between e7UDPIP and xxv_ethernet
    stim.xgmii_txd <= X"0123456789ABCDEF"; stim.xgmii_txc <= X"5A";
    stim.xgmii_rxd <= X"FEDCBA9876543210"; stim.xgmii_rxc <= X"C3";
    wait for 1 ns;
    check("xgmii_txd", mon.xgmii_txd, X"0123456789ABCDEF");
    check("xgmii_txc", mon.xgmii_txc, X"5A");
    check("xgmii_rxd", mon.xgmii_rxd, X"FEDCBA9876543210");
    check("xgmii_rxc", mon.xgmii_rxc, X"C3");

    -- UPL paths: only one of the control signals is 1, and then only one is 0
    for i in 0 to 13 loop
      ctrl := (others => '0');
      ctrl(i) := '1';
      check_paths(ctrl, std_logic_vector(to_unsigned(i, 8)));
      check_paths(not ctrl, std_logic_vector(to_unsigned(128 + i, 8)));
    end loop;

    -- network settings: config memory, and override by VIO
    check_network("config memory", CONFIG_IP, CONFIG_NETMASK, CONFIG_GATEWAY, CONFIG_TARGET, CONFIG_MAC);
    stim.vio_override_en <= '1';
    wait for 20 ns;
    check_network("override", OVERRIDE_IP, OVERRIDE_NETMASK, OVERRIDE_GATEWAY, OVERRIDE_TARGET, OVERRIDE_MAC);
    stim.vio_override_en <= '0';
    wait for 20 ns;
    check_network("config memory again", CONFIG_IP, CONFIG_NETMASK, CONFIG_GATEWAY, CONFIG_TARGET, CONFIG_MAC);

    -- wait parameters from VIO
    stim.vio_wait_const <= X"0100";
    stim.vio_measure_wait_const <= X"00FA";
    wait for 1 ns;
    check("wait_const", mon.sender_wait_const, X"0100");
    check("sender_measure_wait_const", mon.sender_measure_wait_const, X"00FA");

    -- tick_counter is incremented at 250MHz (4ns)
    tick := unsigned(mon.sender_tick_counter);
    wait for 400 ns;
    check("tick_counter", mon.sender_tick_counter, std_logic_vector(tick + 100));
    check("tick_counter to ILA", mon.ila_snoop_tick, mon.sender_tick_counter);

    -- mff_receiver to ILA
    check("mff_receiver to ILA", mon.ila_receiver,
          '1' & RECV_DEST_MAC & RECV_SRC_MAC & RECV_ETHER_TYPE & RECV_VERSION & RECV_STEP_ID &
          RECV_DEVICE_ID & RECV_NUM_QUBITS & RECV_NUM_INFO & RECV_PAYLOAD);

    if num_errors = 0 then
      report "TB_PASS tb_top_kr260 (" & integer'image(num_checks) & " checks)";
      stop(0);
    else
      report "TB_FAIL tb_top_kr260 (" & integer'image(num_errors) & " errors / " &
        integer'image(num_checks) & " checks)";
      stop(1);
    end if;
    wait;
  end process;

end architecture sim;
