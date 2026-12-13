# dtostr - number to string (buffer)
#
# converts a given integer number into its
# representation as a string
#
# juan diego pm

.section .rodata
	.dtostr_cap: .quad 256

.section .bss
	.dtostr_buf: .zero 256 + 1

.section .text

.globl util_dtostr

#
# rdi: number to parse
# rsi: string length (number digits [if the number
#      is negative, rsi takes care of it as well])
#
# rax: memory address of .dtostr_buf
#
util_dtostr:
	pushq	%rbp
	movq	%rsp, %rbp
	subq	$64, %rsp
	#  -8: number to parse
	# -16: pointer to number's length
	# -24: buffer
	# -32: buffer size
	# -34: negative?
	movq	%rdi, -8(%rbp)
	movq	%rsi, -16(%rbp)	
	leaq	.dtostr_buf(%rip), %rax
	addq	.dtostr_cap(%rip), %rax
	decq	%rax
	movq	%rax, -24(%rbp)
	movq	$0, -32(%rbp)
	movw	$0, -34(%rbp)
	movq	-8(%rbp), %rax
	cmpq	$0, %rax
	jl	.dtostr_neg
	je	.dtostr_zero
	jmp	.dtostr_loop
.dtostr_zero:
	movq	-24(%rbp), %rax
	movb	$'0', (%rax)
	movq	-16(%rbp), %rax
	movq	$1, (%rax)	
	movq	-24(%rbp), %rax
	leave
	ret
.dtostr_neg:
	movw	$1, -34(%rbp)
	movq	$-1, %rbx
	movq	-8(%rbp), %rax
	imulq	%rbx
	movq	%rax, -8(%rbp)	
.dtostr_loop:
	movq	-32(%rbp), %rax
	cmpq	.dtostr_cap(%rip), %rax
	jae	.dtostr_fini
	#
	movq	-8(%rbp), %rax
	cmpq	$0, %rax
	je	.dtostr_fini
	#
	xorq	%rdx, %rdx
	movq	$10, %rbx
	movq	-8(%rbp), %rax
	divq	%rbx
	movq	%rax, -8(%rbp)
	addq	$'0', %rdx
	movq	-24(%rbp), %rax
	movb	%dl, (%rax)
	incq	-32(%rbp)
	decq	-24(%rbp)
	jmp	.dtostr_loop
.dtostr_fini:
	xorq	%rax, %rax
	movw	-34(%rbp), %ax
	cmpw	$0, %ax
	je	.dtostr_ret
	movq	-24(%rbp), %rax
	movb	$'-', (%rax)
	incq	-32(%rbp)
	decq	-24(%rbp)	
.dtostr_ret:
	movq	-32(%rbp), %rbx
	movq	-16(%rbp), %rax
	movq	%rbx, (%rax)
	movq	-24(%rbp), %rax
	incq	%rax
	leave
	ret
