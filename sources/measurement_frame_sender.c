#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ethernet_util.h"
#include "measurement_frame_format.h"

/**
 * generate measurement info
 * @param step_id step ID
 * @param device_id control device id
 * @param num_qubits #. of qubits
 * @param num_info #. of information bits
 * @param data bit-vector of measurement data
 * @param dest_mac destination MAC address (ex. XX:XX:XX:XX:XX:XX)
 * @param src_mac source MAC address (ex. YY:YY:YY:YY:YY:YY)
 */
measurement_frame_t * gen_measurement(unsigned long long step_id, unsigned int device_id, unsigned int num_qubits, unsigned int num_info, unsigned char *data, char *dest_mac, char *src_mac)
{
    measurement_frame_t * frame = new_measurement_frame(num_qubits, num_info);
    if(frame == NULL) return NULL;

    parse_mac_address(frame->dest, dest_mac);
    parse_mac_address(frame->src, src_mac);

    *(unsigned long long*)frame->step_id = htobe64(step_id);
    *(unsigned int*)frame->device_id = htonl(device_id);
    
    int bytes = ((num_qubits + 7) / 8) * num_info;
    memcpy(frame->measurement, data, bytes);

    return frame;
}

/**
 * send measurement info
 * @param interface ethernet adapter name (ex. enp0s3)
 */
void send_measurement(char *interface, measurement_frame_t *frame)
{
    int bytes = measurement_frame_length(frame);
    int len = ethernet_send(interface, (unsigned char*)frame, bytes);
    printf("%d bytes sent\n", len);
}

int main(int argc, char **argv)
{
    if(argc != 3){
        printf("usage: %s interface_name destination_mac_address\n", argv[0]);
        return 0;
    }

    char *interface_name = argv[1];
        
    char src_mac[18]; // "XX:XX:XX:XX:XX:XX\0"
    get_mac_address(src_mac, interface_name);
    char *dest_mac = argv[2];
    
    unsigned long long step_id = 100L;
    unsigned int device_id = 0xDEADBEEF;
    unsigned int num_qubits = 25;
    unsigned int num_info = 3;
    // data is ceil(25/8) * 3 = 4 * 3 = 12 bytes.
    // The lower 7 bits of the last byte of each vector are padding and must be 0.
    unsigned char data[12] = {0x01, 0x23, 0x45, 0x00,
                              0x89, 0xab, 0xcd, 0x80,
                              0xfe, 0xdc, 0xba, 0x80};

    measurement_frame_t *frame = gen_measurement(step_id, device_id, num_qubits, num_info, data, dest_mac, src_mac);
    print_measurement_frame(frame);
    send_measurement(interface_name, frame);

    free(frame);
    
    return 0;
}
