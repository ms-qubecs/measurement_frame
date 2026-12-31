"""Write payloads to the memory of top_kr260, read them back, and send them as MFF frames."""

import argparse
import sys

from expr_ctrl import ExprCtrl

MEMORY_WORDS = 262144  # 64 bits each
MAX_PAYLOAD_BYTES = 1000


def make_word(value):
    lower = value & 0xFFFF
    return (lower ^ (value >> 16) << 12).to_bytes(2, "big") + lower.to_bytes(2, "big") * 3


def make_payload(first_word, num_qubits, num_info):
    """Words are the address + 1 repeated in 16 bits: 0001000100010001, 0002000200020002, ...

    The bits over 16 are added to the most significant 4 bits, to distinguish all the words.
    """
    vector_bytes = (num_qubits + 7) // 8
    size = vector_bytes * num_info
    num_words = (size + 7) // 8
    payload = bytearray(b"".join(
        make_word(first_word + i + 1) for i in range(num_words))[:size])
    # padding bits of each vector must be 0
    mask = 0xFF & (0xFF << (vector_bytes * 8 - num_qubits))
    for i in range(num_info):
        payload[(i + 1) * vector_bytes - 1] &= mask
    return bytes(payload)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ipaddr', default='10.3.0.240', help='IP address of KR260')
    parser.add_argument('--macaddr', required=True, help='destination MAC address of MFF frames')
    parser.add_argument('--num', type=int, default=8, help='number of frames (default: 8)')
    parser.add_argument('--num-qubits', type=int, default=64, help='#. of qubits (default: 64)')
    parser.add_argument('--num-info', type=int, default=1, help='#. of information bits (default: 1)')
    parser.add_argument('--debug-tick', action='store_true',
                        help='put the tick counter (250 MHz) in the upper 32 bits of the step ID')
    args = parser.parse_args()

    if min(args.num, args.num_qubits, args.num_info) < 1 or max(args.num_qubits, args.num_info) > 0xFFFF:
        parser.error("--num, --num-qubits and --num-info must be 1 or more, and fit in 16 bits")
    payload_bytes = (args.num_qubits + 7) // 8 * args.num_info
    words_per_frame = (payload_bytes + 7) // 8
    num_words = words_per_frame * args.num
    if payload_bytes > MAX_PAYLOAD_BYTES:
        parser.error(f"the payload is {payload_bytes} bytes (must be up to {MAX_PAYLOAD_BYTES})")
    if num_words > MEMORY_WORDS:
        parser.error(f"{num_words} words are required (must be up to {MEMORY_WORDS})")
    print(f"payload: {payload_bytes} bytes, {words_per_frame} words per frame")

    expr = ExprCtrl(args.ipaddr)
    expr.set_reset()
    expr.set_mac_address(args.macaddr)
    expr.set_config_data(device_id=0, num_qubits=args.num_qubits, round_num=args.num,
                         qubit_id=0, num_info=args.num_info, round_unit=0,
                         debug_tick=args.debug_tick)

    payloads = [make_payload(i * words_per_frame, args.num_qubits, args.num_info) for i in range(args.num)]
    expr.write_frames(payloads)

    num_errors = 0
    memory = b"".join(p.ljust(words_per_frame * 8, b"\0") for p in payloads)
    for addr in range(num_words):
        expected = memory[addr * 8:addr * 8 + 8]
        actual = expr.read_memory(addr)[:8]
        ok = actual == expected
        num_errors += not ok
        print(f"{addr:4d} {actual.hex()} {'OK' if ok else f'NG (expected {expected.hex()})'}")

    if num_errors > 0:
        print(f"FAILED: {num_errors} of {num_words} words, no frames are sent")
        return 1

    expr.set_kick()
    print(f"PASSED: {num_words} words, {args.num} frames are requested")
    return 0


if __name__ == "__main__":
    sys.exit(main())
