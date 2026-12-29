`timescale 1ns/1ps
`default_nettype none

module tb_resetgen;
`include "tb_util.svh"

    localparam RESET_NUM = 20;

    logic reset_n = 1;
    wire reset_out;

    resetgen#(.RESET_NUM(RESET_NUM)) dut(.clk(clk), .reset_n(reset_n), .reset_out(reset_out));

    // Count clock edges with reset_n=1 until reset_out is deasserted.
    task check_release(input string name);
	integer n;
	n = 0;
	while(reset_out !== 0 && n < 10*RESET_NUM) begin
	    @(posedge clk);
	    n = n + 1;
	    #1;
	end
	// the counter has to exceed RESET_NUM (RESET_NUM+1 edges), then 1 edge for the output register
	check_eq(name, n, RESET_NUM + 2);
    endtask

    initial begin
	// power-on: asserted from the initial value, without reset_n
	#1;
	check_eq("asserted at power-on", reset_out, 1);
	check_release("power-on release");

	// stays deasserted, also after the counter saturates
	repeat(RESET_NUM + 300) begin
	    @(posedge clk); #1;
	    if(reset_out !== 0) check_eq("stay deasserted", reset_out, 0);
	end

	// 1-cycle reset_n asserts reset again
	reset_n = 0;
	@(posedge clk); #1;
	check_eq("asserted by reset_n", reset_out, 1);
	reset_n = 1;
	check_release("release after reset_n");

	// reset_n during counting restarts the counter
	reset_n = 0;
	@(posedge clk); #1;
	reset_n = 1;
	repeat(RESET_NUM / 2) @(posedge clk);
	#1 reset_n = 0;
	repeat(5) @(posedge clk);
	#1;
	check_eq("asserted while reset_n is low", reset_out, 1);
	reset_n = 1;
	check_release("release after restart");

	finish_test("tb_resetgen");
    end

endmodule // tb_resetgen

`default_nettype wire
