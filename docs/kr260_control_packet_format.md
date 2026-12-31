# KR260 Control Packet Format

This document specifies the UDP packets used to configure and control the MFF sender circuit on the KR260.

- Receiver implementation: `kr260/sources/ctrl_upl_parser.sv`
- Sender implementation: `comm_server/expr_ctrl.py`

## Common specification

| Item | Value |
|---|---|
| Protocol | UDP |
| Destination port | 16384 (0x4000) |
| Destination IP address | `10.3.0.240` (default value in the RTL) |
| Payload length | Fixed at 32 bytes (both requests and responses) |
| Byte order | Big-endian |

The payload consists of two 16-byte words.

| Offset | Size | Description |
|---:|---:|---|
| 0 | 3 | Command |
| 3 | 13 | Command-specific arguments (unused areas are 0) |
| 16 | 16 | Data (unused areas are 0) |

All offsets and sizes in this document are in bytes. `[a:b]` denotes the range from offset a (inclusive) to offset b (exclusive).

## Commands

| Request | Response | Function |
|---|---|---|
| `E00000` | No valid response | Global reset (currently has no practical effect) |
| `E10000` | `E10010` | Reset the sender |
| `E10001` | `E10011` | Read/write memory |
| `E10002` | `E10012` | Set operating parameters |
| `E10003` | `E10013` | Set the destination MAC address |
| `E10004` | `E10014` | Start transmission (kick) |
| `E10005` | `E10015` | Stop the internal counter |
| `E10006` | `E10016` | Get the internal counter value |
| `E10007` | `E10017` | Get the design ID and the version |
| Others | `E100FF` | Undefined command |

## Set operating parameters (`E10002`)

| Offset | Size | Field | Description |
|---:|---:|---|---|
| 0 | 3 | command | `E1 00 02` |
| 3 | 13 | reserved | 0 |
| 16 | 2 | device_id | Device ID in MFF |
| 18 | 2 | num_qubits | #. of Qubits in MFF |
| 20 | 2 | round_num | Number of frames sent per kick (nothing is sent if 0) |
| 22 | 2 | qubit_id | Not used |
| 24 | 2 | num_info | #. of Information bits in MFF (information bits per qubit) |
| 26 | 2 | round_unit | Not used |
| 28 | 4 | flags | bit 0: `debug_tick`, see [Debug mode](#debug-mode). The other bits are reserved (0) |

In the response, the command is `E10012` and [16:32] contains the configured values. The reserved bits are 0.

Example: `device_id=0, num_qubits=64, round_num=4, num_info=1`

```
Request:  E1 00 02 00 00 00 00 00 00 00 00 00 00 00 00 00
          00 00 00 40 00 04 00 00 00 01 00 00 00 00 00 00
Response: E1 00 12 00 00 00 00 00 00 00 00 00 00 00 00 00
          00 00 00 40 00 04 00 00 00 01 00 00 00 00 00 00
```

The payload length of transmitted frames is `num_info` x ceil(`num_qubits` / 8) bytes, as specified in MFF. It must be 1 to 1000 bytes. Otherwise, nothing is sent by a kick, although the responses are returned as usual.

The parameters `num_qubits`, `num_info`, and `debug_tick` changed during transmission are applied from the next kick.

### Transmitted frames

| Offset | Size | Description |
|---:|---:|---|
| 0 | 36 | MFF header |
| 36 | N | Measurement data payload (N = `num_info` x ceil(`num_qubits` / 8)) |
| 36 + N | | Zeros up to 64 bytes, if the frame is shorter |

The frame length is max(64, 36 + N) bytes, without FCS.

### Debug mode

If `debug_tick` is 1, the step ID (8 bytes from the offset 16) is replaced as follows, to check the time when each frame is sent. The frame length is not changed.

| Offset | Size | Description |
|---:|---:|---|
| 16 | 4 | Lower 32 bits of the tick counter (250 MHz) when the frame starts to be sent, plus 1 cycle |
| 20 | 4 | Lower 32 bits of the step ID |

The lower 32 bits of the tick counter wrap around in about 17.2 seconds. Calculate intervals modulo 2^32.

The tick counter is different from the internal counter read by `E10006`. It always runs, and it is not reset by `E10004` nor stopped by `E10005`.

In `comm_server/expr_ctrl.py`, use `set_config_data(..., debug_tick=True)`.

Use this mode only for debugging. The step ID is not valid as MFF, so do not connect a decoder.

`debug_tick` is set by every `E10002`, so it is cleared by the next `E10002` without the flag. v0.2.0 and earlier ignore the flag, and always return 0 in [28:32] of the response.

## Set the destination MAC address (`E10003`)

| Offset | Size | Field | Description |
|---:|---:|---|---|
| 0 | 3 | command | `E1 00 03` |
| 3 | 13 | reserved | 0 |
| 16 | 6 | target_dest_mac | Destination MAC address of MFF frames |
| 22 | 10 | reserved | 0 |

In the response, the command is `E10013` and [16:22] contains the configured value.

## Read/write memory (`E10001`)

Reads or writes the values sent in the data part of transmitted frames.

| Offset | Size | Field | Description |
|---:|---:|---|---|
| 0 | 3 | command | `E1 00 01` |
| 3 | 1 | reserved | 0 |
| 4 | 4 | memory_addr | Word address (only the lower 18 bits are valid, 0-262143) |
| 8 | 4 | write_flag | 1: write, 0: read (only the least significant bit is valid) |
| 12 | 4 | reserved | 0 |
| 16 | 8 | data | Write data (0 for reads) |
| 24 | 8 | unused | Not stored even if written |

In the response, the command is `E10011`, and the address and write_flag are returned at the same positions. [16:32] contains the following:

- Write: [16:32] of the request is returned as is. This includes [24:32], although it is not stored in the memory.
- Read: [16:24] is the read data. [24:32] is invalid.

Each memory word is 64 bits, and the memory has 262144 words (2 MB). Each kick starts from address 0. A frame uses W = ceil(N / 8) successive words, where N is the payload length in bytes, so the n-th frame (n = 0, 1, ...) is read from the address n x W. The payload is stored from the most significant byte of the first word. If N is not a multiple of 8, the rest of the last word is ignored, and the next frame starts from the next word.

If `num_qubits` is not a multiple of 8, the padding bits in the last byte of each bit vector must be written as 0, as specified in MFF. The sender does not clear them.

Examples with `num_info` = 1:

| `num_qubits` | Qubits of value 1 | Payload | Memory words |
|---:|---|---|---|
| 1 | 0 | `80` | `8000000000000000` |
| 9 | 8 | `00 80` | `0080000000000000` |
| 65 | 0 | `80 00 00 00 00 00 00 00 00` | `8000000000000000`, `0000000000000000` |
| 65 | 1 | `40 00 00 00 00 00 00 00 00` | `4000000000000000`, `0000000000000000` |
| 65 | 64 | `00 00 00 00 00 00 00 00 80` | `0000000000000000`, `8000000000000000` |

For example, with `num_qubits` = 100 and `num_info` = 3, N is 39 bytes and W is 5. The frames use the addresses 0-4, 5-9, 10-14, and so on.

If `round_num` x W exceeds 262144, the address wraps around to 0, and the same data are sent again.

The memory is read when each frame is sent. Do not write the memory during transmission, because the data of the frames not sent yet are changed.

## Commands without arguments

Set [3:32] of the request to 0.

### Reset the sender (`E10000`)

Initializes the sender state and `step_id`. The operating parameters, destination MAC address, and memory contents are retained.

### Start transmission (`E10004`)

Sends `round_num` MFF frames. The internal counter is also reset to 0 and resumes counting. A kick during transmission is ignored, but a response is still returned and the internal counter is still reset to 0.

The internal counter is held at 0 until the response `E10014` has been sent, and starts counting after that, not when the kick is received. The transmission of frames does not wait for the response. Therefore, the counter value is smaller than the time from the kick, by the time taken to send the response.

### Stop the internal counter (`E10005`)

Stops the internal counter. The value is held until the next kick.

### Get the internal counter value (`E10006`)

[4:12] of the response `E10016` contains the 64-bit counter value (number of clock cycles).

### Get the design ID and the version (`E10007`)

[16:32] of the response `E10017` contains the following. This is also supported by the latency evaluation design. Bitstreams older than 0.2.0 return `E100FF`.

| Offset | Size | Field | Description |
|---:|---:|---|---|
| 16 | 2 | design_id | 1: `top_kr260`, 2: `top_kr260_mff_eval_latency` |
| 18 | 3 | version | Major, minor, and patch, 1 byte each |
| 21 | 3 | reserved | 0 |
| 24 | 4 | build_id | Upper 7 hexadecimal digits: git commit. The last digit: 0 if built from the commit, 1 if there were uncommitted changes. `FFFFFFFF` if unknown |
| 28 | 4 | reserved | 0 |

The same build_id is set to USERCODE (UserID) of the bitstream.

### Global reset (`E00000`)

This command currently has no practical effect because its reset output is not connected in the top module. Do not use it, because it does not return a valid response either.

## Configuration procedure

1. Set the destination MAC address (`E10003`)
2. Set the operating parameters (`E10002`)
3. Write the memory (`E10001`), repeating for the required number of words
4. Start transmission (`E10004`)

Example using `comm_server/expr_ctrl.py` (run in the `comm_server` directory):

```python
from expr_ctrl import ExprCtrl

expr = ExprCtrl("10.3.0.240")
expr.set_mac_address("02:00:00:00:00:01")  # change to the MAC address of the receiver
expr.set_config_data(device_id=0, num_qubits=64, round_num=4,
                     qubit_id=0, num_info=1, round_unit=0)
# payloads of 4 frames, num_info * ceil(num_qubits / 8) = 8 bytes each
expr.write_frames([bytes.fromhex("0123456789ABCDEF")] * 4)
expr.set_kick()
```

`pack_bitvector` in `comm_server/read_record.py` makes a bit vector from a list of 0 and 1 for each qubit, starting from the qubit 0. The padding bits are set to 0. It requires NumPy to import.

```python
from read_record import pack_bitvector

# 2 frames of 65 qubits x 1 bit
frames = [[1] + [0] * 64,   # only the qubit 0 is 1:  80 00 00 00 00 00 00 00 00
          [0] * 64 + [1]]   # only the qubit 64 is 1: 00 00 00 00 00 00 00 00 80
expr.set_config_data(device_id=0, num_qubits=65, round_num=len(frames),
                     qubit_id=0, num_info=1, round_unit=0)
expr.write_frames([bytes(pack_bitvector(bits)) for bits in frames])
expr.set_kick()
```

If `num_info` is 2 or more, pack each information bit separately, and concatenate them: `bytes(pack_bitvector(info0) + pack_bitvector(info1))`.

`write_memory`, `read_memory`, and `write_frames` send the same request again, up to 3 times, if there is no response in 3 seconds. The other commands are not retried, because a repeated `E10004` could start the transmission twice.

## Latency evaluation design

In `top_kr260_mff_eval_latency`, only `E10003` affects the transmitted frames. It must be set first, because nothing is sent while the destination MAC address is 0.

The other commands return the responses described above, but have no effect on the frames: transmission is started from the Vivado VIO, not by `E10004`. The memory is not implemented, and reads by `E10001` return 0. The internal counter works, but `E10004` resets it without sending frames.

The first 8 bytes of the payload (the offset 36) are the 64-bit tick counter (250 MHz) when the frame starts to be sent, to measure the latency. `debug_tick` has no effect.

## Parameters not configurable by packets

The following values are set from the Vivado VIO.

- `wait_const`
- `sender_measure_wait_const`: number of wait cycles that determines the interval between frame generations within the same kick
- `network_override_*`: IP address, netmask, gateway, target IP address, and MAC address of the KR260. They replace the default values while `network_override_en` is 1

The source MAC address of MFF frames is the MAC address of the KR260 (`00:1b:1a:ff:ff:00` by default), which is also used for UDP.
