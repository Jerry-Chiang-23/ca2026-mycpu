// SPDX-License-Identifier: MIT
// T3 question 3: the counters around a function of my own. harmonic() adds
// up K / i for i = 1 .. N with a real division (both operands are read from
// volatile variables, so the compiler cannot turn the division into a
// multiplication), and folds the odd quotients in with an exclusive or.
//
// It is measured twice, as perf measures its loop: mcycle, minstret and the
// eight events (event n on mhpmcounter<n + 2>), frozen, zeroed, released and
// frozen again. The first time the final write of mcountinhibit comes before
// the read of mcycle; the second time it comes one instruction later, after
// that read. Each freeze and its read of mcycle are one asm statement, so the
// compiler cannot move other instructions between them.
//
// The counts depend on the core and are printed on perf: lines only.
//
// Class privileged: the machine-mode counters and mcountinhibit.

#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

#define ZICSR_ON ".option push\n.option arch, +zicsr\n"
#define ZICSR_OFF "\n.option pop"

#define CSRR(csr)                                                         \
    ({                                                                    \
        uint32_t v_;                                                      \
        __asm__ volatile(ZICSR_ON "csrr %0, " #csr ZICSR_OFF : "=r"(v_)); \
        v_;                                                               \
    })
#define CSRW(csr, v) \
    __asm__ volatile(ZICSR_ON "csrw " #csr ", %0" ZICSR_OFF : : "r"(v))

#define INHIBIT_ALL 0x7fdu  // CY, IR, HPM3..HPM10

static volatile uint32_t numerator = 1000;
static volatile uint32_t count = 12;

// The measured function: one loop and one division per iteration. noipa
// keeps it a real call each time: the compiler may not merge the two calls.
static __attribute__((noipa)) uint32_t harmonic(uint32_t k, uint32_t n)
{
    uint32_t acc = 0;

    for (uint32_t i = 1; i <= n; i++) {
        uint32_t q = k / i;
        acc += q;
        if (q & 1)
            acc ^= q << 8;
    }
    return acc;
}

// Sets up the eight events, zeroes every counter and releases them all.
static void start(void)
{
    CSRW(mcountinhibit, INHIBIT_ALL);
    CSRW(mhpmevent3, HPM_EVENT_DIVIDER_BUSY);
    CSRW(mhpmevent4, HPM_EVENT_TAKEN_BRANCH);
    CSRW(mhpmevent5, HPM_EVENT_TRAP_TAKEN);
    CSRW(mhpmevent6, HPM_EVENT_LOAD_USE_STALL);
    CSRW(mhpmevent7, HPM_EVENT_FLUSH_BUBBLE);
    CSRW(mhpmevent8, HPM_EVENT_INSTRUCTION_WAIT);
    CSRW(mhpmevent9, HPM_EVENT_DATA_WAIT);
    CSRW(mhpmevent10, HPM_EVENT_OTHER);
    CSRW(mcycle, 0);
    CSRW(minstret, 0);
    CSRW(mhpmcounter3, 0);
    CSRW(mhpmcounter4, 0);
    CSRW(mhpmcounter5, 0);
    CSRW(mhpmcounter6, 0);
    CSRW(mhpmcounter7, 0);
    CSRW(mhpmcounter8, 0);
    CSRW(mhpmcounter9, 0);
    CSRW(mhpmcounter10, 0);
}

// Reads the other nine counters after the freeze: c[1] to c[9].
static void read_rest(uint32_t c[10])
{
    c[1] = CSRR(minstret);
    c[2] = CSRR(mhpmcounter3);
    c[3] = CSRR(mhpmcounter4);
    c[4] = CSRR(mhpmcounter5);
    c[5] = CSRR(mhpmcounter6);
    c[6] = CSRR(mhpmcounter7);
    c[7] = CSRR(mhpmcounter8);
    c[8] = CSRR(mhpmcounter9);
    c[9] = CSRR(mhpmcounter10);
}

static const char *const names[8] = {
    "divider busy", "taken branch or jump", "trap taken",  "load-use stall",
    "flush bubble", "I-side wait",          "D-side wait", "other",
};

// Prints one measurement; returns whether the partition identity holds.
static int report(const char *what, const uint32_t c[10])
{
    printf("perf: %s: mcycle %u\n", what, (unsigned) c[0]);
    printf("perf: %s: minstret %u\n", what, (unsigned) c[1]);
    for (int e = 1; e <= 8; e++)
        printf("perf: %s: event %d (%s) %u\n", what, e, names[e - 1],
               (unsigned) c[e + 1]);
    uint32_t partition = c[2] + c[5] + c[6] + c[7] + c[8] + c[9];
    printf("perf: %s: mcycle - minstret = %d, events 1, 4..8 = %u\n", what,
           (int) (c[0] - c[1]), (unsigned) partition);
    return c[0] - c[1] == partition;
}

int main(void)
{
    uint32_t first[10], late[10];
    uint32_t inhibit = INHIBIT_ALL;
    uint32_t k = numerator, n = count;

    // 1. The final csrw of mcountinhibit before the read of mcycle.
    start();
    CSRW(mcountinhibit, 0);
    uint32_t result = harmonic(k, n);
    __asm__ volatile(ZICSR_ON
                     "csrw mcountinhibit, %1\n\t"
                     "csrr %0, mcycle" ZICSR_OFF
                     : "=&r"(first[0])
                     : "r"(inhibit));
    read_rest(first);

    // 2. The same, with the csrw one instruction later.
    start();
    CSRW(mcountinhibit, 0);
    uint32_t again = harmonic(k, n);
    __asm__ volatile(ZICSR_ON
                     "csrr %0, mcycle\n\t"
                     "csrw mcountinhibit, %1" ZICSR_OFF
                     : "=&r"(late[0])
                     : "r"(inhibit));
    read_rest(late);

    printf("harmonic: %08x %08x\n", (unsigned) result, (unsigned) again);
    int exact = report("inhibit first", first);
    report("inhibit late", late);
    printf(
        "partition: mcycle - minstret %s the sum of events 1, 4, 5, 6, 7, 8\n",
        exact ? "equals" : "differs from");
    CSRW(mcountinhibit, 0);
    return exact && result == again ? 0 : 1;
}
