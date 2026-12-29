// Common utilities for the self-checking testbenches.
// The including module must declare the signal "clk" beforehand.

`ifndef TB_COMMON_MACROS
`define TB_COMMON_MACROS
`define CHECK(cond, msg) \
    begin \
	tb_checks = tb_checks + 1; \
	if((cond) !== 1'b1) begin \
	    tb_errors = tb_errors + 1; \
	    $display("[%0t] ERROR: %s", $time, msg); \
	end \
    end
`define CHECK_EQ(actual, expected, msg) \
    begin \
	tb_checks = tb_checks + 1; \
	if((^(expected)) === 1'bx) begin \
	    tb_errors = tb_errors + 1; \
	    $display("[%0t] ERROR: %s: undefined bits in the expected value", $time, msg); \
	end else if((actual) !== (expected)) begin \
	    tb_errors = tb_errors + 1; \
	    $display("[%0t] ERROR: %s: actual=%0h expected=%0h", $time, msg, actual, expected); \
	end \
    end
`endif

integer tb_checks = 0;
integer tb_errors = 0;

// +vcd=<file> dumps waveforms
reg [8*256-1:0] tb_vcd_file;
initial begin
    if($value$plusargs("vcd=%s", tb_vcd_file)) begin
	$dumpfile(tb_vcd_file);
	$dumpvars;
    end
end

task wait_clk(input integer n);
    repeat(n) @(posedge clk);
endtask

// run.sh judges the result by the line "TEST PASSED"
task tb_finish;
    begin
	if(tb_errors == 0 && tb_checks > 0)
	  $display("TEST PASSED (%0d checks)", tb_checks);
	else
	  $display("TEST FAILED (%0d errors / %0d checks)", tb_errors, tb_checks);
	$finish;
    end
endtask

task tb_watchdog(input integer cycles);
    begin
	wait_clk(cycles);
	$display("[%0t] ERROR: timeout", $time);
	$display("TEST FAILED (timeout)");
	$finish;
    end
endtask
