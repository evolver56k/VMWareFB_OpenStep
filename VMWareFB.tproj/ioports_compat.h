#ifndef IOPORTS_COMPAT_H
#define IOPORTS_COMPAT_H

/*
 * I/O port compatibility layer for cross-platform compilation
 * between NeXTSTEP 3.3 and Rhapsody
 */

#ifdef RHAPSODY_BUILD
/* Rhapsody-compatible inline assembly */
static inline unsigned int inl_compat(unsigned short port) {
    unsigned int result;
    __asm__ volatile ("inl %%dx,%%eax" : "=a" (result) : "d" (port));
    return result;
}

static inline void outl_compat(unsigned short port, unsigned int value) {
    __asm__ volatile ("outl %%eax,%%dx" : : "a" (value), "d" (port));
}

#define inl(port) inl_compat(port)
#define outl(port, value) outl_compat(port, value)

#else
/* Use NeXTSTEP 3.3 DriverKit ioPorts.h */
#import <driverkit/i386/ioPorts.h>
#endif

#endif /* IOPORTS_COMPAT_H */