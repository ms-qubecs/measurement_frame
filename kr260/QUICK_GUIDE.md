# KR260 Quick Guide

Copy and paste the commands from top to bottom. The first half checks the sender design `top_kr260`, and the second half checks the latency evaluation design `top_kr260_mff_eval_latency`.

- **Terminal A**: for running commands
- **Terminal B**: for tcpdump (press Ctrl+C to stop it)
- **Tcl Console**: the Tcl Console at the bottom of the Vivado GUI

Requirements: Vivado 2024.2.2, Ruby, Python 3, tcpdump, CMake and a C/C++ compiler (for step 3.5), a PC with a 10G NIC, an SFP+ cable, and a JTAG (USB) connection.
If Vivado and the 10G NIC are on different PCs, run only step 1 and the Tcl Console commands on the Vivado PC.

## 0. Preparation

Run this in **both terminals A and B**, from the top directory of the repository. Change `NIC` to the name of your 10G NIC.

```bash
export NIC=enp1s0
export KR260_IP=10.3.0.240
export NIC_MAC=$(cat /sys/class/net/$NIC/address)
echo "$NIC $NIC_MAC $KR260_IP"
```

If the NIC has no address in `10.0.0.0/8`, set one (terminal A). Beware of overlapping routes if the PC already uses `10.0.0.0/8` for something else.

```bash
sudo ip addr add 10.0.0.219/8 dev $NIC
sudo ip link set $NIC up
```

### Try the scripts without KR260 (optional)

`comm_server/mock_kr260.py` replies to the control packets in place of `top_kr260`. Use it to check the scripts and the Python environment before using the board.

Start the mock in terminal B.

```bash
(cd comm_server && python3 mock_kr260.py)
```

Run the memory test for the mock in terminal A.

```bash
(cd comm_server && python3 test_memory.py --ipaddr 127.0.0.1 --macaddr $NIC_MAC)
```

Expected: all 8 lines show `OK`, `PASSED` is shown at the end, and `kick: 8 frames` is shown in terminal B. The mock does not send MFF frames, so nothing is captured by tcpdump.

To check that errors are detected, stop the mock with Ctrl+C, start it as follows, and run the same test again. Address 3 becomes `NG`, and `FAILED` is shown.

```bash
(cd comm_server && python3 mock_kr260.py --bad-addr 3)
```

Stop the mock with Ctrl+C when finished.

## 1. Build (terminal A)

The netlist of the UDP IP is not included in git. Put it in `kr260/lib/`, and then check it. `OK` is expected.

```bash
(cd kr260/lib && md5sum -c *.md5)
```

To run the simulation tests (optional; `iverilog` and `ghdl` are required). `all testbenches passed` is expected.

```bash
(cd kr260 && make test)
```

Build the two designs. The git commit is embedded in the bitstreams, so commit the changes before building.

```bash
(cd kr260 && make && make eval_latency)
```

Check the timing. Both WNS and WHS must be 0 or more.

```bash
grep -m1 -A2 "WNS(ns)" kr260/prj/top_kr260.runs/impl_1/*_timing_summary_routed.rpt
grep -m1 -A2 "WNS(ns)" kr260/prj_eval_latency/prj_eval_latency.runs/impl_1/*_timing_summary_routed.rpt
```

The build ID is in the header of the bitstream, as `UserID`. The first 7 digits are the commit, and the last digit is 1 if there were uncommitted changes.

```bash
head -c 200 kr260/prj/top_kr260.runs/impl_1/top_kr260.bit | strings | head -4
```

## 2. Check `top_kr260`

### 2.1 Program the device (Tcl Console)

Change the path in the first line to your `kr260` directory.

```tcl
cd /path/to/measurement_frame/kr260
open_hw_manager
connect_hw_server -allow_non_jtag
open_hw_target
set dev [lindex [get_hw_devices xck26*] 0]
current_hw_device $dev
set_property PROGRAM.FILE prj/top_kr260.runs/impl_1/top_kr260.bit $dev
set_property PROBES.FILE prj/top_kr260.runs/impl_1/top_kr260.ltx $dev
set_property FULL_PROBES.FILE prj/top_kr260.runs/impl_1/top_kr260.ltx $dev
program_hw_devices $dev
refresh_hw_device $dev
```

Expected: `USER_LED[0]` blinks at about 15 Hz, and `USER_LED[1]` at about 6 Hz.

### 2.2 Connectivity (terminal A)

```bash
ping -c 4 $KR260_IP
```

Expected: replies are received.

Check the design and the version.

```bash
(cd comm_server && python3 show_version.py --ipaddr $KR260_IP)
```

Expected: the design is `top_kr260`, and the build ID is the commit used for the build.

### 2.3 Control and transmission

Start capturing in terminal B.

```bash
sudo tcpdump -i $NIC -e -nn -xx -c 8 ether proto 0x3434
```

In terminal A, write 8 words, read them back and compare them, and then send 8 frames.

```bash
(cd comm_server && python3 test_memory.py --ipaddr $KR260_IP --macaddr $NIC_MAC)
```

Expected:

- Terminal A: all 8 lines show `OK`, and `PASSED` is shown at the end
- Terminal B: 8 frames are shown and tcpdump stops by itself. The length is 64, and the contents are as follows

| Offset (bytes) | Field | Expected value |
|---|---|---|
| `0x00` | Destination MAC | `$NIC_MAC` |
| `0x06` | Source MAC | `001b 1aff ff00` |
| `0x0c` | EtherType, Version | `3434 0002` |
| `0x10` | Step ID | 0 to 7, consecutive |
| `0x18` | Device ID, Qubits | 0, `0x40` |
| `0x20` | Info bits | 1 |
| `0x24` | Data | `0001 0001 0001 0001`, `0002 0002 0002 0002`, ..., `0008 0008 0008 0008` in this order |
| `0x2c` | Padding | 0 |

To check the interval of the frames, run the same command with `--debug-tick`. The 4 bytes from `0x10` become a tick counter (250 MHz), which increases by 255 (`0xff`) per frame, and the 4 bytes from `0x14` are the step ID.

To check a payload which is not a multiple of 8 bytes (39 bytes), add `--num-qubits 100 --num-info 3`. The length is 75.

To check the longest payload (1000 bytes), replace the command with this, and change `-c 8` of tcpdump to `-c 32`. The length is 1036.

```bash
(cd comm_server && python3 test_memory.py --ipaddr $KR260_IP --macaddr $NIC_MAC --num-qubits 8000 --num 32 | tail -3)
```

If there is no response in 3 seconds, reading or writing the memory is retried up to 3 times. `Timeout` and `Retry 1/3` are not a problem if `PASSED` is shown at the end.

If some frames are not captured by tcpdump, increase the interval of the frames by `sender_measure_wait_const` of the VIO. The interval is (value + 5) x 4 ns: about 1.02 us for the default value `00FA`, and about 16 us for `0FA0`. For example, a receiver with 1 GbE cannot keep up with 1000-byte payloads at the default interval. Run the following in the Tcl Console, and send the frames again.

```tcl
set p [get_hw_probes sender_measure_wait_const -of_objects [get_hw_vios]]
set_property OUTPUT_VALUE_RADIX HEX $p
set_property OUTPUT_VALUE 0FA0 $p
commit_hw_vio $p
```

Set it back to `00FA` when finished. Programming the bitstream again also restores the default.

## 3. Check `top_kr260_mff_eval_latency`

### 3.1 Program the device (Tcl Console)

Continue from step 2.1.

```tcl
set dev [current_hw_device]
set_property PROGRAM.FILE prj_eval_latency/prj_eval_latency.runs/impl_1/top_kr260_mff_eval_latency.bit $dev
set_property PROBES.FILE prj_eval_latency/prj_eval_latency.runs/impl_1/top_kr260_mff_eval_latency.ltx $dev
set_property FULL_PROBES.FILE prj_eval_latency/prj_eval_latency.runs/impl_1/top_kr260_mff_eval_latency.ltx $dev
program_hw_devices $dev
refresh_hw_device $dev
```

Define commands to control the VIO.

```tcl
proc vio {name value} {
    set p [get_hw_probes $name -of_objects [get_hw_vios]]
    set_property OUTPUT_VALUE_RADIX HEX $p
    set_property OUTPUT_VALUE $value $p
    commit_hw_vio $p
}
proc kick {} { vio vio_sender_ctrl 80FA; vio vio_sender_ctrl 00FA }
```

### 3.2 Set the destination MAC address (terminal A)

This is required each time the device is programmed. Nothing is sent until it is set.

```bash
ping -c 4 $KR260_IP
(cd comm_server && python3 -c 'import os; from expr_ctrl import ExprCtrl; ExprCtrl(os.environ["KR260_IP"]).set_mac_address(os.environ["NIC_MAC"])')
```

Expected: ping gets replies, and the second command prints nothing.

Check the design and the version.

```bash
(cd comm_server && python3 show_version.py --ipaddr $KR260_IP)
```

Expected: the design is `top_kr260_mff_eval_latency`.

### 3.3 Single transmission

Terminal B:

```bash
sudo tcpdump -i $NIC -e -nn -xx -c 2 ether proto 0x3434
```

Tcl Console (one frame with a 32-byte payload, and one with a 38-byte payload):

```tcl
vio vio_num_of_bytes 0020
kick
vio vio_num_of_bytes 0026
kick
vio vio_num_of_bytes 0020
```

Expected:

| Frame | Length | Step ID (`0x10`) | Qubits (`0x1c`) |
|---|---|---|---|
| 1st | 68 | 0 | `0x100` |
| 2nd | 74 | 1 | `0x130` |

The tick counter is the 8 bytes from `0x24`, and the rest is 0.

### 3.4 Continuous transmission

Terminal B:

```bash
sudo tcpdump -i $NIC -e -nn -xx -c 20 ether proto 0x3434
```

Start sending from the Tcl Console.

```tcl
vio vio_sender_ctrl 7FFF
```

Expected: the step IDs are consecutive, and the tick counter increases by 16392 (`0x4008`, about 65.6 us) per frame.

**`-c 20` stops only tcpdump. The KR260 keeps sending.** Be sure to stop it from the Tcl Console.

```tcl
vio vio_sender_ctrl 00FA
```

Check in terminal B that it has stopped. `0 packets captured` is expected.

```bash
sudo timeout 3 tcpdump -i $NIC -e -nn ether proto 0x3434
```

Meaning of `vio_sender_ctrl`:

| Bits | Meaning |
|---|---|
| 15 | A frame is sent when this changes from 0 to 1 |
| 14 | Frames are sent continuously while this is 1 |
| 13:0 | Interval of continuous transmission (`gap_value`). With a 32-byte payload, the period is `gap_value` + 9 cycles (1 cycle = 4 ns) |

### 3.5 Round-trip latency

The PC sends the frame back, and the ILA records it with the tick counter at the reception. The latency is the difference from the tick counter in the frame. It includes the processing time of the PC.

Build the reflector in terminal A.

```bash
cmake -S . -B build && cmake --build build -j --target ethernet_reflector
```

Start it in terminal B. It sends back each MFF frame to its source, changing only the MAC addresses.

```bash
sudo ./build/ethernet_reflector -v $NIC
```

Wait for a returned frame with the ILA (Tcl Console).

```tcl
set ila [get_hw_ilas -of_objects [current_hw_device] -filter {CELL_NAME =~ "*ila_ether_snoop_i*"}]
set_property CONTROL.TRIGGER_POSITION 16 $ila
set_property TRIGGER_COMPARE_VALUE eq128'hXXXX3434XXXXXXXXXXXXXXXXXXXXXXXX [get_hw_probes pEther_Snoop_Data -of_objects $ila]
run_hw_ila $ila
```

Send a frame, and show the waveform (Tcl Console).

```tcl
kick
wait_on_hw_ila -timeout 1 $ila
display_hw_ila_data [upload_hw_ila_data $ila]
```

Expected: terminal B shows a line with `length:68`, and the ILA is triggered.

Read these values in the waveform. The trigger is at the 2nd beat of the frame (`pEther_Snoop_Enable` is 1 during the frame).

| Value | Where to read |
|---|---|
| `rx` | `tick_counter` at the 1st beat |
| `tx` | `pEther_Snoop_Data[47:0]` at the 3rd beat, followed by `[127:112]` at the 4th beat (64 bits in total) |

Put the values into the `0x0`s, and calculate the latency (terminal A).

```bash
python3 -c 'rx, tx = 0x0, 0x0; print((rx - tx) * 4, "ns")'
```

Stop the reflector with Ctrl+C. Remove `-v` for evaluation, because printing delays the following frames.

## Troubleshooting

| Symptom | What to check |
|---|---|
| The LEDs do not blink | Errors in programming, SYSCLK |
| No reply to ping | SFP+ connection, `ip addr show $NIC`, `ip neigh show $KR260_IP` |
| `UnboundLocalError` after `Timeout` | The KR260 is not replying (even after 3 retries, for reading or writing the memory). Check ping, `$KR260_IP`, and the firewall of the PC |
| Control works, but no frames are captured | `$NIC` given to tcpdump, and `$NIC_MAC`. For the latency evaluation design, whether step 3.2 was run after programming |
| Some frames are not captured | The speed of the receiver. Increase the interval by `sender_measure_wait_const`, as in 2.3 |
| The VIO or the ILA is not found | Whether the `.ltx` is from the same build as the `.bit` |
| The ILA is not triggered in 3.5 | Whether the reflector shows the frame. If so, whether the source MAC of the frame is `001b 1aff ff00` in tcpdump |

See [KR260 Control Packet Format](../docs/kr260_control_packet_format.md) and [Measurement Frame Format](../docs/measurement_frame_format.md) for details of the packets.
