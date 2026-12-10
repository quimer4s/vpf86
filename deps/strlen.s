.section  .text

.globl util_strlen

# rdi: string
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
