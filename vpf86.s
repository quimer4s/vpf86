.section .rodata
	.VPF_ST_BUFF_CAP: .quad 4096
	.VPF_ND_BUFF_CAP: .quad 2048

.section .bss
	.VPF_ST_BUFF: .zero 4096
	.VPF_ND_BUFF: .zero 2048

.section .text

.macro _VPF_PUT
	movq	$1, %rax
	movl	-12(%rbp), %edi
	leaq	.VPF_ST_BUFF(%rip), %rsi
	movq	-28(%rbp), %rdx
	syscall	
.endm

.globl vpf86

# rdi: literal string (format)
# esi: file descriptor
# ...: arguments pushed into the stack (reverse order)
vpf86:
	pushq	%rbp
	movq	%rsp, %rbp
	subq	$64, %rsp
	#  -8: literal string
	# -12: file descriptor
	# -20: total number of bytes written
	# -28: first buffer size
	movq	%rdi, -8(%rbp)
	movl	%esi, -12(%rbp)
	#
	movq	$0, -20(%rbp)
	movq	$0, -28(%rbp)
	#
	# first buffer is hold by r8 so we can read/write in a faster way
	#
	leaq	.VPF_ST_BUFF(%rip), %r8
.vpf_cond:
	movq	-28(%rbp), %rax
	cmpq	.VPF_ST_BUFF_CAP(%rip), %rax
	jae	.vpf_flush
.vpf_eat:
	movq	-8(%rbp), %rax
	movzbl	(%rax), %edi
	cmpb	$0, %dil
	je	.vpf_fini
	#
	cmpb	$'%', %dil
	je	.vpf_fmt0
	movb	%dil, (%r8)
	incq	%r8
	incq	-28(%rbp)
	incq	-8(%rbp)
	jmp	.vpf_cond
.vpf_fmt0:

.vpf_flush:
	_VPF_PUT
	#
	movq	-28(%rbp), %rax
	addq	%rax, -20(%rbp)
	#
	movq	$0, -28(%rbp)
	leaq	.VPF_ST_BUFF(%rip), %r8
	jmp	.vpf_eat
.vpf_fini:
	_VPF_PUT
.vpf_ret:	
	movq	-28(%rbp), %rax
	addq	%rax, -20(%rbp)
	movq	-20(%rbp), %rax
	leave
	ret
