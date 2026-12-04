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
	# -38(%rbp): is there padding? (fmt1 phase)
	# -46(%rbp): padding size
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
.process:
	movq	-8(%rbp), %rax
	movzbl	(%rax), %edi
	cmpb	$0, %dil
	je	.fini
	cmpb	$'%', %dil
	je	.fmt1
	# store non-format character into the buffer & increment
	movq	-20(%rbp), %rax
	movb	%dil, (%rax)
	incq	-28(%rbp)
	incq	-20(%rbp)
	#
	incq	-8(%rbp)
	jmp	.loop
.fmt1:
	movw	$1, -38(%rbp)
	# there are three epochs for formating part:
	# 1. is there a padding indicator? (number or * symbol)
	# 2. if (1), is it left or right padding?
	# 3. what format is indicated?
	incq	-8(%rbp)
	movq	-8(%rbp), %rax
	movzbl	(%rax), %edi	
	#
	call	util_isdigit
	cmpq	$1, %rax
	je	.fmt1_parse
	#
	cmpb	$'*', %dil
	je	.fmt1_xvargs
	# if this is reached, no padding was set
	movw	$0, -38(%rbp)
	jmp	.fmt2
.fmt1_parse:
	movq	-8(%rbp), %rdi
	leaq	-46(%rbp), %rsi
	call	util_strtod
	# update -8(%rbp) to the new offset (rax)
	addq	%rax, -8(%rbp)
	jmp	.fmt2
.fmt1_xvargs:
	call	xvargs_next
	movq	%rax, -46(%rbp)
	# only increase by one '*' character
	incq	-8(%rbp)
	jmp	.fmt2
.fmt2:
	xorq	%rax, %rax
	movw	-38(%rbp), %ax
	cmpw	$0, %ax
	je	.fmt3
	movq	-8(%rbp), %rax
	movzbl	(%rax), %edi
	# now -38(%rbp) no longer is 1 or 0 but the padding type
	# so we do not waste memory saying there's padding and its
	# type
	movw	%di, -38(%rbp)
	cmpb	$'<', %dil
	je	.fmt2_next
	cmpb	$'>', %dil
	je	.fmt2_next

	movq	$60, %rax	# TODO: ignore the whole padding
	movq	$-1, %rdi	# and do it normal
	syscall
	# < "abc "
	# > " abc"

.fmt2_next:
	incq	-8(%rbp)
	jmp	.fmt3
.fmt3:
	movq	-8(%rbp), %rax
	movzbl	(%rax), %edi
	#
	cmpb	$'%', %dil
	je	.fmt3_per
	cmpb	$'c', %dil
	je	.fmt3_chr
	cmpb	$'d', %dil
	je	.fmt3_int
	cmpb	$'s', %dil
	je	.fmt3_str
	cmpb	$'b', %dil
	je	.fmt3_bol

	# TODO: figure out a way to ignore

#
# TODO; have a way in which we can proof left bytes are enough
#
.fmt3_per:
	movq	-20(%rbp), %rax
	movb	$'%', (%rax)
	incq	-28(%rbp)
	incq	-20(%rbp)
	jmp	.continue


.fmt3_int:
.fmt3_chr:
.fmt3_int:
.fmt3_str:
.fmt3_bol:


.continue:
	incq	-8(%rbp)
	jmp	.loop

	

.flush:
	_FPF_SPIT
	_FPF_SET
	incq	-36(%rbp)
	jmp	.process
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
