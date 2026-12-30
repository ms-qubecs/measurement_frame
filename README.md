# Measurement Frame Reference

## Overview

This repository provides a reference implementation of the Measurement Frame Format (MFF).

See the following documents for details:
- [Measurement Frame Format specification](docs/measurement_frame_format.md)

## System Setup

The assumed system architecture is shown below.
- `BE` denotes the Quantum Error Correction backend.
- `FE` denotes the Quantum-Classical interface frontend.
- An `FE server` manages and coordinates multiple `FE`s.

Each `FE` sends measured error syndrome data directly to the `BE`
using the Measurement Frame Format (MFF) over Ethernet II (Layer 2).

Control communication between the `BE` and the `FE server`
is also performed over Ethernet II (Layer 2).

Communication between the `FE server` and individual `FE`s
is implementation-defined and is outside the scope of this specification.

```
 +----+                           +--------+    +-----+
 |    |                           |        |    |     |
 |    |<-(control communication)->| FE     |--->|     |
 | BE |                           | server |    | FEs |
 |    |                           |        |    |     |
 |    |                           +--------+    |     |
 |    |                                         |     |
 |    |<-------(measurement frame)--------------|     |
 |    |                                         |     |
 +----+                                         +-----+
```

## Build

```
mkdir -p build && cd build
cmake .. -DCMAKE_BUILD_TYPE=Release
cmake --build . -j
ctest --output-on-failure
```

## Usage

### The example of send/recv error-syndrome

#### Receiver

```
sudo ./ethernet_receiver <interface name>
```

#### Sender

```
sudo ./measurement_frame_sender <interface name> <destination MAC address>
```

#### Reflector

Send back received measurement frames to their source, or to the given MAC address, to evaluate the round-trip latency.

```
sudo ./ethernet_reflector [-v] <interface name> [destination MAC address]
```

## FPGA implementation for KR260

[kr260](kr260/README.md) provides FPGA designs which send measurement frames from the AMD Kria KR260 through 10G Ethernet.

- `top_kr260`: dummy syndrome generator, which sends the data written by UDP control packets
- `top_kr260_mff_eval_latency`: sender for latency evaluation, with variable payload length and interval

See the [Quick Guide](kr260/QUICK_GUIDE.md) ([Japanese](kr260/QUICK_GUIDE.ja.md)) to build and check them on the board, and [KR260 Control Packet Format](docs/kr260_control_packet_format.md) for the control packets.
