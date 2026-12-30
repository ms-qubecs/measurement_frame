# Run testbenches with Icarus Verilog and GHDL (Vivado is not required)
#
#   make                    run all testbenches
#   make tb_mff_sender      run a testbench
#   make tb_mff_sender DUMP=1   also generate build/tb_mff_sender.vcd (.ghw for tb_top_*)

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
	  tb_mff_sender_storage \
	  tb_eval_latency_sender \
	  tb_mff_receiver \
	  tb_mff_sender_etherout \
	  tb_mff_sender \
	  tb_mff_sender_wrapper
VHDL_TBS := tb_top_kr260 tb_top_kr260_mff_eval_latency
TBS := $(SV_TBS) $(VHDL_TBS)

LIB_SRCS  := $(filter-out $(SRC)/top_%,$(wildcard $(SRC)/*.v $(SRC)/*.sv))
LIB_SRCS  += ether_sink.sv upl_host.sv models/xpm_models.sv models/ip_models.sv
DUT_tb_top_kr260                  := $(SRC)/top_kr260_mff_sender.vhd
DUT_tb_top_kr260_mff_eval_latency := $(SRC)/top_kr260_mff_eval_latency.vhd

.PHONY: all clean $(TBS)

all:
	@failed=""; \
	for t in $(TBS); do $(MAKE) --no-print-directory $$t || failed="$$failed $$t"; done; \
	if [ -n "$$failed" ]; then echo "FAILED:$$failed"; exit 1; fi; \
	echo "all testbenches passed"

$(BUILD):
	mkdir -p $@

# to check the build ID, which is given by create_prj*.rb in Vivado
tb_ctrl_upl_parser: IVFLAGS := -DBUILD_ID_HEX=1234abc1

$(SV_TBS): | $(BUILD)
	@rm -f $(BUILD)/$@.log
	@$(IVERILOG) -g2012 -I. $(IVFLAGS) $(if $(DUMP),'-DDUMP="$(BUILD)/$@.vcd"') -s $@ -o $(BUILD)/$@.vvp $@.sv $(LIB_SRCS)
	@$(VVP) -N $(BUILD)/$@.vvp > $(BUILD)/$@.log 2>&1; \
	status=$$?; \
	cat $(BUILD)/$@.log; \
	[ $$status -eq 0 ] && grep -q '^TB_PASS' $(BUILD)/$@.log

$(VHDL_TBS): | $(BUILD)
	@rm -f $(BUILD)/$@.log
	@mkdir -p $(BUILD)/$@.work
	@$(GHDL) -a --std=08 --workdir=$(BUILD)/$@.work models/top_kr260_stubs.vhd $(DUT_$@) $@.vhd
	@$(GHDL) -e --std=08 --workdir=$(BUILD)/$@.work -o $(BUILD)/$@ $@
	@$(GHDL) -r --std=08 --workdir=$(BUILD)/$@.work $@ --ieee-asserts=disable-at-0 \
	  $(if $(DUMP),--wave=$(BUILD)/$@.ghw) > $(BUILD)/$@.log 2>&1; \
	status=$$?; \
	cat $(BUILD)/$@.log; \
	[ $$status -eq 0 ] && grep -q 'TB_PASS' $(BUILD)/$@.log

clean:
	-rm -rf $(BUILD)
