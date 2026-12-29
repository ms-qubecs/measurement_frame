// Testbench for resetgen
//  - reset_out is asserted from power-on
//  - reset_out is released RESET_NUM+2 clocks after reset_n is deasserted
//  - reset_n restarts the sequence, even in the middle of counting
`timescale 1ns/1ps
`default_nettype none

module tb_resetgen;
    localparam RESET_NUM = 50;

    reg clk = 0;
    always #2 clk = ~clk;

    reg reset_n = 0;
    wire reset_out;

    `include "tb_common.svh"

    resetgen #(.RESET_NUM(RESET_NUM)) dut(.clk(clk), .reset_n(reset_n), .reset_out(reset_out));

    // Release reset_n and count the clock edges until reset_out is released
    task check_release(input [8*32-1:0] name);
	integer n;
	begin
	    @(negedge clk);
	    reset_n = 1;
	    n = 0;
	    while(reset_out === 1'b1 && n < RESET_NUM * 10) begin
		@(negedge clk);
		n = n + 1;
	    end
	    $display("%0s: released after %0d clocks", name, n);
	    `CHECK_EQ(n, RESET_NUM + 2, "reset length")
	end
    endtask

    initial begin
	#1 `CHECK_EQ(reset_out, 1'b1, "asserted from power-on")
	repeat(RESET_NUM * 2) begin
	    @(negedge clk);
	    `CHECK_EQ(reset_out, 1'b1, "asserted while reset_n = 0")
	end
	check_release("power-on");

	// Must not be asserted again, beyond the saturation of the counter
	repeat(RESET_NUM * 10) begin
	    @(negedge clk);
	    `CHECK_EQ(reset_out, 1'b0, "stays released")
	end

	// Reset again by a single-cycle pulse
	reset_n = 0;
	@(negedge clk);
	`CHECK_EQ(reset_out, 1'b1, "asserted again by reset_n")
	check_release("second reset");

	// Restart in the middle of counting
	reset_n = 0;
	@(negedge clk);
	reset_n = 1;
	repeat(RESET_NUM / 2) @(negedge clk);
	`CHECK_EQ(reset_out, 1'b1, "still counting")
	reset_n = 0;
	@(negedge clk);
	check_release("restart while counting");

	tb_finish;
    end

    initial tb_watchdog(100000);

endmodule // tb_resetgen

`default_nettype wire
