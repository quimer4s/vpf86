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
