#include <stdlib.h>
#include <arpa/inet.h>

#include "measurement_frame_format.h"
#include "ethernet_util.h"

/**
 * 8bit alignment
 */
static unsigned int align_to_8bit(unsigned int len)
{
    return (len + 7) / 8; // 8bit alignment
}

/**
 * allocate a measurement frame and initialize its type, version, num_qubits and num_info
 * @param num_qubits #. of qubits
 * @param num_info #. of information bits for each qubit
 * @return the pointer to allocated memory or NULL if some error occurs.
 */
measurement_frame_t * new_measurement_frame(unsigned int num_qubits, unsigned int num_info)
{
    unsigned int byte_size = align_to_8bit(num_qubits);
    int bufsize = sizeof(measurement_frame_t) + byte_size * num_info;
    
    measurement_frame_t *frame = (measurement_frame_t*)malloc(bufsize);
    if(frame == NULL){
        return 0;
    }
    
    *((unsigned short*)frame->ether_type) = htons(MEASUREMENT_FRAME_TYPE);
    *((unsigned short*)frame->version) = htons(MEASUREMENT_FRAME_VERSION);
    *((unsigned int*)frame->num_qubits) = htonl(num_qubits);
    *((unsigned int*)frame->num_info) = htonl(num_info);

    return frame;
}

unsigned int measurement_frame_length(measurement_frame_t *frame)
{
    unsigned int byte_size = align_to_8bit(ntohl(*(unsigned int*)frame->num_qubits));
    unsigned int num_info = ntohl(*(unsigned int*)frame->num_info);
    return sizeof(measurement_frame_t) + byte_size * num_info;
}

void print_measurement_frame(measurement_frame_t *frame)
{
    print_mac_address(frame->dest);
    printf(" -> ");
    print_mac_address(frame->src);
    printf("\n");
    printf("TYPE: 0x%04x\n", ntohs(*(unsigned short*)frame->ether_type));
    printf("VERSION: 0x%02x\n", ntohs(*(unsigned short*)frame->version));
    printf("STEP: 0x%016lx\n", be64toh(*(unsigned long long*)frame->step_id));
    printf("Device:0x%08x\n", ntohl(*(unsigned int*)frame->device_id));
    unsigned int num_qubits = ntohl(*(unsigned int*)frame->num_qubits);
    unsigned int num_info = ntohl(*(unsigned int*)frame->num_info);
    printf("#. of Qubits: %d\n", num_qubits);
    printf("#. of Info: %d\n", num_info);

    unsigned int bytes = align_to_8bit(num_qubits);
    for(int i = 0; i < num_info; i++){
        printf("Info.:%d", i);
        for(int j = 0; j < bytes; j++){
            printf(" %02x", frame->measurement[bytes*i + j]);
        }
        printf("\n");
    }
}
