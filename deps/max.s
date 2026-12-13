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
