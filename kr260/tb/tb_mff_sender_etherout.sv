// Testbench for mff_sender_etherout
//  - conversion of a 352bit frame descriptor to an Ethernet frame
//  - Request/Ack handshake, order of queued frames
//  - wait_const: idle clocks inserted between frames
`timescale 1ns/1ps
`default_nettype none

module tb_mff_sender_etherout;
    reg clk = 0;
    always #2 clk = ~clk;

    `include "tb_common.svh"

    reg [63:0] tick_counter = 64'hFEDC_BA98_0000_0000;
    always @(posedge clk) tick_counter <= tick_counter + 1;

    `include "ether_sink.svh"

    reg reset = 1;
    reg ether_frame_we = 0;
    reg [351:0] ether_frame_din = 0;
    reg [15:0] wait_const = 0;

    mff_sender_etherout dut
      (
       .clk(clk), .reset(reset),
       .ether_frame_we(ether_frame_we), .ether_frame_din(ether_frame_din),
       .ether_out_data(ether_out_data), .ether_out_req(ether_out_req),
       .ether_out_en(ether_out_en), .ether_out_ack(ether_out_ack),
       .tick_counter(tick_counter), .wait_const(wait_const)
       );

    task push(input integer n);
	begin
	    ether_frame_we <= 1;
	    ether_frame_din <= {48'h020000000000 + n, 48'hFCE498100001 + n,
				16'h3434, 16'h0002 + n[15:0],
				32'h13579BDF, n, 32'hA0B0C0D0 + n, 32'h00110040 + n, 32'h00220001 + n,
				32'h89ABCDEF ^ n, 32'h01234567 + n};
	    @(posedge clk);
	    ether_frame_we <= 0;
	end
    endtask

    task check_frame(input integer f, input integer n);
	ether_check_mff(f, 48'h020000000000 + n, 48'hFCE498100001 + n, 16'h3434, 16'h0002 + n,
			{32'h13579BDF, n}, 32'hA0B0C0D0 + n, 32'h00110040 + n, 32'h00220001 + n,
			{32'h89ABCDEF ^ n, 32'h01234567 + n});
    endtask

    task do_reset;
	begin
	    reset <= 1;
	    wait_clk(5);
	    reset <= 0;
	    wait_clk(30); // reset sequence of the FIFO
	end
    endtask

    // Clocks from the last word of a frame to the next Request
    function integer gap(input integer f);
	gap = ether_req_tick[f] - ether_get_tick(f - 1, 4);
    endfunction

    integer i, base, gap0;

    initial begin
	do_reset;
	`CHECK_EQ(ether_out_req, 1'b0, "no request without frames")
	`CHECK_EQ(ether_out_en, 1'b0, "no enable without frames")
	`CHECK_EQ(ether_out_data, 128'd0, "data is zero while idle")

	// Single frame with various Ack delays
	for(i = 0; i < 5; i = i + 1) begin
	    ether_ack_delay = i * 7;
	    push(i);
	    ether_wait_frames(i + 1);
	    check_frame(i, i);
	end
	wait_clk(100);
	`CHECK_EQ(ether_frames, 5, "each frame is sent only once")

	// Queue 500 frames without Ack, then drain them
	base = ether_frames;
	ether_ack_delay = 0;
	ether_ack_enable = 0;
	for(i = 0; i < 500; i = i + 1) push(1000 + i);
	wait_clk(100);
	`CHECK_EQ(ether_frames, base, "no frame is sent without Ack")
	`CHECK_EQ(ether_out_req, 1'b1, "request is kept without Ack")
	ether_ack_enable = 1;
	ether_wait_frames(base + 500);
	for(i = 0; i < 500; i = i + 1) check_frame(base + i, 1000 + i);
	gap0 = gap(base + 2);

	// wait_const
	wait_const <= 100;
	wait_clk(2);
	base = ether_frames;
	for(i = 0; i < 5; i = i + 1) push(2000 + i);
	ether_wait_frames(base + 5);
	for(i = 0; i < 5; i = i + 1) check_frame(base + i, 2000 + i);
	$display("gap between frames: %0d clocks (wait_const=0), %0d clocks (wait_const=100)",
		 gap0, gap(base + 2));
	for(i = 2; i < 5; i = i + 1)
	  `CHECK_EQ(gap(base + i) - gap0, 100, "gap is extended by wait_const")

	// Reset discards queued frames
	wait_const <= 0;
	wait_clk(200);
	ether_ack_enable = 0;
	base = ether_frames;
	for(i = 0; i < 10; i = i + 1) push(3000 + i);
	wait_clk(10);
	do_reset;
	`CHECK_EQ(ether_out_req, 1'b0, "request is canceled by reset")
	ether_ack_enable = 1;
	wait_clk(200);
	`CHECK_EQ(ether_frames, base, "queued frames are discarded by reset")
	push(4000);
	ether_wait_frames(base + 1);
	check_frame(base, 4000);

	tb_finish;
    end

    initial tb_watchdog(200000);

endmodule // tb_mff_sender_etherout

`default_nettype wire
