.section .rodata
	.FPF_MAX_BUFFER_SIZE: .quad 4096

.section .bss
	.FPF_IN_USE: .zero 2
	.FPF_BUFFER: .zero 4096

.section .text

.macro _FPF_SPIT
	movq	$1, %rax
	xorq	%rdi, %rdi
	movl	-12(%rbp), %edi
	leaq	.FPF_BUFFER(%rip), %rsi
	movq	-28(%rbp), %rdx
	syscall
.endm

.macro _FPF_SET
	leaq	.FPF_BUFFER(%rip), %rax
	movq	%rax, -20(%rbp)
	movq	$0, -28(%rbp)
.endm

.globl fpf86


# rdi: literal string
# esi: file descriptor
#
# rax: number of bytes written
fpf86:
	pushq	%rbp
	movq	%rsp, %rbp	
	movw	.FPF_IN_USE(%rip), %ax
	cmpw	$1, %ax
	jz	.exit
	# -8(%rbp):  literal string
	# -12(%rbp): file descriptor
	# -20(%rbp): buffer
	# -28(%rbp): buffer size
	# -36(%rbp): number of flushes
	subq	$64, %rsp	
	movq	%rdi, -8(%rbp)
	movl	%esi, -12(%rbp)
	movq	$0, -36(%rbp)
	#
	movw	$1, .FPF_IN_USE(%rip)
	movq	%rbp, %rdi
	call	xvargs_init
	#
	_FPF_SET
.loop:	
	# check there's space enough
	movq	-28(%rbp), %rax
	cmpq	.FPF_MAX_BUFFER_SIZE(%rip), %rax
	je	.flush
.eat:
	movq	-8(%rbp), %rax
	movzbl	(%rax), %edi
	cmpb	$0, %dil
	je	.fini
	cmpb	$'%', %dil
	je	.format
	# store non-format character into the buffer & increment
	movq	-20(%rbp), %rax
	movb	%dil, (%rax)
	incq	-28(%rbp)
	incq	-20(%rbp)
	#
	incq	-8(%rbp)
	jmp	.loop
.format:

.flush:
	_FPF_SPIT
	_FPF_SET
	incq	-36(%rbp)
	jmp	.eat
.fini:
	# before returning, print buffer if anything
	_FPF_SPIT
	#
	call	xvargs_fini
	movw	$0, .FPF_IN_USE(%rip)
	# number of bytes written is equals to number of flushes
	# times buffer size plus the current total number of bytes
	movq	.FPF_MAX_BUFFER_SIZE(%rip), %rbx
	movq	-36(%rbp), %rax
	mulq	%rbx
	addq	-28(%rbp), %rax
	jmp	.exit
.exit:
	leave
	ret
