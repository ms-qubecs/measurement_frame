"""Unit tests of read_record.py. KR260 and record files are not required.

$ python3 -m unittest -v test_read_record
"""

import base64
import json
import os
import tempfile
import unittest

import numpy as np

import read_record
from expr_ctrl import ExprCtrl
from mock_kr260 import MockKR260


class MockExprCtrl(ExprCtrl):
    """Pass the packets to the mock directly, instead of UDP."""

    def __init__(self):
        super().__init__("mock")
        self.mock = MockKR260()

    def send_recv(self, message, num_retries=0):
        response, _ = self.mock.handle(message)
        return response


def expected_vector(bits):
    """Bit vector of MFF: qubit 0 is the MSB of the first byte, and the padding is 0."""
    vector = bytearray((len(bits) + 7) // 8)
    for i, bit in enumerate(bits):
        if bit:
            vector[i // 8] |= 0x80 >> (i % 8)
    return bytes(vector)


class PackBitvectorTest(unittest.TestCase):

    def test_known_values(self):
        for bits, expected in (
                ([1, 0, 0, 0, 0], "80"),
                ([0] * 8 + [1], "0080"),
                ([0] * 12 + [1], "0008"),
                ([0] * 16 + [1], "000080"),
                ([1] * 9, "ff80"),
                # the example in docs/measurement_frame_format.md
                ([1] + [0] * 47 + [1], "80000000000080"),
        ):
            with self.subTest(num_qubits=len(bits)):
                self.assertEqual(bytes(read_record.pack_bitvector(bits)).hex(), expected)

    def test_position_of_each_qubit(self):
        for num_qubits in range(1, 66):
            for qubit in range(num_qubits):
                bits = [0] * num_qubits
                bits[qubit] = 1
                with self.subTest(num_qubits=num_qubits, qubit=qubit):
                    self.assertEqual(bytes(read_record.pack_bitvector(bits)),
                                     expected_vector(bits))


class RecordTest(unittest.TestCase):
    """From a record file to the memory of KR260."""

    NUM_ROUNDS = 3
    NUM_SHOTS = 2

    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.addCleanup(os.chdir, os.getcwd())
        os.chdir(directory.name)
        os.mkdir("record")

    def make_record(self, distance):
        """Write a record file, and return the values as [shot][round][qubit]."""
        num_qubits = 2 * distance - 1
        shape = (self.NUM_SHOTS, self.NUM_ROUNDS, num_qubits)
        values = np.random.default_rng(distance).integers(0, 2, shape, dtype=np.uint8)
        values[:, :, -1] = 1  # the last qubit is in the byte with padding
        data = {
            "record_dataset": {
                "data": base64.b64encode(values.tobytes()).decode(),
                "dtype": "uint8",
                "shape": [self.NUM_SHOTS, self.NUM_ROUNDS * num_qubits],
            },
            "record_info_list": [{"round_index": r, "qubit_index": q}
                                 for r in range(self.NUM_ROUNDS) for q in range(num_qubits)],
        }
        name = f"record/record_dataset_device_d{distance}_r{self.NUM_ROUNDS}_i0.json"
        with open(name, "w") as f:
            json.dump(data, f)
        return values.tolist()

    def check_memory(self, distance, mapping, to_bits):
        values = self.make_record(distance)
        result = read_record.load_record(distance, self.NUM_ROUNDS, 0, 0, self.NUM_SHOTS, mapping)
        expr = MockExprCtrl()
        num_words = read_record.write_records(expr, result)

        # one word for each round, and the payload is from the most significant byte
        expected = [expected_vector(to_bits(qubits)).ljust(8, b"\0")
                    for shot in values for qubits in shot]
        self.assertEqual(num_words, self.NUM_SHOTS * self.NUM_ROUNDS)
        self.assertEqual(expr.mock.memory[:num_words], expected)
        self.assertEqual(expr.mock.memory[num_words], bytes(8))

    def test_without_mapping(self):
        for distance in read_record.valid_code_distance:
            with self.subTest(distance=distance):
                self.check_memory(distance, False, lambda qubits: qubits)

    def test_with_mapping(self):
        for distance in read_record.valid_code_distance:
            def to_physical(qubits):
                bits = [0] * 64
                for physical_qubit, value in zip(read_record.physical_qubit_map[distance], qubits):
                    bits[physical_qubit] = value
                return bits
            with self.subTest(distance=distance):
                self.check_memory(distance, True, to_physical)


if __name__ == "__main__":
    unittest.main()
