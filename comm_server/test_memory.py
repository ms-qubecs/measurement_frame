"""Write the memory of top_kr260, read it back, and send it as MFF frames."""

import argparse
import sys

from expr_ctrl import ExprCtrl

MEMORY_WORDS = 128


def num_words(value):
    n = int(value)
    if not 1 <= n <= MEMORY_WORDS:
        raise argparse.ArgumentTypeError(f"must be 1 to {MEMORY_WORDS}")
    return n


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ipaddr', default='10.3.0.240', help='IP address of KR260')
    parser.add_argument('--macaddr', required=True, help='destination MAC address of MFF frames')
    parser.add_argument('--num', type=num_words, default=8,
                        help=f'number of words and frames (1-{MEMORY_WORDS}, default: 8)')
    args = parser.parse_args()

    expr = ExprCtrl(args.ipaddr)
    expr.set_reset()
    expr.set_mac_address(args.macaddr)
    expr.set_config_data(device_id=0, num_qubits=64, round_num=args.num,
                         qubit_id=0, num_info=1, round_unit=0)

    # 0101010101010101, 0202020202020202, ...
    data = [0x0101010101010101 * (i + 1) for i in range(args.num)]
    for addr, expected in enumerate(data):
        expr.write_memory(addr, expected << 64)  # only the upper 64 bits are valid

    num_errors = 0
    for addr, expected in enumerate(data):
        actual = int.from_bytes(expr.read_memory(addr)[:8], "big")
        ok = actual == expected
        num_errors += not ok
        print(f"{addr:3d} {actual:016x} {'OK' if ok else f'NG (expected {expected:016x})'}")

    if num_errors > 0:
        print(f"FAILED: {num_errors} of {args.num} words, no frames are sent")
        return 1

    expr.set_kick()
    print(f"PASSED: {args.num} words, {args.num} frames are requested")
    return 0


if __name__ == "__main__":
    sys.exit(main())
