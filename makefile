AS := as
LD := ld

FILES := deps/isdigit.s deps/strtod.s deps/xvargs.s deps/dtostr.s deps/max.s deps/memset.s deps/strlen.s \
         dummy.s vpf86.s
UNIT_FILES := $(filter-out test/test.s,$(FILES)) units.s
FINAL := vpf86
OUT   := obj

AS_FLAGS :=
LD_FLAGS := -g

.PHONY: clean all units

all: $(FINAL)

$(FINAL): $(OUT)
	$(LD) $< -o $@
$(OUT): $(FILES)
	$(AS) $^ -o $@
units: units.o
	$(LD) $< -o $@
units.o: $(UNIT_FILES)
	$(AS) $^ -o $@
clean:
	rm -f $(OUT) $(FINAL) units units.o
