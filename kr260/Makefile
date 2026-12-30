.PHONY: all eval_latency test clean

all:
	ruby create_prj.rb
	vivado -mode batch -source ./create_prj.tcl

eval_latency:
	ruby create_prj_eval_latency.rb
	vivado -mode batch -source ./create_prj_eval_latency.tcl

# Run all testbenches with Icarus Verilog and GHDL (Vivado is not required)
test:
	$(MAKE) -C tb

clean:
	-rm -rf prj prj_eval_latency
