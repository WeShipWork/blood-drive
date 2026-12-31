// What the C runtime of Microsoft adds to a program at its start, for a link without Visual Studio: the way to main, the table for
// variables of a thread, and the check that a large stack frame is there.
typedef void (*Call)(void);
int _fltused = 0x9875;
unsigned long _tls_index = 0;
#pragma section(".tls", long, read, write)
#pragma section(".tls$ZZZ", long, read, write)
#pragma section(".CRT$XLA", long, read)
#pragma section(".CRT$XLZ", long, read)
__declspec(allocate(".tls")) char _tls_start = 0;
__declspec(allocate(".tls$ZZZ")) char _tls_end = 0;
__declspec(allocate(".CRT$XLA")) Call __xl_a = 0;
__declspec(allocate(".CRT$XLZ")) Call __xl_z = 0;
const struct { void *from, *to, *index, *calls; unsigned zero, flags; } _tls_used = {&_tls_start, &_tls_end, &_tls_index, &__xl_a + 1, 0, 0};
int main(int, char **, char **);
int _configure_narrow_argv(int);
int _initialize_narrow_environment(void);
int *__p___argc(void);
char ***__p___argv(void);
char ***__p__environ(void);
__declspec(noreturn) void exit(int);
void mainCRTStartup(void) {
    _configure_narrow_argv(1);
    _initialize_narrow_environment();
    exit(main(*__p___argc(), *__p___argv(), *__p__environ()));
}
__asm__(".globl __chkstk\n__chkstk:\n push %rcx\n push %rax\n cmp $0x1000, %rax\n lea 24(%rsp), %rcx\n jb 2f\n1: sub $0x1000, %rcx\n test %rcx, (%rcx)\n sub $0x1000, %rax\n cmp $0x1000, %rax\n ja 1b\n2: sub %rax, %rcx\n test %rcx, (%rcx)\n pop %rax\n pop %rcx\n ret\n");
