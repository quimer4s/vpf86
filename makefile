AS := as
LD := ld

FILES := deps/isdigit.s deps/strtod.s deps/xvargs.s deps/dtostr.s deps/max.s deps/memset.s deps/strlen.s \
         test/test.s vpf86.s
FINAL := vpf86
OUT   := obj

AS_FLAGS :=
LD_FLAGS := -g

.PHONY: clean all

all: $(FINAL)

$(FINAL): $(OUT)
	$(LD) $< -o $@
$(OUT): $(FILES)
	$(AS) $^ -o $@
clean:
	rm -f $(OUT) $(FINAL)
