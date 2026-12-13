# units.s -- self-checking tests for vpf86
#
# vpf86 calling convention (as implemented):
#   rdi = format string
#   esi = file descriptor
#   remaining arguments are pushed on the stack in reverse order
#
# The tests capture vpf86's output in a pipe, compare it byte-for-byte with
# the expected result, and also check the return value (byte count).
#
# Run:
#   as deps/isdigit.s deps/strtod.s deps/xvargs.s deps/dtostr.s \
#      deps/max.s deps/memset.s deps/strlen.s vpf86.s units.s -o units.o
#   ld units.o -o units
#   ./units
#
# Exit status is the number of failed tests.
#
#
# note: this is an AI generated file!

.section .rodata

# ---------------------------------------------------------------- literal
fmt_literal:     .string "hello, world\n"
exp_literal:     .ascii  "hello, world\n"
exp_literal_end:

# ---------------------------------------------------------------- percent
fmt_percent:     .string "100%% sure\n"
exp_percent:     .ascii  "100% sure\n"
exp_percent_end:

# ---------------------------------------------------------------- %d
fmt_int_pos:     .string "[%d]\n"
exp_int_pos:     .ascii  "[42]\n"
exp_int_pos_end:

fmt_int_neg:     .string "[%d]\n"
exp_int_neg:     .ascii  "[-42]\n"
exp_int_neg_end:

fmt_int_zero:    .string "[%d]\n"
exp_int_zero:    .ascii  "[0]\n"
exp_int_zero_end:

fmt_int_min:     .string "[%d]\n"
exp_int_min:     .ascii  "[-9223372036854775808]\n"
exp_int_min_end:

# ---------------------------------------------------------------- %c
fmt_char:        .string "[%c]\n"
exp_char:        .ascii  "[A]\n"
exp_char_end:

# ---------------------------------------------------------------- %s
fmt_str:         .string "[%s]\n"
exp_str:         .ascii  "[hello world]\n"
exp_str_end:

# ---------------------------------------------------------------- %b
fmt_bool_true:   .string "[%b]\n"
exp_bool_true:   .ascii  "[true]\n"
exp_bool_true_end:

fmt_bool_false:  .string "[%b]\n"
exp_bool_false:  .ascii  "[false]\n"
exp_bool_false_end:

# ---------------------------------------------------------------- padding
fmt_pad_left_d:  .string "[%<5d]\n"
exp_pad_left_d:  .ascii  "[   42]\n"
exp_pad_left_d_end:

fmt_pad_right_d: .string "[%>5d]\n"
exp_pad_right_d: .ascii  "[42   ]\n"
exp_pad_right_d_end:

fmt_pad_left_s:  .string "[%<5s]\n"
exp_pad_left_s:  .ascii  "[   hi]\n"
exp_pad_left_s_end:

fmt_pad_right_s: .string "[%>5s]\n"
exp_pad_right_s: .ascii  "[hi   ]\n"
exp_pad_right_s_end:

fmt_pad_left_c:  .string "[%<5c]\n"
exp_pad_left_c:  .ascii  "[    X]\n"
exp_pad_left_c_end:

fmt_pad_right_c: .string "[%>5c]\n"
exp_pad_right_c: .ascii  "[X    ]\n"
exp_pad_right_c_end:

fmt_pad_star:    .string "[%<*d]\n"
exp_pad_star:    .ascii  "[   42]\n"
exp_pad_star_end:

# ---------------------------------------------------------------- multi-arg
fmt_multi:       .string "%d %s %c %b %%\n"
exp_multi:       .ascii  "42 hi X true %\n"
exp_multi_end:

# ---------------------------------------------------------------- large output
fmt_long:        .fill   5000, 1, 'A'
                 .byte   0
exp_long:        .fill   5000, 1, 'A'
exp_long_end:

fmt_4096_str:    .string "%s"
string_4096:     .fill   4096, 1, 'B'
                 .byte   0
exp_4096:        .fill   4096, 1, 'B'
exp_4096_end:

# ---------------------------------------------------------------- width 10
# Regression test for widths containing zero (util_strtod used to reject
# '0' as a digit).
fmt_pad_width10: .string "[%<10d]\n"
exp_pad_width10: .ascii  "[        42]\n"
exp_pad_width10_end:

.section .rodata
msg_ok:            .ascii "ok\n"
msg_fail_prefix:   .ascii "FAIL\nexpected: "
msg_fail_prefix_end:
msg_actual_prefix: .ascii "\nactual:   "
msg_actual_prefix_end:
msg_newline:       .ascii "\n"

.section .bss
.align 8
unit_pipe: .zero 8
unit_buf:  .zero 8192
unit_len:  .zero 8
unit_ret:  .zero 8
unit_pass: .zero 8
unit_fail: .zero 8

.section .text

# Create a pipe.  The write end is unit_pipe+4, the read end unit_pipe+0.
begin_capture:
	pushq	%rbp
	movq	%rsp, %rbp
	movq	$22, %rax			# SYS_pipe
	leaq	unit_pipe(%rip), %rdi
	syscall
	leave
	ret

# Close the write end, read the captured bytes, close the read end.
# Returns the number of bytes read in %rax.
end_capture:
	pushq	%rbp
	movq	%rsp, %rbp
	subq	$16, %rsp

	movq	$3, %rax			# SYS_close
	movl	unit_pipe+4(%rip), %edi
	syscall

	movq	$0, %rax			# SYS_read
	movl	unit_pipe(%rip), %edi
	leaq	unit_buf(%rip), %rsi
	movq	$8192, %rdx
	syscall
	movq	%rax, unit_len(%rip)
	movq	%rax, -8(%rbp)

	movq	$3, %rax			# SYS_close
	movl	unit_pipe(%rip), %edi
	syscall

	movq	-8(%rbp), %rax
	leave
	ret

# rdi = expected bytes, rsi = expected length
# Compares both the return value and captured bytes.
check:
	pushq	%rbp
	movq	%rsp, %rbp
	subq	$32, %rsp
	movq	%rdi, -8(%rbp)
	movq	%rsi, -16(%rbp)

	cmpq	%rsi, unit_ret(%rip)		# return value
	jne	.check_fail
	cmpq	%rsi, unit_len(%rip)		# bytes captured
	jne	.check_fail

	movq	-8(%rbp), %rsi			# expected
	leaq	unit_buf(%rip), %rdi		# actual
	movq	-16(%rbp), %rcx
	repe cmpsb
	jne	.check_fail

	incq	unit_pass(%rip)
	leaq	msg_ok(%rip), %rsi
	movq	$3, %rdx
	movq	$1, %rax			# SYS_write
	movq	$1, %rdi			# stdout
	syscall
	leave
	ret

.check_fail:
	incq	unit_fail(%rip)

	leaq	msg_fail_prefix(%rip), %rsi
	movq	$(msg_fail_prefix_end - msg_fail_prefix), %rdx
	movq	$1, %rax			# SYS_write
	movq	$1, %rdi			# stdout
	syscall

	movq	-8(%rbp), %rsi			# expected
	movq	-16(%rbp), %rdx
	movq	$1, %rax
	movq	$1, %rdi
	syscall

	leaq	msg_actual_prefix(%rip), %rsi
	movq	$(msg_actual_prefix_end - msg_actual_prefix), %rdx
	movq	$1, %rax
	movq	$1, %rdi
	syscall

	leaq	unit_buf(%rip), %rsi		# actual
	movq	unit_len(%rip), %rdx
	movq	$1, %rax
	movq	$1, %rdi
	syscall

	leaq	msg_newline(%rip), %rsi
	movq	$1, %rdx
	movq	$1, %rax
	movq	$1, %rdi
	syscall

	leave
	ret

.globl _start
_start:
	andq	$-16, %rsp

# ---------------------------------------------------------------- literal
	call	begin_capture
	leaq	fmt_literal(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	call	vpf86
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_literal(%rip), %rdi
	movq	$(exp_literal_end - exp_literal), %rsi
	call	check

# ---------------------------------------------------------------- percent
	call	begin_capture
	leaq	fmt_percent(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	call	vpf86
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_percent(%rip), %rdi
	movq	$(exp_percent_end - exp_percent), %rsi
	call	check

# ---------------------------------------------------------------- %d 42
	call	begin_capture
	leaq	fmt_int_pos(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$42
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_int_pos(%rip), %rdi
	movq	$(exp_int_pos_end - exp_int_pos), %rsi
	call	check

# ---------------------------------------------------------------- %d -42
	call	begin_capture
	leaq	fmt_int_neg(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$-42
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_int_neg(%rip), %rdi
	movq	$(exp_int_neg_end - exp_int_neg), %rsi
	call	check

# ---------------------------------------------------------------- %d 0
	call	begin_capture
	leaq	fmt_int_zero(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$0
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_int_zero(%rip), %rdi
	movq	$(exp_int_zero_end - exp_int_zero), %rsi
	call	check

# ---------------------------------------------------------------- %d INT64_MIN
	call	begin_capture
	leaq	fmt_int_min(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	movabsq	$0x8000000000000000, %rax
	pushq	%rax
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_int_min(%rip), %rdi
	movq	$(exp_int_min_end - exp_int_min), %rsi
	call	check

# ---------------------------------------------------------------- %c
	call	begin_capture
	leaq	fmt_char(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$'A'
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_char(%rip), %rdi
	movq	$(exp_char_end - exp_char), %rsi
	call	check

# ---------------------------------------------------------------- %s
	call	begin_capture
	leaq	fmt_str(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	leaq	test_string(%rip), %rax
	pushq	%rax
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_str(%rip), %rdi
	movq	$(exp_str_end - exp_str), %rsi
	call	check

# ---------------------------------------------------------------- %b true
	call	begin_capture
	leaq	fmt_bool_true(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$1
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_bool_true(%rip), %rdi
	movq	$(exp_bool_true_end - exp_bool_true), %rsi
	call	check

# ---------------------------------------------------------------- %b false
	call	begin_capture
	leaq	fmt_bool_false(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$0
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_bool_false(%rip), %rdi
	movq	$(exp_bool_false_end - exp_bool_false), %rsi
	call	check

# ---------------------------------------------------------------- left pad %d
	call	begin_capture
	leaq	fmt_pad_left_d(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$42
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_pad_left_d(%rip), %rdi
	movq	$(exp_pad_left_d_end - exp_pad_left_d), %rsi
	call	check

# ---------------------------------------------------------------- right pad %d
	call	begin_capture
	leaq	fmt_pad_right_d(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$42
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_pad_right_d(%rip), %rdi
	movq	$(exp_pad_right_d_end - exp_pad_right_d), %rsi
	call	check

# ---------------------------------------------------------------- left pad %s
	call	begin_capture
	leaq	fmt_pad_left_s(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	leaq	hi_string(%rip), %rax
	pushq	%rax
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_pad_left_s(%rip), %rdi
	movq	$(exp_pad_left_s_end - exp_pad_left_s), %rsi
	call	check

# ---------------------------------------------------------------- right pad %s
	call	begin_capture
	leaq	fmt_pad_right_s(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	leaq	hi_string(%rip), %rax
	pushq	%rax
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_pad_right_s(%rip), %rdi
	movq	$(exp_pad_right_s_end - exp_pad_right_s), %rsi
	call	check

# ---------------------------------------------------------------- left pad %c
	call	begin_capture
	leaq	fmt_pad_left_c(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$'X'
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_pad_left_c(%rip), %rdi
	movq	$(exp_pad_left_c_end - exp_pad_left_c), %rsi
	call	check

# ---------------------------------------------------------------- right pad %c
	call	begin_capture
	leaq	fmt_pad_right_c(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$'X'
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_pad_right_c(%rip), %rdi
	movq	$(exp_pad_right_c_end - exp_pad_right_c), %rsi
	call	check

# ---------------------------------------------------------------- %<*d
	call	begin_capture
	leaq	fmt_pad_star(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$42				# value
	pushq	$5				# width
	call	vpf86
	addq	$16, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_pad_star(%rip), %rdi
	movq	$(exp_pad_star_end - exp_pad_star), %rsi
	call	check

# ---------------------------------------------------------------- multi-arg
	call	begin_capture
	leaq	fmt_multi(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$1				# %b
	pushq	$'X'				# %c
	leaq	test_string2(%rip), %rax
	pushq	%rax				# %s
	pushq	$42				# %d
	call	vpf86
	addq	$32, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_multi(%rip), %rdi
	movq	$(exp_multi_end - exp_multi), %rsi
	call	check

# ---------------------------------------------------------------- flush
	call	begin_capture
	leaq	fmt_long(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	call	vpf86
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_long(%rip), %rdi
	movq	$(exp_long_end - exp_long), %rsi
	call	check

# ---------------------------------------------------------------- 4096-byte %s
	call	begin_capture
	leaq	fmt_4096_str(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	leaq	string_4096(%rip), %rax
	pushq	%rax
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_4096(%rip), %rdi
	movq	$(exp_4096_end - exp_4096), %rsi
	call	check

# ---------------------------------------------------------------- width 10
	call	begin_capture
	leaq	fmt_pad_width10(%rip), %rdi
	movl	unit_pipe+4(%rip), %esi
	pushq	$42
	call	vpf86
	addq	$8, %rsp
	movq	%rax, unit_ret(%rip)
	call	end_capture
	leaq	exp_pad_width10(%rip), %rdi
	movq	$(exp_pad_width10_end - exp_pad_width10), %rsi
	call	check

# ---------------------------------------------------------------- done
	movq	unit_fail(%rip), %rdi
	movq	$60, %rax			# SYS_exit
	syscall

.section .rodata
test_string:  .string "hello world"
test_string2: .string "hi"
hi_string:    .string "hi"
