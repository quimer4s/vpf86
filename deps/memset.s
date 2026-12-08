.section .text

.globl util_memset

# rdi: chunk of memory
# rsi: byte to fill with
# rdx: n bytes
#
# note: it is responability of the caller checking n is within bounds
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
