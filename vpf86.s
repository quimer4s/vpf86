# vpf86 - vprintf for x86_64
#
# small implementation of vpfintf function from glibc but for x86_64
# with raw syscalls and no thread-safe
#
# juan diego pm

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

# Stack-frame slots.  All offsets are relative to %rbp.
.equ VPF_OFF_FRAME_SIZE,      112
.equ VPF_OFF_FORMAT,           -8
.equ VPF_OFF_FD,              -12
.equ VPF_OFF_TOTAL,           -20
.equ VPF_OFF_BUFF_LEN,        -28
.equ VPF_OFF_PAD_TYPE,        -30
.equ VPF_OFF_PAD_SIZE,        -38
.equ VPF_OFF_RECOVER,         -46
.equ VPF_OFF_TMP_LEN,         -54
.equ VPF_OFF_ARG_PTR,         -62
.equ VPF_OFF_ARG_LEN,         -70
.equ VPF_OFF_RESUME,          -78
.equ VPF_OFF_PAD_AMOUNT,      -86
.equ VPF_OFF_SAVED_R12,       -96

.macro _VPF_PUT
	movq	$1, %rax
	movl	VPF_OFF_FD(%rbp), %edi
	leaq	.VPF_BUFF(%rip), %rsi
	movq	VPF_OFF_BUFF_LEN(%rbp), %rdx
	syscall	
.endm

.macro _VPF_PERFORM_COPY
	movq	%r12, %rdi
	movq	$' ', %rsi
	movq	VPF_OFF_PAD_AMOUNT(%rbp), %rdx
	call	util_memset
	addq	VPF_OFF_PAD_AMOUNT(%rbp), %r12
	movq	VPF_OFF_PAD_AMOUNT(%rbp), %rax
	addq	%rax, VPF_OFF_BUFF_LEN(%rbp)
	movq	$0, VPF_OFF_PAD_AMOUNT(%rbp)
.endm

.globl vpf86

#
# rdi: format string
# esi: file descriptor
# ...: arguments pushed into the stack (reverse order)
#
# rax: total number of bytes written
#
vpf86:
	pushq	%rbp
	movq	%rsp, %rbp
	subq	$VPF_OFF_FRAME_SIZE, %rsp
	movq	%r12, VPF_OFF_SAVED_R12(%rbp)
	#
	movq	%rdi, VPF_OFF_FORMAT(%rbp)
	movl	%esi, VPF_OFF_FD(%rbp)
	#
	movq	$0, VPF_OFF_TOTAL(%rbp)
	movq	$0, VPF_OFF_BUFF_LEN(%rbp)
	#
	# r12 holds the current write cursor. It is callee-saved, so it
	# survives calls to the helper functions.
	#
	leaq	.VPF_BUFF(%rip), %r12
	#
	movq	%rbp, %rdi
	call	xvargs_init
	#
	movw	$0, VPF_OFF_PAD_TYPE(%rbp)
	movq	$0, VPF_OFF_PAD_SIZE(%rbp)
	movq	$0, VPF_OFF_PAD_AMOUNT(%rbp)
.vpf_cond:
	# set jump address so vpf_flush knows where to resume
	leaq	.vpf_eat(%rip), %rax
	movq	%rax, VPF_OFF_RESUME(%rbp)
	#
	movq	VPF_OFF_BUFF_LEN(%rbp), %rax
	cmpq	.VPF_BUFF_CAP(%rip), %rax
	jae	.vpf_flush
.vpf_eat:
	movq	VPF_OFF_FORMAT(%rbp), %rax
	movzbl	(%rax), %edi
	cmpb	$0, %dil
	je	.vpf_fini
	#
	cmpb	$'%', %dil
	je	.vpf_fmt0
	movb	%dil, (%r12)
	incq	%r12
	incq	VPF_OFF_BUFF_LEN(%rbp)
	incq	VPF_OFF_FORMAT(%rbp)
	jmp	.vpf_cond
.vpf_fmt0:
	# If the format is malformed, VPF_OFF_FORMAT is restored to this
	# value so we do not skip the malformed part; we print it as it is.
	movq	VPF_OFF_FORMAT(%rbp), %rax
	movq	%rax, VPF_OFF_RECOVER(%rbp)
	incq	VPF_OFF_RECOVER(%rbp)
	# %...
	# When this label is reached, VPF_OFF_FORMAT points to the '%';
	# we need the character after it.
	incq	VPF_OFF_FORMAT(%rbp)
	movq	VPF_OFF_FORMAT(%rbp), %rax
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
	movw	%di, VPF_OFF_PAD_TYPE(%rbp)
	#
	incq	VPF_OFF_FORMAT(%rbp)
	movq	VPF_OFF_FORMAT(%rbp), %rax
	movzbl	(%rax), %edi
	cmpb	$'*', %dil
	je	.vpf_fmt2_var
	call	util_isdigit
	cmpq	$1, %rax
	je	.vpf_fmt2_lit
	jmp	.vpf_fmt3
.vpf_fmt2_var:
	call	xvargs_next
	movq	%rax, VPF_OFF_PAD_SIZE(%rbp)
	incq	VPF_OFF_FORMAT(%rbp)	
	jmp	.vpf_fmt3
.vpf_fmt2_lit:	
	movq	VPF_OFF_FORMAT(%rbp), %rdi
	leaq	VPF_OFF_PAD_SIZE(%rbp), %rsi
	call	util_strtod
	addq	%rax, VPF_OFF_FORMAT(%rbp)	
	jmp	.vpf_fmt3
.vpf_fmt3:
	movq	VPF_OFF_FORMAT(%rbp), %rax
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
	movb	$'%', (%r12)
	incq	%r12
	incq	VPF_OFF_BUFF_LEN(%rbp)	
	movq	VPF_OFF_RECOVER(%rbp), %rax
	movq	%rax, VPF_OFF_FORMAT(%rbp)	
	jmp	.vpf_cond	
.vpf_fmt_per:
	movb	$'%', (%r12)
	incq	%r12
	incq	VPF_OFF_BUFF_LEN(%rbp)
	jmp	.vpf_next
.vpf_fmt_chr:
	call	xvargs_next	
	leaq	.VPF_TEMP_BUFF(%rip), %rdi
	movb	%al, (%rdi)	
	movq	$1, VPF_OFF_ARG_LEN(%rbp)
	movq	%rdi, VPF_OFF_ARG_PTR(%rbp)
	jmp	.vpf_fmt_copy_check_bounds
.vpf_fmt_int:
	# VPF_OFF_TMP_LEN is also used as scratch by util_dtostr
	call	xvargs_next
	movq	%rax, %rdi
	leaq	VPF_OFF_TMP_LEN(%rbp), %rsi
	call	util_dtostr
	movq	%rax, VPF_OFF_ARG_PTR(%rbp)
	movq	VPF_OFF_TMP_LEN(%rbp), %rax
	movq	%rax, VPF_OFF_ARG_LEN(%rbp)
	jmp	.vpf_fmt_copy_check_bounds
.vpf_fmt_str:
	call	xvargs_next	
	movq	%rax, VPF_OFF_ARG_PTR(%rbp)
	movq	%rax, %rdi
	call	util_strlen
	movq	%rax, VPF_OFF_ARG_LEN(%rbp)
	jmp	.vpf_fmt_copy_check_bounds
.vpf_fmt_bol:	
	call	xvargs_next
	cmpq	$0, %rax
	je	.vpf_fmt_bol_false
	leaq	.VPF_TRUE_FMT(%rip), %rax
	movq	%rax, VPF_OFF_ARG_PTR(%rbp)
	movq	.VPF_TRUE_LEN(%rip), %rax
	movq	%rax, VPF_OFF_ARG_LEN(%rbp)	
	jmp	.vpf_fmt_copy_check_bounds
.vpf_fmt_bol_false:
	leaq	.VPF_FALSE_FMT(%rip), %rax
	movq	%rax, VPF_OFF_ARG_PTR(%rbp)
	movq	.VPF_FALSE_LEN(%rip), %rax
	movq	%rax, VPF_OFF_ARG_LEN(%rbp)	
	jmp	.vpf_fmt_copy_check_bounds
.vpf_fmt_copy_check_bounds:
	movq	VPF_OFF_ARG_LEN(%rbp), %rdi
	movq	VPF_OFF_PAD_SIZE(%rbp), %rsi
	call	util_max
	#
	leaq	.vpf_fmt_copy_check_padding(%rip), %rdi
	movq	%rdi, VPF_OFF_RESUME(%rbp)
	# bytes left in the buffer + max_length < .VPF_BUFF_CAP (?)
	movq	%rax, %rbx
	movq	VPF_OFF_BUFF_LEN(%rbp), %rax
	addq	%rbx, %rax
	cmpq	.VPF_BUFF_CAP(%rip), %rax
	jae	.vpf_flush
.vpf_fmt_copy_check_padding:
	xorq	%rdi, %rdi
	movw	VPF_OFF_PAD_TYPE(%rbp), %di
	cmpw	$0, %di
	je	.vpf_fmt_copy_setup
	# compute padding needed	
	# paddsz - argsz < 0 ? omit : calculate padding needed
	movq	VPF_OFF_PAD_SIZE(%rbp), %rax
	movq	VPF_OFF_ARG_LEN(%rbp), %rbx
	subq	%rbx, %rax
	cmpq	$0, %rax
	jle	.vpf_fmt_copy_setup
	movq	%rax, VPF_OFF_PAD_AMOUNT(%rbp)
	#
	cmpw	$'<', %di
	jne	.vpf_fmt_copy_setup
.vpf_fmt_copy_add_left_padding:
	#
	# NOTE: if any debug is needed replace this macro for the
	# actual code
	#
	_VPF_PERFORM_COPY
.vpf_fmt_copy_setup:
	movq	$0, VPF_OFF_TMP_LEN(%rbp)	
.vpf_fmt_copy_loop:
	movq	VPF_OFF_TMP_LEN(%rbp), %rax
	cmpq	VPF_OFF_ARG_LEN(%rbp), %rax
	je	.vpf_fmt_copy_postlude
	movq	VPF_OFF_ARG_PTR(%rbp), %rdi
	movzbl	(%rdi), %edi
	movb	%dil, (%r12)
	incq	%r12
	incq	VPF_OFF_BUFF_LEN(%rbp)
	incq	VPF_OFF_ARG_PTR(%rbp)
	incq	VPF_OFF_TMP_LEN(%rbp)		
	jmp	.vpf_fmt_copy_loop
.vpf_fmt_copy_postlude:
	movq	VPF_OFF_PAD_AMOUNT(%rbp), %rax
	cmpq	$0, %rax
	je	.vpf_fmt_reset
	#
	# NOTE: if any debug is needed replace this macro for the
	# actual code
	#
	_VPF_PERFORM_COPY
.vpf_fmt_reset:
	movw	$0, VPF_OFF_PAD_TYPE(%rbp)
	movq	$0, VPF_OFF_PAD_SIZE(%rbp)
	jmp	.vpf_next
.vpf_next:
	incq	VPF_OFF_FORMAT(%rbp)
	jmp	.vpf_cond
.vpf_flush:
	_VPF_PUT
	#
	movq	VPF_OFF_BUFF_LEN(%rbp), %rax
	addq	%rax, VPF_OFF_TOTAL(%rbp)
	#
	movq	$0, VPF_OFF_BUFF_LEN(%rbp)
	leaq	.VPF_BUFF(%rip), %r12
	movq	VPF_OFF_RESUME(%rbp), %rax
	jmp	*%rax
.vpf_fini:
	_VPF_PUT
.vpf_ret:	
	movq	VPF_OFF_BUFF_LEN(%rbp), %rax
	addq	%rax, VPF_OFF_TOTAL(%rbp)
	call	xvargs_fini
	movq	VPF_OFF_TOTAL(%rbp), %rax
	movq	VPF_OFF_SAVED_R12(%rbp), %r12
	leave
	ret
