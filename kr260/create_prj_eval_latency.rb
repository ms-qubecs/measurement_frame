require './vivado_util.rb'
require './build_info.rb'

def main()
  dir="prj_eval_latency"
  name="prj_eval_latency"
  
  vivado = Vivado.new(dir: dir, name: name, top: "top_kr260_mff_eval_latency")
  #vivado.add_parameters({"general.maxThreads" => 1})
  
  vivado.set_target("xck26-sfvc784-2LV-c")
  vivado.set_board("xilinx.com:kr260_som:part0:1.1")

  vivado.add_sources(["./sources/ctrl_upl_parser.sv",
                      "./sources/eval_latency_sender.sv",
                      "./sources/mff_receiver.sv",
                      "./sources/resetgen.v",
                      "./sources/config_memory_wrapper.v",
                      "./sources/top_kr260_mff_eval_latency.vhd",
                     ])
  vivado.add_sources(["./lib/e7udpip10G_independent_clk_with_user_ether_tx.edn"])

  vivado.add_constraints(["./sources/top_kr260.xdc"])

  build_id = BuildInfo.build_id()
  puts "build ID: #{build_id}"
  BuildInfo.write_constraints("./build_info_eval_latency.xdc", build_id)
  vivado.add_constraints(["./build_info_eval_latency.xdc"])
  vivado.add_verilog_define({"BUILD_ID_HEX" => build_id})

  vivado.add_testbenchs([])
  vivado.add_ipcores(["./ipcores/clk_wiz_0.xci",
                      "./ipcores/config_memory.xci",
                      "./ipcores/ila_config_memory.xci",
                      "./ipcores/ila_ctrl_upl_parser.xci",
                      "./ipcores/xxv_ethernet_0.xci",
                      "./ipcores/vio_0.xci",
                      "./ipcores/ila_ether_snoop.xci",
                      "./ipcores/ila_mff_receiver.xci",
                      ])
  
  vivado.add_bd("./scripts/design_1.tcl", "design_1")
  
  vivado.set_write_hw_platform("./top_kr260_mff_eval_latency.xsa")

  vivado.generate_tcl("create_prj_eval_latency.tcl")
end

main()
