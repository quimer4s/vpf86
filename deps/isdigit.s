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
