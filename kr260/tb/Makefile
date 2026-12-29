# Simulation of kr260/sources with open source tools
#   make            run all testbenches
#   make tb_xxx     run one testbench
#   make tb_xxx VCD=1   also dump build/tb_xxx.vcd
#   make tb_top_kr260 FULL_RESET=1
#                   wait for the whole reset period (3.7M clocks, about 1 minute)

SRC   = ../sources
BUILD = build

IVERILOG = iverilog
VVP      = vvp
GHDL     = ghdl
IVFLAGS  = -g2012 -Wall -Wno-timescale -Iinclude

MODELS = models/xpm_models.sv models/ip_models.sv

RTL_tb_resetgen                = resetgen.v
RTL_tb_config_memory_wrapper   = config_memory_wrapper.v
RTL_tb_dummy_sender_storage    = dummy_sender_storage.sv
RTL_tb_dummy_sender_frame_fifo = dummy_sender_frame_fifo.sv
RTL_tb_ctrl_upl_parser         = ctrl_upl_parser.sv
RTL_tb_eval_latency_sender     = eval_latency_sender.sv
RTL_tb_mff_receiver            = mff_receiver.sv
RTL_tb_mff_sender_etherout     = mff_sender_etherout.sv dummy_sender_frame_fifo.sv
RTL_tb_mff_sender              = mff_sender.sv dummy_sender_storage.sv $(RTL_tb_mff_sender_etherout)
RTL_tb_mff_sender_wrapper      = mff_sender_wrapper.sv ctrl_upl_parser.sv $(RTL_tb_mff_sender)
RTL_tb_top_kr260               = $(RTL_tb_mff_sender_wrapper) mff_receiver.sv config_memory_wrapper.v resetgen.v

EXTRA_tb_top_kr260 = models/top_ip_stubs.sv $(BUILD)/top_kr260.v

TESTS = $(sort $(basename $(wildcard tb_*.sv)))

.PHONY: all clean $(TESTS)
.SECONDARY:

all: $(TESTS)

# vvp does not reflect the test result in the exit status, so check the log.
$(TESTS): %: $(BUILD)/%.vvp
	@echo "== $@"
	@$(VVP) -n $< $(if $(VCD),+vcd=$(BUILD)/$@.vcd) $(if $(FULL_RESET),+full_reset) > $(BUILD)/$@.log 2>&1; \
	 tail -n 20 $(BUILD)/$@.log; \
	 grep -q '^TEST PASSED' $(BUILD)/$@.log && ! grep -q 'ERROR' $(BUILD)/$@.log

.SECONDEXPANSION:
$(BUILD)/%.vvp: %.sv $$(addprefix $(SRC)/,$$(RTL_$$*)) $$(EXTRA_$$*) $(MODELS) $(wildcard include/*.svh) Makefile
	@mkdir -p $(BUILD)
	$(IVERILOG) $(IVFLAGS) -s $* -o $@ $< $(addprefix $(SRC)/,$(RTL_$*)) $(EXTRA_$*) $(MODELS)

# The top module is written in VHDL. Convert it to Verilog, and remove the empty
# modules which GHDL generates for the unbound components.
# GHDL 2.0 writes constants wider than 32 bits as "0101..." without the size, which
# Verilog takes as a character string, so they are rewritten to sized binary literals.
$(BUILD)/top_kr260.v: $(SRC)/top_kr260_mff_sender.vhd Makefile
	@mkdir -p $(BUILD)/ghdl
	$(GHDL) --synth --std=08 --workdir=$(BUILD)/ghdl -Wno-binding --out=verilog $< -e top_kr260 > $@.tmp
	sed -n '/^module top_kr260$$/,$$p' $@.tmp | \
	 perl -pe 's/"([01XZxz]+)"/length($$1) . "\x27b" . $$1/ge' > $@
	@rm -f $@.tmp
	@grep -q '^module top_kr260$$' $@

clean:
	-rm -rf $(BUILD)
