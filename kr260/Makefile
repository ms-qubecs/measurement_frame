
all:
	ruby create_prj.rb
	vivado -mode batch -source ./create_prj.tcl

eval_latency:
	ruby create_prj_eval_latency.rb
	vivado -mode batch -source ./create_prj_eval_latency.tcl

clean:
	-rm -rf prj prj_eval_latency
