// Testbench for eval_latency_sender
//  - header fields, frame length (including FCS) and number of words for various payload sizes
//  - the tick counter is embedded at the head of the payload
//  - parameters are latched at kick, kick is edge sensitive and ignored while busy
`timescale 1ns/1ps
`default_nettype none

module tb_eval_latency_sender;
    reg clk = 0;
    always #2 clk = ~clk;

    `include "tb_common.svh"

    reg [63:0] tick_counter = 64'h0123_4567_89AB_0000;
    always @(posedge clk) tick_counter <= tick_counter + 1;

    `include "ether_sink.svh"

    reg reset = 1;
    reg kick = 0;
    wire busy;
    reg [47:0] destination_addr = 0, source_addr = 0;
    reg [15:0] ether_type = 0, mff_version = 0;
    reg [63:0] step_id = 0;
    reg [31:0] device_id = 0, num_qubits = 0, num_info_bits = 0, num_of_bytes = 0;

    eval_latency_sender dut
      (
       .clk(clk), .reset(reset), .kick(kick), .busy(busy),
       .destination_addr(destination_addr), .source_addr(source_addr),
       .ether_type(ether_type), .mff_version(mff_version), .step_id(step_id),
       .device_id(device_id), .num_qubits(num_qubits), .num_info_bits(num_info_bits),
       .num_of_bytes(num_of_bytes), .tick_counter(tick_counter),
       .ether_out_data(ether_out_data), .ether_out_req(ether_out_req),
       .ether_out_en(ether_out_en), .ether_out_ack(ether_out_ack)
       );

    task set_params(input integer n);
	begin
	    destination_addr <= 48'h020000000001 + n;
	    source_addr      <= 48'hFCE498100001 + n;
	    ether_type       <= 16'h3434 + n;
	    mff_version      <= 16'h0002 + n;
	    step_id          <= 64'h1122334455667788 + n;
	    device_id        <= 32'h99AABBCC + n;
	    num_qubits       <= 32'h00010040 + n;
	    num_info_bits    <= 32'h00020001 + n;
	end
    endtask

    task check_frame(input integer f, input integer n, input integer bytes);
	integer payload, words, i;
	reg [47:0] dest, src;
	reg [63:0] step, tick;
	reg [31:0] dev;
	reg [15:0] type_, version;
	begin
	    dest = 48'h020000000001 + n;
	    src  = 48'hFCE498100001 + n;
	    type_ = 16'h3434 + n;
	    version = 16'h0002 + n;
	    step = 64'h1122334455667788 + n;
	    dev  = 32'h99AABBCC + n;
	    payload = (bytes < 24) ? 24 : bytes;
	    // 6-byte length + 36-byte header + payload, in 16-byte words. At least 5 words.
	    words = (6 + 36 + payload + 15) / 16;
	    if(words < 5) words = 5;

	    `CHECK_EQ(ether_len[f], words, "number of words")
	    `CHECK_EQ(ether_get(f, 0), ({48'd40 + payload, dest, src[47:16]}), "word0")
	    `CHECK_EQ(ether_get(f, 1), ({src[15:0], type_, version, step, dev[31:16]}), "word1")
	    // the tick is sampled when Ack is received, one cycle before word0 is observed
	    tick = ether_get_tick(f, 0) - 1;
	    `CHECK_EQ(ether_get(f, 2), ({dev[15:0], 32'h00010040 + n, 32'h00020001 + n, tick[63:16]}), "word2")
	    `CHECK_EQ(ether_get(f, 3), ({tick[15:0], 112'd0}), "word3")
	    for(i = 4; i < words; i = i + 1)
	      `CHECK_EQ(ether_get(f, i), 128'd0, "padding words")
	end
    endtask

    task do_kick;
	begin
	    kick <= 1;
	    @(posedge clk);
	    kick <= 0;
	    @(posedge clk);
	    @(posedge clk);
	    `CHECK_EQ(busy, 1'b1, "busy after kick")
	end
    endtask

    task wait_idle;
	begin
	    while(busy !== 1'b0) @(posedge clk);
	    wait_clk(3);
	end
    endtask

    integer sizes [0:12];
    integer i, base;

    initial begin
	sizes[0] = 0;   sizes[1] = 8;   sizes[2] = 23;  sizes[3] = 24;  sizes[4] = 25;
	sizes[5] = 38;  sizes[6] = 39;  sizes[7] = 54;  sizes[8] = 55;  sizes[9] = 64;
	sizes[10] = 100; sizes[11] = 256; sizes[12] = 1464;

	wait_clk(5);
	`CHECK_EQ(ether_out_req, 1'b0, "no request during reset")
	`CHECK_EQ(ether_out_en, 1'b0, "no enable during reset")
	`CHECK_EQ(busy, 1'b1, "busy during reset")
	reset <= 0;
	wait_clk(5);
	`CHECK_EQ(busy, 1'b0, "idle after reset")

	// Various payload sizes
	for(i = 0; i < 13; i = i + 1) begin
	    set_params(i);
	    num_of_bytes <= sizes[i];
	    ether_ack_delay = i;
	    do_kick;
	    wait_idle;
	    `CHECK_EQ(ether_frames, i + 1, "one frame for one kick")
	    check_frame(i, i, sizes[i]);
	end

	// Parameters are latched at kick
	base = ether_frames;
	ether_ack_delay = 20;
	set_params(100);
	num_of_bytes <= 40;
	do_kick;
	set_params(200);
	num_of_bytes <= 1000;
	wait_idle;
	check_frame(base, 100, 40);

	// Kick while busy is ignored
	do_kick;
	wait_clk(3);
	do_kick;
	wait_idle;
	wait_clk(200);
	`CHECK_EQ(ether_frames, base + 2, "kick is ignored while busy")

	// Holding kick generates only one frame
	kick <= 1;
	wait_clk(300);
	kick <= 0;
	wait_clk(300);
	`CHECK_EQ(ether_frames, base + 3, "kick is edge sensitive")

	// Reset while waiting for Ack
	ether_ack_enable = 0;
	do_kick;
	wait_clk(5);
	`CHECK_EQ(ether_out_req, 1'b1, "request is kept without Ack")
	reset <= 1;
	wait_clk(3);
	`CHECK_EQ(ether_out_req, 1'b0, "request is canceled by reset")
	reset <= 0;
	ether_ack_enable = 1;
	wait_clk(100);
	`CHECK_EQ(ether_frames, base + 3, "no frame after reset")
	set_params(5);
	num_of_bytes <= 32;
	do_kick;
	wait_idle;
	check_frame(base + 3, 5, 32);

	tb_finish;
    end

    initial tb_watchdog(100000);

endmodule // tb_eval_latency_sender

`default_nettype wire
