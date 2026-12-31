import socket
import struct

import argparse

DESIGN_NAMES = {
    1: "top_kr260",
    2: "top_kr260_mff_eval_latency",
}

MEMORY_RETRIES = 3 # for reading and writing the memory

class ExprCtrl:

    def __init__(self, host):
        self.host = host
        self.port = 16384
    
    def send_recv(self, message, num_retries=0):
        """Send message and return the response.

        If there is no response, message is sent again up to num_retries times.
        Use num_retries only for commands which can be repeated safely (not for a kick).
        """
        for i in range(num_retries + 1):
            if i > 0:
                print(f"Retry {i}/{num_retries}")
            # a new socket for each try, not to receive a late response to another request
            sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            sock.settimeout(3.0)
            #print("TX:", message.hex(" "))
            try:
                sock.sendto(message, (self.host, self.port))
                data, addr = sock.recvfrom(4096)
                #print(f"Received from {addr}")
                #print("RX:", data.hex(" "))
                break
            except socket.timeout:
                print("Timeout")
            finally:
                sock.close()

        return data

    def set_kick(self):
        word0 = (0xE10004 << 104).to_bytes(16, "big")
        word1 = bytes(16)      # dummy
        message = word0 + word1
        self.send_recv(message)

    def set_reset(self):
        word0 = (0xE10000 << 104).to_bytes(16, "big")
        word1 = bytes(16)      # dummy
        message = word0 + word1
        self.send_recv(message)

    def set_mac_address(self, target_mac):
        mac_bytes = bytes.fromhex(target_mac.replace(":", ""))
        self.set_mac_address_prim(mac_bytes)

    def set_mac_address_prim(self, mac_bytes):
        command_word = bytes.fromhex("E10003") + bytes(13)
        data_word = mac_bytes + bytes(10)
        message = command_word + data_word
        self.send_recv(message)

    def get_version(self):
        """Return the design and the version as a dict, or None if E10007 is not supported."""
        data = self.send_recv(bytes.fromhex("E10007") + bytes(29))
        if data[0:3] != bytes.fromhex("E10017"):
            return None
        design_id, major, minor, patch = struct.unpack(">H3B", data[16:21])
        return {
            "design": DESIGN_NAMES.get(design_id, f"unknown ({design_id})"),
            "version": f"{major}.{minor}.{patch}",
            "build_id": data[24:28].hex(),
        }

    def write_memory(self, addr, data):
        word0 = 0
        word0 |= 0xE10001 << 104      # command
        word0 |= addr << 64           # memory_addr
        word0 |= 1 << 32              # write flag
        message = (word0.to_bytes(16, "big") + data.to_bytes(16, "big"))
        self.send_recv(message, MEMORY_RETRIES)

    def read_memory(self, addr):
        word0 = 0
        word0 |= 0xE10001 << 104      # command
        word0 |= addr << 64           # memory_addr
        # bit32 = 0 → Read
        word1 = 0                     # ダミー
        message = (
            word0.to_bytes(16, "big") +
            word1.to_bytes(16, "big")
        )
        data = self.send_recv(message, MEMORY_RETRIES)
        return data[16:32]
    
    def write_frames(self, payloads):
        """Write payloads (list of bytes) of successive frames from the address 0.

        Each frame starts from a word boundary, as mff_sender reads. All the payloads
        must have the same length, num_info * ceil(num_qubits / 8) bytes (1-1000).
        """
        addr = 0
        for payload in payloads:
            for i in range(0, len(payload), 8):
                word = payload[i:i+8].ljust(16, b"\0")  # only the upper 64 bits are valid
                self.write_memory(addr, int.from_bytes(word, "big"))
                addr += 1

    def set_config_data(self,
                        device_id,
                        num_qubits,
                        round_num,
                        qubit_id,
                        num_info,
                        round_unit,
                        debug_tick=False):
        """Set the operating parameters.

        debug_tick replaces the upper 32 bits of the step ID with the tick counter (250 MHz).
        Use it only for debugging, because the step ID is not valid as MFF.
        """
        word0 = (0xE10002 << 104).to_bytes(16, "big")
        word1 = struct.pack(
            ">6HI",       # 6個のuint16 + uint32
            device_id,    # device_id
            num_qubits,   # num_qubits
            round_num,    # round_num
            qubit_id,     # qubit_id
            num_info,     # num_info
            round_unit,   # round_unit
            int(debug_tick) # flags (bit 0: debug_tick)
        )
        message = word0 + word1
        data = self.send_recv(message)
        if debug_tick and data[31] & 1 == 0:
            raise RuntimeError("debug_tick is not supported by this design (0.3.0 or later is required)")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument('--ipaddr', default='10.3.0.240')
    parser.add_argument('--macaddr', default='7c:83:34:b9:b1:f2')
    
    args = parser.parse_args()
    
    expr = ExprCtrl(args.ipaddr)
    
    expr.set_mac_address(args.macaddr)
    expr.set_config_data(device_id = 0,
                         num_qubits = 64,
                         round_num = 4,     # round_num
                         qubit_id = 0,      # not used
                         num_info = 1,
                         round_unit = 0     # not used
                         )
    expr.write_memory(0, int("deadbeef89ABCDEFFEDCBA9876543210", 16))
    ret = expr.read_memory(0)
    print(ret.hex(" "))
    expr.set_kick()
    expr.set_kick()
    expr.set_reset()
