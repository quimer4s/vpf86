# single/vpf86.s -- amalgamated vpf86 + dependencies
#
# Generated from:
#   vpf86.s
#   deps/isdigit.s
#   deps/strtod.s
#   deps/xvargs.s
#   deps/dtostr.s
#   deps/max.s
#   deps/memset.s
#   deps/strlen.s
#
# Build:
#   as single/vpf86.s your_program.s -o program.o
#   ld program.o -o program

# =====================================================================
# vpf86.s
# =====================================================================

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

# =====================================================================

# deps/isdigit.s

# =====================================================================


# isdigit - like, literally!
#
# tells whether a byte given is a digit [0-9] or not
#
# juan diego pm

.section .text

.globl util_isdigit

#
# rdi: byte
#
# rax: 0 if it is not, 1 if it is
#
util_isdigit:
	cmpb	$48, %dil
	jl	.isdig_no
	cmpb	$57, %dil
	jg	.isdig_no
	movq	$1, %rax
.isdig_fini:
	ret
.isdig_no:
	movq	$0, %rax
	jmp	.isdig_fini

# =====================================================================

# deps/strtod.s

# =====================================================================


# strtod - string to integer
#
# turns a buffer into its integer version
# "123" turns into 123
#
# juan diego pm

.section .text
.globl util_strtod

#
# rdi: source (string)
# rsi: pointer where result will be saved
#
# rax: number of bytes ran within source
#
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
	cmpb	$'0', %dil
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

# =====================================================================

# deps/xvargs.s

# =====================================================================


# xvargs - variadic arguments
#
# implements variadic arguments in x86_64 so functions can take
# several arguments and defines a way in which the arguments should
# be processed
#
# juan diego pm

.section .rodata
	.XVARGS_THREAD_SAFE_ERR_MSG: .string "xvargs: xvargs is not thread-safe\n"
	.XVARGS_THREAD_SAFE_ERR_LEN: .quad   34

	.XVARGS_NO_SET_UP_ERR_MSG: .string "xvargs: call xvargs_init first\n"
	.XVARGS_NO_SET_UP_ERR_LEN: .quad    31

	# when xvargs_init is called, it points to the address of the last rbp
	# pushed into the stack, but since calling a function also pushes the
	# return address, we need to skip that part:
	#
	# 2nd arg
	# 1st arg   <--------. +8 = +16
	# return addr        | +8
	# pushed rbp    (given via rdi)
	#
	#
	.XVARGS_INIT_OFFSET: .quad 16

.section .bss
	.XVARGS_REF_RBP: .zero 8
	.XVARGS_OFFSET:  .zero 8

.section .text

.globl xvargs_init
.globl xvargs_next
.globl xvargs_fini

#
# no args, no return
#
xvargs_init:
	movq	.XVARGS_REF_RBP(%rip), %rax
	cmpq	$0, %rax
	jne	.xvargs_err_thread_safe
	addq	.XVARGS_INIT_OFFSET(%rip), %rdi
	movq	%rdi, .XVARGS_REF_RBP(%rip)
.xvargs_init_ret:
	ret
#
# no args, no return
#
xvargs_next:
	movq	.XVARGS_REF_RBP(%rip), %rax
	cmpq	$0, %rax
	jz	.xvargs_no_setup_err	
	movq	.XVARGS_REF_RBP(%rip), %rax
	movq	.XVARGS_OFFSET(%rip), %rcx
	movq	(%rax, %rcx, 8), %rax
	incq	.XVARGS_OFFSET(%rip)
	ret
#
# no args, no return
#
xvargs_fini:
	movq	$0, .XVARGS_REF_RBP(%rip)
	movq	$0, .XVARGS_OFFSET(%rip)
	ret
.xvargs_err_thread_safe:
	movq	$1, %rax
	movq	$2, %rdi
	leaq	.XVARGS_THREAD_SAFE_ERR_MSG(%rip), %rsi
	movq	.XVARGS_THREAD_SAFE_ERR_LEN(%rip), %rdx
	syscall
	movq	$60, %rax
	movq	$1, %rdi
	syscall
.xvargs_no_setup_err:
	movq	$1, %rax
	movq	$2, %rdi
	leaq	.XVARGS_NO_SET_UP_ERR_MSG(%rip), %rsi
	movq	.XVARGS_NO_SET_UP_ERR_LEN(%rip), %rdx
	syscall
	movq	$60, %rax
	movq	$1, %rdi
	syscall

# =====================================================================

# deps/dtostr.s

# =====================================================================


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

# =====================================================================

# deps/max.s

# =====================================================================


# max - maximum
#
# takes the maximum between two numbers
#
# juan diego pm

.section .text

.globl util_max

#
# rdi: number 1
# rsi: number 2
#
# rax: the biggest number
#
util_max:
	cmpq	%rdi, %rsi
	jg	.max_rsi
	movq	%rdi, %rax
	ret
.max_rsi:
	movq	%rsi, %rax
	ret

# =====================================================================

# deps/memset.s

# =====================================================================


# memset - memory setter
#
# fills a region of memory with an specific
# byte (c) value within a range (n)
#
# note: it is responability of the caller checking n
#       is within bounds
#
# juan diego pm

.section .text

.globl util_memset

#
# rdi: chunk of memory
# rsi: byte to fill with (c)
# rdx: range (n)
#
# no return
#
util_memset:
	pushq	%rbp
	movq	%rsp, %rbp
	subq	$8, %rsp
	movq	$0, -8(%rbp)
.memset_loop:
	movq	-8(%rbp), %rax
	cmpq	%rdx, %rax
	jae	.memset_fini
	movb	%sil, (%rdi, %rax)
	incq	-8(%rbp)
	jmp	.memset_loop
.memset_fini:
	leave
	ret

# =====================================================================

# deps/strlen.s

# =====================================================================


# strlen - string length (null terminated)
#
# indicates the number of bytes a string has before
# reaching null byte (\0)
#
# juan diego pm

.section  .text

.globl util_strlen

#
# rdi: string
#
# rax: string's length
#
util_strlen:
	pushq	%rbp
	movq	%rsp, %rbp
	
	movq	%rdi, -8(%rbp)
	movq	$0, -16(%rbp)
.strlen_loop:
	movq	-8(%rbp), %rax
	movzbl	(%rax), %edi
	cmpb	$0, %dil
	je	.strlen_fini	
	incq	-8(%rbp)
	incq	-16(%rbp)
	jmp	.strlen_loop
.strlen_fini:
	movq	-16(%rbp), %rax
	leave
	ret
