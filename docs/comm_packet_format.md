# Communication Packet Format

This document specifies the Ethernet II frames sent from the communication client to the communication server.
The server controls the KR260 according to the received command, using the packets described in
[KR260 Control Packet Format](kr260_control_packet_format.md).

- Sender implementation: `comm_server/comm_client.py`
- Receiver implementation: `comm_server/comm_server.py`

## Frame format

All multi-byte fields use network byte order (big-endian). Offsets and sizes are in bytes.

| Offset | Size | Field | Description |
|---:|---:|---|---|
| 0 | 6 | destination_mac | MAC address of the communication server |
| 6 | 6 | source_mac | MAC address of the communication client |
| 12 | 2 | ethertype | `0x3535` |
| 14 | 2 | version | `0x0001` |
| 16 | 4 | command | See below |
| 20 | - | arguments | Command-specific arguments |

The client pads frames with zeros to 60 bytes, the minimum Ethernet frame length without FCS.
The server does not send any response.
Frames with an unsupported version, an unknown command, or insufficient arguments are ignored.

## Commands

| Command | Name | Client option | Arguments |
|---|---|---|---|
| `0x00000001` | Reset system | `--command=reset` | None |
| `0x00000002` | Set backend | `--command=backend` | backend_mac |
| `0x00000004` | Kick measurement | `--command=kick` | code_distance, number_of_rounds |

### Reset system (`0x00000001`)

Resets the MFF sender (`E10000`) and returns the shot number to 0.

### Set backend (`0x00000002`)

| Offset | Size | Field | Description |
|---:|---:|---|---|
| 20 | 6 | backend_mac | Destination MAC address of MFF frames |

Sets the destination MAC address of the MFF sender (`E10003`).

### Kick measurement (`0x00000004`)

| Offset | Size | Field | Description |
|---:|---:|---|---|
| 20 | 4 | code_distance | Code distance: 3, 5, 7 or 9 (3 is used if 0) |
| 24 | 4 | number_of_rounds | The number of rounds (2 is used if 0) |

The server performs the following steps:

1. Load the record of the current shot number from
   `./record/record_dataset_device_d{code_distance}_r{number_of_rounds}_i0.json`, and increment the shot number
2. Write the record to the memory of the MFF sender, one word for each round (`E10001`)
3. Set the operating parameters (`E10002`) with `device_id=0`, `num_qubits=64`, `num_info=1` and
   `round_num=number_of_rounds`
4. Start transmission (`E10004`)
