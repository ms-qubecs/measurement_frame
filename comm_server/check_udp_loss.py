"""Count the control packets without a response, to find the cause of timeouts.

No frames are sent. The following cases are compared, without changing the memory:
  version, new socket : E10007 with a new socket for each request
  memory, new socket  : E10001 (read) with a new socket for each request, as expr_ctrl.py
  memory, same socket : E10001 (read) with a single socket

With --write, E10001 (write) is used to find which of the request and the response is lost:
the address is read after a timeout, to check whether the value was written.
The memory is overwritten.
"""

import argparse
import socket
import time

PORT = 16384
MEMORY_WORDS = 262144


def make_request(command, addr):
    if command == "version":
        return bytes.fromhex("E10007") + bytes(29)
    return bytes.fromhex("E1000100") + addr.to_bytes(4, "big") + bytes(24)


def write_request(addr, value):
    return (bytes.fromhex("E1000100") + addr.to_bytes(4, "big") + (1).to_bytes(4, "big") + bytes(4)
            + value.to_bytes(8, "big") + bytes(8))


def is_response(command, addr, data):
    if command == "version":
        return data[:3] == bytes.fromhex("E10017")
    return data[:8] == bytes.fromhex("E1001100") + addr.to_bytes(4, "big")


def open_socket(timeout):
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.settimeout(timeout)
    return sock


def run(host, command, new_socket, num, timeout):
    print(f"{command}, {'new' if new_socket else 'same'} socket: {num} requests", flush=True)
    start = time.monotonic()
    lost = wrong = 0
    sock = open_socket(timeout)
    for i in range(num):
        if new_socket:
            sock.close()
            sock = open_socket(timeout)
        addr = i % MEMORY_WORDS
        problem = None
        try:
            sock.sendto(make_request(command, addr), (host, PORT))
            data = sock.recv(4096)
            if not is_response(command, addr, data):
                problem = "wrong response " + data[:16].hex()
                wrong += 1
        except socket.timeout:
            problem = "no response"
            lost += 1
        except OSError as error:
            problem = f"error by the PC: {error}"
            lost += 1
        if problem:
            port = sock.getsockname()[1]
            now = time.strftime("%H:%M:%S")
            print(f"  {now} request {i} ({time.monotonic() - start:.2f} s), port {port}: {problem}", flush=True)
            sock.close()  # not to receive a late response as the next one
            sock = open_socket(timeout)
    sock.close()
    print(f"  no response: {lost}, wrong response: {wrong}, {time.monotonic() - start:.1f} s", flush=True)


def read_word(host, addr, timeout):
    """Read a word with retries. Return None if there is no response."""
    for _ in range(10):
        with open_socket(timeout) as sock:
            try:
                sock.sendto(make_request("memory", addr), (host, PORT))
                data = sock.recv(4096)
                if is_response("memory", addr, data):
                    return int.from_bytes(data[16:24], "big")
            except OSError:
                pass
    return None


def run_write(host, num, timeout):
    print(f"write, new socket: {num} requests", flush=True)
    start = time.monotonic()
    base = time.time_ns() & 0xFFFFFFFF00000000  # different from the values of the previous run
    lost = {"request": 0, "response": 0, "unknown": 0}
    for i in range(num):
        addr, value = i % MEMORY_WORDS, base + i
        with open_socket(timeout) as sock:
            try:
                sock.sendto(write_request(addr, value), (host, PORT))
                sock.recv(4096)
                continue
            except OSError:
                port = sock.getsockname()[1]
        actual = read_word(host, addr, timeout)
        kind = "unknown" if actual is None else "response" if actual == value else "request"
        lost[kind] += 1
        print(f"  {time.strftime('%H:%M:%S')} request {i}, port {port}: the {kind} is lost", flush=True)
    print(f"  lost: {lost}, {time.monotonic() - start:.1f} s", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--ipaddr', default='10.3.0.240', help='IP address of KR260')
    parser.add_argument('--num', type=int, default=500000, help='number of requests of each case (default: 500000)')
    parser.add_argument('--timeout', type=float, default=1.0, help='seconds to wait for a response (default: 1)')
    parser.add_argument('--write', action='store_true', help='find which of the request and the response is lost')
    args = parser.parse_args()

    if args.write:
        run_write(args.ipaddr, args.num, args.timeout)
        return

    run(args.ipaddr, "version", True, args.num, args.timeout)
    run(args.ipaddr, "memory", True, args.num, args.timeout)
    run(args.ipaddr, "memory", False, args.num, args.timeout)


if __name__ == "__main__":
    main()
