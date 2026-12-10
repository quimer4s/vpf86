.section .rodata
	.fmt: .string "%b\n"
	.msg: .string "hello world!"
.section .text
.globl _start

_start:
	leaq	.fmt(%rip), %rdi
	leaq	.msg(%rip), %rax
	pushq	$1
	call	vpf86

	movq	%rax, %rdi
	movq	$60, %rax
	syscall
