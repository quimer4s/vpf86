#
# file for quick testing!
#
.section .rodata
	.msg: .string "hello vpf!\n"
.section .text

.globl _start
_start:
	movq	$-1, %r12
	leaq	.msg(%rip), %rdi	
	movq	$1, %rsi	
	call	vpf86
	movq	$60, %rax
	movq	%r12, %rdi
	syscall
