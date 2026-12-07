.section .rodata
	.VPF_ST_BUFF_CAP: .quad 4096
.section .bss
	.VPF_ST_BUFF: .zero 4096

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
	# -30: padding type
	# -38: padding size
	# -46: revover for -8
	movq	%rdi, -8(%rbp)
	movl	%esi, -12(%rbp)
	#
	movq	$0, -20(%rbp)
	movq	$0, -28(%rbp)
	#
	# first buffer is hold by r8 so we can read/write in a faster way
	#
	leaq	.VPF_ST_BUFF(%rip), %r8
	#
	movq	%rbp, %rdi
	call	xvargs_init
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
	# in case the format given is malformed -8(%rbp) will come back
	# to this value so we do not skip the malformed part but rather
	# we print it as it is
	movq	-8(%rbp), %rax
	movq	%rax, -46(%rbp)
	incq	-46(%rbp)
	# %...
	# `-> when this label is reached -8(%rbp) is pointing to the '%', we need
	# what's next to it
	incq	-8(%rbp)
	movq	-8(%rbp), %rax
	movzbl	(%rax), %edi
	# there are four cases
	# 1. %%       : print a literal '%'
	# 2. %<xy...  : include padding of x for a y format
	# 3. %x       : raw format
	# 4. %abc     : garbage
	cmpb	$'%', %dil
	je	.vpf_fmt_per
	#
	cmpb	$'<', %dil
	je	.vpf_fmt1
	cmpb	$'>', %dil
	je	.vpf_fmt1
	# if it is not a padding indicator we jump to (3)
	jmp	.vpf_fmt3
.vpf_fmt1:
	# store the padding type 
	movw	%di, -30(%rbp)
	#
	incq	-8(%rbp)
	movq	-8(%rbp), %rax
	movzbl	(%rax), %edi
	cmpb	$'*', %dil
	je	.vpf_fmt2_var
	call	util_isdigit
	cmpq	$1, %rax
	je	.vpf_fmt2_lit
	jmp	.vpf_fmt3
.vpf_fmt2_var:
	call	xvargs_next
	movq	%rax, -38(%rbp)
	incq	-8(%rbp)	
	jmp	.vpf_fmt3
.vpf_fmt2_lit:	
	movq	-8(%rbp), %rdi
	leaq	-38(%rbp), %rsi
	call	util_strtod
	addq	%rax, -8(%rbp)	
	jmp	.vpf_fmt3
.vpf_fmt3:
	movq	-8(%rbp), %rax
	movzbl	(%rax), %edi
	cmpb	$'d', %dil
	je	.vpf_fmt_int
	cmpb	$'c', %dil
	je	.vpf_fmt_chr
	cmpb	$'s', %dil
	je	.vpf_fmt_str
	cmpb	$'b', %dil
	je	.vpf_fmt_bol
	# recovering
	movb	$'%', (%r8)
	incq	%r8
	incq	-28(%rbp)	
	movq	-46(%rbp), %rax
	movq	%rax, -8(%rbp)	
	jmp	.vpf_cond

.vpf_fmt_per:
	movb	$'%', (%r8)
	incq	%r8
	incq	-28(%rbp)
	jmp	.vpf_next
.vpf_fmt_int:
.vpf_fmt_chr:
.vpf_fmt_str:
.vpf_fmt_bol:

.vpf_next:
	incq	-8(%rbp)
	jmp	.vpf_cond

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
