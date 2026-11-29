/* MSVC shims for the small set of GNU extensions the film OS uses. GCC and
 * Clang never see this file's definitions. */
#ifdef _MSC_VER
#include <intrin.h>

#define __attribute__(x)
#define __builtin_expect(expr, expected) (expr)

static __inline int __builtin_clz(unsigned x)
{
    unsigned long bit;
    _BitScanReverse(&bit, x);
    return 31 - (int) bit;
}
#endif
