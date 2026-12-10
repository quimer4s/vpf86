.section .rodata
	.VPF_BUFF_CAP: .quad 4096

	.VPF_TRUE_FMT: .string "true"
	.VPF_FALSE_FMT: .string "false"

	.VPF_TRUE_LEN: .quad 4
	.VPF_FALSE_LEN: .quad 5

.section .bss
	.VPF_BUFF: .zero 4096
	.VPF_TEMP_BUFF: .zero 2

.section .text

.macro _VPF_PUT
	movq	$1, %rax
	movl	-12(%rbp), %edi
	leaq	.VPF_BUFF(%rip), %rsi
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
	subq	$96, %rsp
	#  -8: literal string
	# -12: file descriptor
	# -20: total number of bytes written
	# -28: first buffer size
	# -30: padding type
	# -38: padding size
	# -46: revover for -8
	# -54: argument length counter (acts like i in a loop) maybe used as helper by some vpf_fmt*
	# -62: argument as string
	# -70: argument's length
	# -78: jump address when vpf_flush is invoked
	# -86: computed padd
	movq	%rdi, -8(%rbp)
	movl	%esi, -12(%rbp)
	#
	movq	$0, -20(%rbp)
	movq	$0, -28(%rbp)
	#
	# first buffer is hold by r8 so we can read/write in a faster way
	#
	leaq	.VPF_BUFF(%rip), %r8
	#
	movq	%rbp, %rdi
	call	xvargs_init
.vpf_cond:
	# set jump address so vpf_flush knows where to resume
	leaq	.vpf_eat(%rip), %rax
	movq	%rax, -78(%rbp)
	#
	movq	-28(%rbp), %rax
	cmpq	.VPF_BUFF_CAP(%rip), %rax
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
.vpf_fmt_chr:
	call	xvargs_next	
	leaq	.VPF_TEMP_BUFF(%rip), %rdi
	movb	%al, (%rdi)	
	movq	$1, -70(%rbp)
	movq	%rdi, -62(%rbp)
	jmp	.vpf_fmt_copy_check_bounds
.vpf_fmt_int:
	# -54 is used as helper as util_dtostr computes
	call	xvargs_next
	movq	%rax, %rdi
	leaq	-54(%rbp), %rsi
	call	util_dtostr
	movq	%rax, -62(%rbp)
	movq	-54(%rbp), %rax
	movq	%rax, -70(%rbp)
	jmp	.vpf_fmt_copy_check_bounds
.vpf_fmt_str:
	call	xvargs_next	
	movq	%rax, -62(%rbp)
	movq	%rax, %rdi
	call	util_strlen
	movq	%rax, -70(%rbp)
	jmp	.vpf_fmt_copy_check_bounds
.vpf_fmt_bol:	
	call	xvargs_next
	cmpq	$0, %rax
	je	.vpf_fmt_bol_false
	leaq	.VPF_TRUE_FMT(%rip), %rax
	movq	%rax, -62(%rbp)
	movq	.VPF_TRUE_LEN(%rip), %rax
	movq	%rax, -70(%rbp)	
	jmp	.vpf_fmt_copy_check_bounds
.vpf_fmt_bol_false:
	leaq	.VPF_FALSE_FMT(%rip), %rax
	movq	%rax, -62(%rbp)
	movq	.VPF_FALSE_LEN(%rip), %rax
	movq	%rax, -70(%rbp)	
	jmp	.vpf_fmt_copy_check_bounds
.vpf_fmt_copy_check_bounds:
	movq	-70(%rbp), %rdi
	movq	-38(%rbp), %rsi
	call	util_max
	#
	leaq	.vpf_fmt_copy_check_padding(%rip), %rdi
	movq	%rdi, -78(%rbp)
	# bytes left in the buffer + max_length < .VPF_BUFF_CAP (?)
	movq	%rax, %rbx
	movq	-28(%rbp), %rax
	addq	%rbx, %rax
	cmpq	.VPF_BUFF_CAP(%rip), %rax
	jae	.vpf_flush
.vpf_fmt_copy_check_padding:
	xorq	%rdi, %rdi
	movw	-30(%rbp), %di
	cmpw	$0, %di
	je	.vpf_fmt_copy_setup
	# compute padding needed	
	# paddsz - argsz < 0 ? omit : calculate padding needed
	movq	-38(%rbp), %rax
	movq	-70(%rbp), %rbx
	subq	%rbx, %rax
	cmpq	$0, %rax
	jle	.vpf_fmt_copy_setup
	movq	%rax, -86(%rbp)
	#
	cmpw	$'<', %di
	jne	.vpf_fmt_copy_setup
.vpf_fmt_copy_add_left_padding:
	movq	%r8, %rdi
	movq	$' ', %rsi
	movq	-86(%rbp), %rdx
	call	util_memset
	addq	-86(%rbp), %r8
	movq	-86(%rbp), %rax
	addq	%rax, -28(%rbp)
	movq	$0, -86(%rbp)	
.vpf_fmt_copy_setup:
	movq	$0, -54(%rbp)	
.vpf_fmt_copy_loop:
	movq	-54(%rbp), %rax
	cmpq	-70(%rbp), %rax
	je	.vpf_fmt_copy_postlude
	movq	-62(%rbp), %rdi
	movzbl	(%rdi), %edi
	movb	%dil, (%r8)
	incq	%r8
	incq	-28(%rbp)
	incq	-62(%rbp)
	incq	-54(%rbp)		
	jmp	.vpf_fmt_copy_loop
.vpf_fmt_copy_postlude:
	movq	-86(%rbp), %rax
	cmpq	$0, %rax
	je	.vpf_fmt_reset
	movq	%r8, %rdi				# TODO may turn into a macro
	movq	$' ', %rsi
	movq	-86(%rbp), %rdx
	call	util_memset
	addq	-86(%rbp), %r8
	movq	-86(%rbp), %rax
	addq	%rax, -28(%rbp)
	movq	$0, -86(%rbp)
.vpf_fmt_reset:
	movw	$0, -30(%rbp)
	movq	$0, -38(%rbp)
	jmp	.vpf_next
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
	leaq	.VPF_BUFF(%rip), %r8
	movq	-78(%rbp), %rax
	jmp	*%rax
.vpf_fini:
	_VPF_PUT
.vpf_ret:	
	movq	-28(%rbp), %rax
	addq	%rax, -20(%rbp)
	movq	-20(%rbp), %rax
	leave
	ret
