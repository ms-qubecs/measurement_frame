-- Connectivity test of top_kr260_mff_eval_latency. All the components are replaced with
-- the stubs in models/top_kr260_stubs.vhd. Only step ID and the conversion of the VIO
-- outputs are implemented in the top module itself.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.top_kr260_stub_pkg.all;

entity tb_top_kr260_mff_eval_latency is
end entity tb_top_kr260_mff_eval_latency;

architecture sim of tb_top_kr260_mff_eval_latency is

  constant DEST_ADDR : std_logic_vector(47 downto 0) := X"0200000000A1";

  signal SFP0_TX_DISABLE_B : std_logic;
  signal pmod_a            : std_logic_vector(7 downto 0);

begin

  dut : entity work.top_kr260_mff_eval_latency
    port map(
      gt_rxp_in => '0', gt_rxn_in => '1', gt_txp_out => open, gt_txn_out => open,
      SFP0_TX_DISABLE_B => SFP0_TX_DISABLE_B,
      gt_refclk_p => '0', gt_refclk_n => '1', SYSCLK => '0',
      USER_LED => open, -- not checked: the counters have no initial values
      pmod_a => pmod_a
      );

  process
    variable num_checks, num_errors : integer := 0;
    variable tick : unsigned(63 downto 0);
    variable ctrl : std_logic_vector(13 downto 0);

    procedure check(name : string; actual, expected : std_logic_vector) is
    begin
      num_checks := num_checks + 1;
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

    procedure check_resets(name : string; value : std_logic) is
    begin
      check(name & ": xxv sys_reset", mon.xxv_sys_reset, value);
      check(name & ": e7udpip Reset_n", mon.udpip_reset_n, not value);
      check(name & ": config_memory_wrapper", mon.config_reset, value);
      check(name & ": eval_latency_sender", mon.eval_reset, value);
      check(name & ": ctrl_upl_parser", mon.parser_reset, value);
      check(name & ": mff_receiver", mon.receiver_reset, value);
    end procedure;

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
      stim.sender_out_data <= data(4); stim.sender_out_req <= c(11); stim.sender_out_en <= c(12);
      stim.udp0_tx_ack <= c(13);
      stim.udp1_rx_data <= data(1); stim.udp1_rx_req <= c(3); stim.udp1_rx_en <= c(4);
      stim.udp1_tx_ack <= c(5);
      stim.sender_ether_data <= data(2); stim.sender_ether_req <= c(6); stim.sender_ether_en <= c(7);
      stim.ether_tx_ack <= c(8);
      stim.snoop_data <= data(3); stim.snoop_req <= c(9); stim.snoop_en <= c(10);
      wait for 1 ns;
      check("UDP0 rx -> parser: data", mon.sender_in_data, data(0));
      check("UDP0 rx -> parser: req", mon.sender_in_req, c(0));
      check("UDP0 rx -> parser: en", mon.sender_in_en, c(1));
      check("UDP0 rx -> parser: ack", mon.udp0_rx_ack, c(2));
      check("parser -> UDP0 tx: data", mon.udp0_tx_data, data(4));
      check("parser -> UDP0 tx: req", mon.udp0_tx_req, c(11));
      check("parser -> UDP0 tx: en", mon.udp0_tx_en, c(12));
      check("parser -> UDP0 tx: ack", mon.sender_out_ack, c(13));
      check("UDP1 loopback: data", mon.udp1_tx_data, data(1));
      check("UDP1 loopback: req", mon.udp1_tx_req, c(3));
      check("UDP1 loopback: en", mon.udp1_tx_en, c(4));
      check("UDP1 loopback: ack", mon.udp1_rx_ack, c(5));
      check("sender -> Ether tx: data", mon.ether_tx_data, data(2));
      check("sender -> Ether tx: req", mon.ether_tx_req, c(6));
      check("sender -> Ether tx: en", mon.ether_tx_en, c(7));
      check("sender -> Ether tx: ack", mon.eval_ether_ack, c(8));
      check("snoop -> receiver: data", mon.receiver_data, data(3));
      check("snoop -> receiver: req", mon.receiver_req, c(9));
      check("snoop -> receiver: en", mon.receiver_en, c(10));
      check("snoop -> ILA", mon.ila_snoop, c(9) & c(10) & data(3));
    end procedure;

    -- enable: '0' if the destination MAC address is not set yet
    procedure check_vio(bytes, value : std_logic_vector(15 downto 0); enable : std_logic := '1') is
    begin
      stim.vio_wait_const <= bytes;        -- probe_out0
      stim.vio_measure_wait_const <= value; -- probe_out1
      wait for 1 ns;
      check("num_of_bytes", mon.eval_num_of_bytes, X"0000" & bytes);
      check("num_qubits", mon.eval_num_qubits, "0000000000000" & bytes & "000");
      check("kick", mon.eval_kick, value(15) and enable);
      check("repeat_run", mon.eval_repeat_run, value(14) and enable);
      check("gap_value", mon.eval_gap_value, X"0000" & "00" & value(13 downto 0));
    end procedure;

  begin
    wait for 50 ns; -- before clk_wiz_0 is locked
    check_resets("before locked", '1');
    wait for 150 ns;
    check_resets("after locked", '0');

    -- constants
    check("SFP0_TX_DISABLE_B", SFP0_TX_DISABLE_B, '1');
    check("pmod_a", pmod_a, X"00");
    check("design ID", mon.parser_design_id, X"0002");
    check("memory_din", mon.parser_memory_din, X"00000000000000000000000000000000");
    check("ether_type", mon.eval_ether_type, X"3434");
    check("mff_version", mon.eval_mff_version, X"0002");
    check("device_id", mon.eval_device_id, X"00000000");
    check("num_info", mon.eval_num_info, X"00000001");

    -- nothing is sent while the destination MAC address is 0
    check("destination_addr after reset", mon.eval_destination_addr, X"000000000000");
    check_vio(X"0020", X"FFFF", '0');
    stim.vio_measure_wait_const <= X"00FA";
    stim.target_dest_mac <= DEST_ADDR;
    wait for 1 ns;
    check("destination_addr", mon.eval_destination_addr, DEST_ADDR);

    -- control by VIO
    check_vio(X"0020", X"00FA"); -- initial values of vio_0. nothing is sent
    check_vio(X"05B8", X"8000");
    check_vio(X"FFFF", X"4001");
    check_vio(X"0018", X"3FFF");
    for i in 0 to 47 loop
      stim.target_dest_mac <= (others => '0');
      stim.target_dest_mac(i) <= '1';
      check_vio(X"0020", X"C000");
    end loop;
    stim.target_dest_mac <= DEST_ADDR;

    -- step ID is incremented once for each frame, also with a 1-cycle gap
    check("step ID after reset", mon.eval_step_id, X"0000000000000000");
    for i in 1 to 5 loop
      stim.sender_ether_en <= '1';
      wait for 5 * 4 ns;
      check("step ID", mon.eval_step_id, std_logic_vector(to_unsigned(i, 64)));
      stim.sender_ether_en <= '0';
      wait for 4 ns;
      check("step ID after frame", mon.eval_step_id, std_logic_vector(to_unsigned(i, 64)));
    end loop;

    -- UPL paths: only one of the control signals is 1, and then only one is 0
    for i in 0 to 13 loop
      ctrl := (others => '0');
      ctrl(i) := '1';
      check_paths(ctrl, std_logic_vector(to_unsigned(i, 8)));
      check_paths(not ctrl, std_logic_vector(to_unsigned(128 + i, 8)));
    end loop;

    -- network settings: config memory, and override by VIO
    check("config memory: ip", mon.my_ip, CONFIG_IP);
    check("config memory: mac", mon.my_mac, CONFIG_MAC);
    check("config memory: source_addr", mon.eval_source_addr, CONFIG_MAC);
    stim.vio_override_en <= '1';
    wait for 20 ns;
    check("override: ip", mon.my_ip, OVERRIDE_IP);
    check("override: netmask", mon.my_netmask, OVERRIDE_NETMASK);
    check("override: gateway", mon.my_gateway, OVERRIDE_GATEWAY);
    check("override: target", mon.my_target, OVERRIDE_TARGET);
    check("override: mac", mon.my_mac, OVERRIDE_MAC);
    check("override: source_addr", mon.eval_source_addr, OVERRIDE_MAC);

    -- tick_counter is incremented at 250MHz (4ns)
    tick := unsigned(mon.eval_tick_counter);
    wait for 400 ns;
    check("tick_counter", mon.eval_tick_counter, std_logic_vector(tick + 100));
    check("tick_counter to ILA", mon.ila_snoop_tick, mon.eval_tick_counter);

    -- mff_receiver to ILA
    check("mff_receiver to ILA", mon.ila_receiver,
          '1' & RECV_DEST_MAC & RECV_SRC_MAC & RECV_ETHER_TYPE & RECV_VERSION & RECV_STEP_ID &
          RECV_DEVICE_ID & RECV_NUM_QUBITS & RECV_NUM_INFO & RECV_PAYLOAD);

    if num_errors = 0 then
      report "TB_PASS tb_top_kr260_mff_eval_latency (" & integer'image(num_checks) & " checks)";
      stop(0);
    else
      report "TB_FAIL tb_top_kr260_mff_eval_latency (" & integer'image(num_errors) & " errors / " &
        integer'image(num_checks) & " checks)";
      stop(1);
    end if;
    wait;
  end process;

end architecture sim;
