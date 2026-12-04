.section .rodata
	.msg: .string "%%%%%\n"

.section .text

.globl _start

_start:
	leaq	.msg(%rip), %rdi
	movl	$1, %esi
	pushq	$69
	call	fpf86

	movq	%rax, %rdi
	movq	$60, %rax
	syscall
