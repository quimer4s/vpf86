.section .rodata
	.fmt: .string "%s\n"
	.msg: .string "hello world!"
.section .text
.globl _start

_start:
	leaq	.fmt(%rip), %rdi
	leaq	.msg(%rip), %rax
	pushq	%rax
	call	vpf86

	movq	%rax, %rdi
	movq	$60, %rax
	syscall
