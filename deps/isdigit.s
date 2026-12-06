.section .text

.globl util_isdigit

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
