# Testbenches for kr260/sources

Self-checking testbenches, one for each module in `kr260/sources`.

## Requirements

- Icarus Verilog (tested with 11.0)
- GHDL (tested with 2.0.0) and Perl, only for `tb_top_kr260`

Vivado is not required.

## Usage

```
$ make -j4                            # run all testbenches
$ make tb_mff_sender                  # run one testbench
$ make tb_mff_sender VCD=1            # dump build/tb_mff_sender.vcd as well
$ make tb_top_kr260 FULL_RESET=1      # without skipping the 3.7M clocks of reset
```

`make` fails if any testbench fails. Logs are stored in `build/*.log`.

## Testbenches

| Testbench | Module under test |
|---|---|
| `tb_resetgen.sv` | `resetgen` |
| `tb_config_memory_wrapper.sv` | `config_memory_wrapper` |
| `tb_dummy_sender_storage.sv` | `dummy_sender_storage` |
| `tb_dummy_sender_frame_fifo.sv` | `dummy_sender_frame_fifo` |
| `tb_ctrl_upl_parser.sv` | `ctrl_upl_parser` |
| `tb_eval_latency_sender.sv` | `eval_latency_sender` |
| `tb_mff_receiver.sv` | `mff_receiver` |
| `tb_mff_sender_etherout.sv` | `mff_sender_etherout` |
| `tb_mff_sender.sv` | `mff_sender` |
| `tb_mff_sender_wrapper.sv` | `mff_sender_wrapper` |
| `tb_top_kr260.sv` | `top_kr260` (`top_kr260_mff_sender.vhd`) |

- `include/`: check macros, UDP control packet driver and Ethernet frame receiver
- `models/`: behavioral models of XPM macros and stubs of the IP cores

## Limitations

- XPM macros and IP cores are replaced by simple models. `dummy_sender_storage` and
  `dummy_sender_frame_fifo` are thin wrappers of XPM, so their testbenches check the
  parameters and connections against the models, not the XPM library itself.
- `top_kr260` is converted to Verilog by GHDL before simulation. The PCS/PMA and the
  UDP/IP core are stubs.
- `USER_LED` is not checked, because the heartbeat counters have no initial value.
