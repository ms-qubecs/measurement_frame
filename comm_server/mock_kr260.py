"""Mock of the UDP control interface of top_kr260, to try the scripts without KR260.

It replies to the commands in docs/kr260_control_packet_format.md.
MFF frames are not sent: a kick is only shown on the terminal.
"""

import argparse
import socket
import time

PACKET_BYTES = 32
MEMORY_WORDS = 262144
MAX_PAYLOAD_BYTES = 1000
CLOCK_HZ = 250_000_000
VERSION = bytes([0, 1, 0, 3, 0, 0, 0, 0]) + bytes.fromhex("FFFFFFFF") + bytes(4)  # top_kr260 0.3.0


class MockKR260:

    def __init__(self, bad_addr=None):
        self.bad_addr = bad_addr  # writes to this address are broken
        self.memory = [bytes(8)] * MEMORY_WORDS
        self.dest_mac = bytes(6)
        self.round_num = 0
        self.payload_bytes = 0
        self.counter_start = None  # None while the counter is stopped
        self.counter_value = 0

    def counter(self):
        if self.counter_start is None:
            return self.counter_value
        return (time.monotonic_ns() - self.counter_start) * CLOCK_HZ // 1_000_000_000

    def handle(self, request):
        """Return (response, message). The response is None if nothing is returned."""
        if len(request) != PACKET_BYTES:
            return None, f"ignored: {len(request)} bytes (must be {PACKET_BYTES})"

        command = request[0:3].hex().upper()
        args = bytes(13)
        data = bytes(16)

        if command == "E00000":
            return None, "global reset (no valid response)"
        elif command == "E10000":
            message = "reset the sender"
        elif command == "E10001":
            addr = int.from_bytes(request[4:8], "big") % MEMORY_WORDS
            write = request[11] & 1
            args = request[3:16]
            if write:
                data = request[16:32]
                self.memory[addr] = bytes(8) if addr == self.bad_addr else request[16:24]
                message = f"write memory[{addr}] = {request[16:24].hex()}"
            else:
                data = self.memory[addr] + bytes(8)
                message = f"read memory[{addr}] = {self.memory[addr].hex()}"
        elif command == "E10002":
            debug_tick = request[31] & 1
            data = request[16:28] + bytes([0, 0, 0, debug_tick])
            device_id, num_qubits, self.round_num, _, num_info, _ = (
                int.from_bytes(request[i:i + 2], "big") for i in range(16, 28, 2))
            self.payload_bytes = (num_qubits + 7) // 8 * num_info
            message = (f"set device_id={device_id} num_qubits={num_qubits} "
                       f"round_num={self.round_num} num_info={num_info} debug_tick={debug_tick} "
                       f"(payload: {self.payload_bytes} bytes)")
        elif command == "E10003":
            self.dest_mac = request[16:22]
            data = self.dest_mac + bytes(10)
            message = f"set destination MAC address {self.dest_mac.hex(':')}"
        elif command == "E10004":
            self.counter_start = time.monotonic_ns()
            valid = 1 <= self.payload_bytes <= MAX_PAYLOAD_BYTES
            message = (f"kick: {self.round_num if valid else 0} frames to {self.dest_mac.hex(':')} "
                       f"(not sent by the mock)")
        elif command == "E10005":
            self.counter_value = self.counter()
            self.counter_start = None
            message = "stop the internal counter"
        elif command == "E10006":
            value = self.counter()
            args = bytes(1) + value.to_bytes(8, "big") + bytes(4)
            message = f"get the internal counter value {value}"
        elif command == "E10007":
            data = VERSION
            message = "get the version"
        else:
            return bytes.fromhex("E100FF") + bytes(29), f"undefined command {command}"

        # E1000x -> E1001x
        return request[0:2] + bytes([request[2] | 0x10]) + args + data, message


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--host', default='127.0.0.1', help='address to listen on (default: 127.0.0.1)')
    parser.add_argument('--port', type=int, default=16384, help='UDP port (default: 16384)')
    parser.add_argument('--bad-addr', type=int, choices=range(MEMORY_WORDS), metavar=f'0-{MEMORY_WORDS - 1}',
                        help='break the data written to this memory address, to test error detection')
    args = parser.parse_args()

    mock = MockKR260(args.bad_addr)
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind((args.host, args.port))
        print(f"listening on {args.host}:{args.port} (Ctrl+C to stop)", flush=True)
        try:
            while True:
                request, addr = sock.recvfrom(2048)
                response, message = mock.handle(request)
                print(message, flush=True)
                if response is not None:
                    sock.sendto(response, addr)
        except KeyboardInterrupt:
            print()


if __name__ == "__main__":
    main()
