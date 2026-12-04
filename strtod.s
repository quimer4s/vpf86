#  .section .rodata
#  	.msg: .string "345"
#  .section .text
#  .globl _start
#  _start:
#  	pushq	%rbp
#  	movq	%rsp, %rbp
#  	subq	$8, %rsp
#  
#  	leaq	.msg(%rip), %rdi
#  	leaq	-8(%rbp), %rsi
#  	call	util_strtod
#  	
#  	movq	%rax, %rdi
#  	movq	$60, %rax
#  	syscall	

.section .text
.globl util_strtod

# rdi: source
# rsi: pointer where result will be saved
#
# rax: number of bytes ran
util_strtod:
	pushq	%rbp
	movq	%rsp, %rbp
	# -8: source
	# -16: rsi (argument)
	# -24: bytes ran
	# -26: negative?
	# -34: result
	subq	$48, %rsp
	movq	%rdi, -8(%rbp)
	movq	%rsi, -16(%rbp)
	movq	$0, -24(%rbp)
	movw	$0, -26(%rbp)
	movq	$0, -34(%rbp)
.strtod_init:
	movq	-8(%rbp), %rax
	movq	-24(%rbp), %rcx
	movzbl	(%rax, %rcx), %edi
	cmpb	$'-', %dil
	jne	.strtod_loop
	movw	$1, -26(%rbp)
	incq	-24(%rbp)
.strtod_loop:
	movq	-8(%rbp), %rax
	movq	-24(%rbp), %rcx
	movzbl	(%rax, %rcx), %edi
	cmpb	$0, %dil
	je	.strtod_fini
	#
	cmpb	$'1', %dil
	jl	.strtod_fini
	cmpb	$'9', %dil
	jg	.strtod_fini
	# total = total * 10 + (char - '0')
	movq	-34(%rbp), %rax
	movq	$10, %rbx
	mulq	%rbx
	subq	$'0', %rdi
	addq	%rdi, %rax
	movq	%rax, -34(%rbp)	
	#
	incq	-24(%rbp)
	jmp	.strtod_loop
.strtod_fini:
	xorq	%rax, %rax
	movw	-26(%rbp), %ax
	cmpw	$0, %ax
	je	.strod_ret
	movq	-34(%rbp), %rax
	movq	$-1, %rbx
	imulq	%rbx
	movq	%rax, -34(%rbp)
.strod_ret:
	movq	-34(%rbp), %rbx
	movq	-16(%rbp), %rax
	movq	%rbx, (%rax)
	movq	-24(%rbp), %rax
	leave
	ret
