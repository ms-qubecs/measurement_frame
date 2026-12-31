"""Check that all the address bits of the memory of KR260 (top_kr260) are valid.

Different values are written to the address 0, 2^n, and the last address, and read back.
The contents of these addresses are overwritten. No frames are sent.
"""

import argparse
import sys

from expr_ctrl import ExprCtrl
from test_memory import MEMORY_WORDS


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ipaddr', default='10.3.0.240', help='IP address of KR260')
    args = parser.parse_args()

    addrs = [0] + [1 << i for i in range((MEMORY_WORDS - 1).bit_length())] + [MEMORY_WORDS - 1]
    # write all the values before reading, to find writes to wrong addresses
    values = {addr: 0xA5A5_0000_0000_0000 + addr for addr in addrs}

    expr = ExprCtrl(args.ipaddr)
    for addr, value in values.items():
        expr.write_memory(addr, value << 64)

    num_errors = 0
    for addr, value in values.items():
        actual = int.from_bytes(expr.read_memory(addr)[:8], "big")
        ok = actual == value
        num_errors += not ok
        print(f"{addr:6d} {actual:016x} " + ("OK" if ok else f"NG (expected {value:016x})"))

    if num_errors > 0:
        print(f"FAILED: {num_errors} of {len(addrs)} addresses")
        return 1
    print(f"PASSED: {len(addrs)} addresses")
    return 0


if __name__ == "__main__":
    sys.exit(main())
