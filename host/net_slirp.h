#ifndef HENGEVM_NET_SLIRP_H
#define HENGEVM_NET_SLIRP_H

#include "machine.h"
#include "xhci.h"

/* Before hv_net_attach: the Unix socket behind the guest's 10.0.2.4:80 (share.c). */
void hv_net_set_share_socket(const char *path);
/* User-mode NAT over the guest's USB RNDIS adapter. Returns 0 on success. */
int hv_net_attach(HvMachine *m, HvXhci *x);
/* CPU thread, from the board's tick: hand frames for the guest to the device. */
void hv_net_poll(void);
/* Any thread: dynamically forward [::1]/127.0.0.1:host_port -> 10.0.2.15:guest_port (e.g. OAuth callbacks). */
void hv_net_add_hostfwd(int host_port, int guest_port);
void hv_net_stats(uint64_t *guest_tx_frames, uint64_t *guest_rx_frames);

#endif
