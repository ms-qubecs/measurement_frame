#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "ethernet_util.h"

#define MFF_ETHERNET_TYPE (0x3434)
#define BUFSIZE (65536)

static volatile sig_atomic_t stop = 0;

static void handle_signal(int sig)
{
    stop = 1;
}

static int read_mac_address(unsigned char *bytes, const char *str)
{
    int n = 0;
    int ret = sscanf(str, "%2hhx:%2hhx:%2hhx:%2hhx:%2hhx:%2hhx%n",
                     &bytes[0], &bytes[1], &bytes[2], &bytes[3], &bytes[4], &bytes[5], &n);
    return (ret == 6 && str[n] == '\0') ? 0 : -1;
}

/**
 * open a socket which receives only the frames of the given type.
 * Frames sent from this host are not received, unlike with ETH_P_ALL.
 */
static int open_typed_socket(const char *interface, unsigned short type)
{
    struct sockaddr_ll addr;
    memset(&addr, 0, sizeof(addr));
    addr.sll_family = AF_PACKET;
    addr.sll_protocol = htons(type);
    addr.sll_ifindex = if_nametoindex(interface);
    if(addr.sll_ifindex == 0){
        perror(interface);
        return -1;
    }

    // nothing is received until bind, because the protocol is 0
    int fd = socket(AF_PACKET, SOCK_RAW, 0);
    if(fd < 0){
        perror("cannot open socket");
        return -1;
    }
    if(bind(fd, (struct sockaddr*)&addr, sizeof(addr)) < 0){
        perror("cannot bind socket");
        close(fd);
        return -1;
    }
    return fd;
}

/**
 * send back received frames, changing only the MAC addresses
 * @param fd socket
 * @param own_mac MAC address of the interface, used as the source
 * @param dest_mac destination, or NULL to use the source of the received frame
 * @param verbose print each frame after sending it
 * @return 0: stopped by a signal, -1: error
 */
static int reflect(int fd, const unsigned char *own_mac, const unsigned char *dest_mac, int verbose)
{
    static unsigned char buf[BUFSIZE];
    ethernet_frame_t *frame = (ethernet_frame_t*)buf;
    unsigned long long num_reflected = 0, num_errors = 0;
    int ret = 0;

    while(!stop){
        struct sockaddr_ll from;
        socklen_t from_len = sizeof(from);
        ssize_t len = recvfrom(fd, buf, sizeof(buf), 0, (struct sockaddr*)&from, &from_len);
        if(len < 0){
            if(errno == EINTR) continue;
            perror("cannot receive");
            ret = -1;
            break;
        }
        if(from.sll_pkttype != PACKET_HOST) continue; // not to this host
        if(len < (ssize_t)sizeof(ethernet_frame_t)) continue;

        memcpy(frame->dest, dest_mac != NULL ? dest_mac : frame->src, 6);
        memcpy(frame->src, own_mac, 6);

        if(send(fd, buf, len, 0) != len){
            if(num_errors++ == 0) perror("cannot send");
            continue;
        }
        num_reflected++;

        if(verbose){
            print_mac_address(frame->src);
            printf("->");
            print_mac_address(frame->dest);
            printf(" length:%zd\n", len);
            fflush(stdout);
        }
    }

    printf("%llu frames reflected, %llu errors\n", num_reflected, num_errors);
    return ret;
}

static void usage(const char *name)
{
    fprintf(stderr, "usage: %s [-v] interface_name [destination_mac_address]\n", name);
    fprintf(stderr, "  Send back MFF frames (EtherType 0x%04x) to destination_mac_address,\n", MFF_ETHERNET_TYPE);
    fprintf(stderr, "  or to the source of each frame if it is omitted.\n");
    fprintf(stderr, "  -v: print each frame (this may delay the following frames)\n");
}

int main(int argc, char **argv)
{
    int verbose = 0;
    int opt;
    while((opt = getopt(argc, argv, "v")) != -1){
        if(opt != 'v'){
            usage(argv[0]);
            return 1;
        }
        verbose = 1;
    }
    int num_args = argc - optind;
    if(num_args < 1 || num_args > 2){
        usage(argv[0]);
        return 1;
    }
    char *interface = argv[optind];

    unsigned char dest_mac[6];
    if(num_args == 2 && read_mac_address(dest_mac, argv[optind + 1]) < 0){
        fprintf(stderr, "invalid MAC address: %s\n", argv[optind + 1]);
        return 1;
    }

    int fd = open_typed_socket(interface, MFF_ETHERNET_TYPE);
    if(fd < 0) return 1;

    char own_mac_str[18]; // "XX:XX:XX:XX:XX:XX\0"
    unsigned char own_mac[6];
    get_mac_address(own_mac_str, interface);
    if(read_mac_address(own_mac, own_mac_str) < 0){
        fprintf(stderr, "cannot get the MAC address of %s\n", interface);
        close(fd);
        return 1;
    }

    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = handle_signal; // without SA_RESTART, to stop recvfrom
    sigaction(SIGINT, &sa, NULL);
    sigaction(SIGTERM, &sa, NULL);

    printf("reflecting on %s (%s) to %s (Ctrl+C to stop)\n",
           interface, own_mac_str, num_args == 2 ? argv[optind + 1] : "the source of each frame");
    fflush(stdout);

    int ret = reflect(fd, own_mac, num_args == 2 ? dest_mac : NULL, verbose);
    close(fd);
    return ret < 0 ? 1 : 0;
}
