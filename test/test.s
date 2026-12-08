.section .rodata
	.fmt: .string "%<3c\n"
.section .text
.globl _start

_start:
	leaq	.fmt(%rip), %rdi
	movq	$1, %rsi
	pushq	$97
	call	vpf86

	movq	%rax, %rdi
	movq	$60, %rax
	syscall
