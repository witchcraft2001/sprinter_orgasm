SJASMPLUS ?= sjasmplus

OUT_DIR := out
DIST_DIR := distr
TARGET := $(OUT_DIR)/orgasm.exe
WIN0 := $(OUT_DIR)/win0.bin
WIN1 := $(OUT_DIR)/win1.bin
UNPACKED_TARGET := $(OUT_DIR)/orgunpk.exe
IMAGE := $(DIST_DIR)/orgasm.img
ZIP := $(DIST_DIR)/orgasm.zip
SRC := orgasm.asm
LOADER_SRC := orgload.asm
DEPS := \
	win1_rt.asm \
	overlay.asm \
	scanstr.asm \
	scancmnd.asm \
	d_mnem.asm \
	d_cmnd.asm \
	d_oprnd.asm \
	d_label.asm \
	calc.asm \
	util.asm \
	error.asm

.PHONY: all unpacked image package dist clean distclean

all: $(TARGET)

$(WIN0) $(WIN1): $(SRC) $(DEPS) | $(OUT_DIR)
	$(SJASMPLUS) -DORGASM_HOST_BUILD $(SRC)

$(TARGET): $(LOADER_SRC) $(WIN0) $(WIN1) | $(OUT_DIR)
	$(SJASMPLUS) -DORGASM_HOST_BUILD --raw=$@ $(LOADER_SRC)

$(UNPACKED_TARGET): $(TARGET)
	cp $(TARGET) $(UNPACKED_TARGET)

unpacked: $(UNPACKED_TARGET)

$(OUT_DIR):
	mkdir -p $@

image: $(TARGET)
	tools/image.sh $(TARGET) $(IMAGE)

package: $(TARGET)
	tools/package.sh $(TARGET) $(ZIP)

dist: image package

clean:
	rm -rf $(OUT_DIR)

distclean: clean
	rm -rf $(DIST_DIR)
