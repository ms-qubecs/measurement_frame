# Run testbenches with Icarus Verilog and GHDL (Vivado is not required)
#
#   make                    run all testbenches
#   make tb_mff_sender      run a testbench
#   make tb_mff_sender DUMP=1   also generate build/tb_mff_sender.vcd (.ghw for tb_top_kr260)

IVERILOG ?= iverilog
VVP      ?= vvp
GHDL     ?= ghdl

SRC   := ../sources
BUILD := build

SV_TBS := tb_resetgen \
	  tb_config_memory_wrapper \
	  tb_ctrl_upl_parser \
	  tb_dummy_sender_frame_fifo \
	  tb_dummy_sender_storage \
	  tb_eval_latency_sender \
	  tb_mff_receiver \
	  tb_mff_sender_etherout \
	  tb_mff_sender \
	  tb_mff_sender_wrapper
VHDL_TBS := tb_top_kr260
TBS := $(SV_TBS) $(VHDL_TBS)

LIB_SRCS  := $(filter-out $(SRC)/top_%,$(wildcard $(SRC)/*.v $(SRC)/*.sv))
LIB_SRCS  += ether_sink.sv upl_host.sv models/xpm_models.sv models/ip_models.sv
VHDL_SRCS := models/top_kr260_stubs.vhd $(SRC)/top_kr260_mff_sender.vhd tb_top_kr260.vhd

.PHONY: all clean $(TBS)

all:
	@failed=""; \
	for t in $(TBS); do $(MAKE) --no-print-directory $$t || failed="$$failed $$t"; done; \
	if [ -n "$$failed" ]; then echo "FAILED:$$failed"; exit 1; fi; \
	echo "all testbenches passed"

$(BUILD):
	mkdir -p $@

$(SV_TBS): | $(BUILD)
	@$(IVERILOG) -g2012 -I. $(if $(DUMP),'-DDUMP="$(BUILD)/$@.vcd"') -s $@ -o $(BUILD)/$@.vvp $@.sv $(LIB_SRCS)
	@$(VVP) -N $(BUILD)/$@.vvp > $(BUILD)/$@.log 2>&1; cat $(BUILD)/$@.log; grep -q '^TB_PASS' $(BUILD)/$@.log

tb_top_kr260: | $(BUILD)
	@$(GHDL) -a --std=08 --workdir=$(BUILD) $(VHDL_SRCS)
	@$(GHDL) -e --std=08 --workdir=$(BUILD) -o $(BUILD)/$@ $@
	@$(GHDL) -r --std=08 --workdir=$(BUILD) $@ --ieee-asserts=disable-at-0 \
	  $(if $(DUMP),--wave=$(BUILD)/$@.ghw) > $(BUILD)/$@.log 2>&1; \
	cat $(BUILD)/$@.log; grep -q 'TB_PASS' $(BUILD)/$@.log

clean:
	-rm -rf $(BUILD)
