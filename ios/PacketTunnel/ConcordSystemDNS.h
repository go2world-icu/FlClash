#ifndef CONCORD_SYSTEM_DNS_H
#define CONCORD_SYSTEM_DNS_H

#include <arpa/inet.h>
#include <netinet/in.h>
#include <resolv.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>

static inline int concord_system_dns(char *out, size_t capacity) {
    if (!out || capacity == 0) {
        return 0;
    }
    out[0] = '\0';
    struct __res_state state;
    memset(&state, 0, sizeof(state));
    if (res_ninit(&state) != 0) {
        return 0;
    }
    union res_sockaddr_union servers[16];
    memset(servers, 0, sizeof(servers));
    int count = res_getservers(&state, servers, 16);
    size_t used = 0;
    int written = 0;
    for (int i = 0; i < count; i++) {
        int family = servers[i].sin.sin_family;
        const void *address = NULL;
        if (family == AF_INET) {
            address = &servers[i].sin.sin_addr;
        } else if (family == AF_INET6) {
            address = &servers[i].sin6.sin6_addr;
        } else {
            continue;
        }
        char text[INET6_ADDRSTRLEN];
        if (!inet_ntop(family, address, text, sizeof(text))) {
            continue;
        }
        int added = snprintf(out + used, capacity - used, "%s%s", written ? "," : "", text);
        if (added < 0 || (size_t)added >= capacity - used) {
            break;
        }
        used += (size_t)added;
        written++;
    }
    res_nclose(&state);
    return written;
}

#endif
