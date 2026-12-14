#import "YZCallStack.h"
#import <dlfcn.h>
#import <mach/mach.h>
#import <pthread.h>
#import <string.h>
#if __has_feature(ptrauth_calls)
#import <ptrauth.h>
#endif

// Copy only the two words needed from each frame. The app keeps running
// throughout a sample, so a short or inconsistent read ends the walk.
typedef struct {
    uintptr_t parent;
    uintptr_t returnPC;
} YZFrame;

static NSUInteger collectAddresses(thread_t thread, uintptr_t *addresses, NSUInteger capacity) {
    NSUInteger count = 0;
    uintptr_t fp;
#if defined(__arm64__)
    arm_thread_state64_t state = {0};
    mach_msg_type_number_t words = ARM_THREAD_STATE64_COUNT;
    if (thread_get_state(thread, ARM_THREAD_STATE64, (thread_state_t)&state, &words) != KERN_SUCCESS) {
        return 0;
    }
    addresses[count++] = arm_thread_state64_get_pc(state);
    fp = arm_thread_state64_get_fp(state);
#elif defined(__x86_64__)
    x86_thread_state64_t state = {0};
    mach_msg_type_number_t words = x86_THREAD_STATE64_COUNT;
    if (thread_get_state(thread, x86_THREAD_STATE64, (thread_state_t)&state, &words) != KERN_SUCCESS) {
        return 0;
    }
    addresses[count++] = state.__rip;
    fp = state.__rbp;
#else
    return 0;
#endif

    while (count < capacity && fp != 0 && fp % sizeof(uintptr_t) == 0) {
        YZFrame frame;
        vm_size_t copied = 0;
        if (vm_read_overwrite(mach_task_self(), fp, sizeof(frame), (vm_address_t)&frame, &copied)
                != KERN_SUCCESS || copied != sizeof(frame)) {
            break;
        }
        uintptr_t pc = frame.returnPC;
#if __has_feature(ptrauth_calls)
        pc = (uintptr_t)ptrauth_strip((void *)pc, ptrauth_key_return_address);
#endif
        if (!pc) break;
        addresses[count++] = pc;
        if (frame.parent <= fp) break;
        fp = frame.parent;
    }
    return count;
}

@implementation YZCallStack {
    thread_t _mainThread;
}

- (instancetype)init {
    NSAssert(NSThread.isMainThread, @"Capture the main thread before monitoring");
    if ((self = [super init])) {
        // Borrow the port from the process's main pthread. No extra send right.
        _mainThread = pthread_mach_thread_np(pthread_self());
    }
    return self;
}

- (NSString *)sample {
    uintptr_t addresses[48];
    NSUInteger count = collectAddresses(_mainThread, addresses, 48);
    NSMutableString *sample = [NSMutableString stringWithString:@"Main thread\n"];
    if (!count) [sample appendString:@"<stack unavailable>\n"];
    for (NSUInteger i = 0; i < count; i++) {
        uintptr_t pc = addresses[i];
        Dl_info symbol = {0};
        if (!dladdr((void *)(i ? pc - 1 : pc), &symbol)) {
            [sample appendFormat:@"%02lu  %p\n", (unsigned long)i, (void *)pc];
            continue;
        }
        const char *path = symbol.dli_fname ?: "?";
        const char *slash = strrchr(path, '/');
        const char *name = symbol.dli_sname ?: "<image>";
        uintptr_t base = (uintptr_t)(symbol.dli_saddr ?: symbol.dli_fbase);
        [sample appendFormat:@"%02lu  %s  %s + %lu\n", (unsigned long)i,
         slash ? slash + 1 : path, name, (unsigned long)(pc - base)];
    }
    return sample;
}
@end
