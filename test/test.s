.section .rodata
	.fmt: .string "hello %% world!\n"
.section .text
.globl _start

_start:
	leaq	.fmt(%rip), %rdi
	movq	$1, %rsi
	call	vpf86

	movq	%rax, %rdi
	movq	$60, %rax
	syscall
