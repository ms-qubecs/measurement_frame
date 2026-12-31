// Common testbench utilities. Include this file *inside* a testbench module.
//
// Provides: clk (250MHz), cycle, check_eq(), finish_test(), and a watchdog.
// Convention: testbenches drive DUT inputs with non-blocking assignments just
// after posedge clk, and sample DUT outputs at posedge clk.

    logic clk = 0;
    always #2 clk = ~clk;

    integer cycle = 0;
    always @(posedge clk) cycle <= cycle + 1;

    integer num_checks = 0;
    integer num_errors = 0;

    task check_eq(input string name, input logic [351:0] actual, input logic [351:0] expected);
	num_checks = num_checks + 1;
	if(actual !== expected) begin
	    num_errors = num_errors + 1;
	    $display("[ERROR] %0t: %s: actual=%0h expected=%0h", $time, name, actual, expected);
	end
    endtask

    // "TB_PASS" is the string which Makefile looks for
    task finish_test(input string name);
	if(num_errors == 0 && num_checks > 0) begin
	    $display("TB_PASS %s (%0d checks)", name, num_checks);
	    $finish;
	end else begin
	    $display("TB_FAIL %s (%0d errors / %0d checks)", name, num_errors, num_checks);
	    $fatal(1);
	end
    endtask

    initial begin
	repeat(5000000) @(posedge clk);
	$display("TB_FAIL timeout");
	$fatal(1);
    end

`ifdef DUMP
    initial begin
	$dumpfile(`DUMP);
	$dumpvars;
    end
`endif
