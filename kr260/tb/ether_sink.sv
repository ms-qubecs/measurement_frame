`default_nettype none

// Testbench helper: accepts frames from the ether_out_* (UPL) interface.
// Every beat with en=1 is recorded; testbenches read the logs hierarchically.
module ether_sink#(parameter MAX_FRAMES=256, parameter MAX_BEATS=128)
    (
     input wire clk,
     input wire reset,
     input wire [7:0] ack_delay, // cycles to wait before asserting ack

     input wire req,
     input wire en,
     input wire [127:0] data,
     output logic ack,

     input wire [63:0] tick_counter
     );

    logic [127:0] beats [0:MAX_FRAMES*MAX_BEATS-1];
    // value of tick_counter at the clock edge which generated each beat
    logic [63:0] ticks [0:MAX_FRAMES*MAX_BEATS-1];
    integer num_beats [0:MAX_FRAMES-1];
    integer req_cycle [0:MAX_FRAMES-1]; // when req rising is observed
    integer end_cycle [0:MAX_FRAMES-1]; // when en falling is observed

    integer num_frames = 0;      // number of completed frames
    integer protocol_errors = 0; // en without ack, or req during a frame

    integer cycle = 0;
    integer beat = 0;
    integer delay = 0;
    logic req_d = 0;
    logic en_d = 0;
    logic ack_d = 0;
    logic [63:0] tick_d = 0;

    function automatic [127:0] get_beat(input integer frame, input integer idx);
	get_beat = beats[frame*MAX_BEATS + idx];
    endfunction

    function automatic [63:0] get_tick(input integer frame, input integer idx);
	get_tick = ticks[frame*MAX_BEATS + idx];
    endfunction

    initial ack = 0;

    always @(posedge clk) begin
	cycle  <= cycle + 1;
	tick_d <= tick_counter;
	req_d  <= req;
	en_d   <= en;
	ack_d  <= ack;

	if(reset == 1) begin
	    ack <= 0;
	    delay <= 0;
	    beat <= 0;
	    req_d <= 0;
	    en_d <= 0;
	    ack_d <= 0;
	end else begin
	    if(req == 1 && ack == 0) begin
		if(delay >= ack_delay) begin
		    ack <= 1;
		    delay <= 0;
		end else begin
		    delay <= delay + 1;
		end
	    end else begin
		ack <= 0;
	    end

	    if(req == 1 && req_d == 0) req_cycle[num_frames] <= cycle;

	    if(en == 1) begin
		beats[num_frames*MAX_BEATS + beat] <= data;
		ticks[num_frames*MAX_BEATS + beat] <= tick_d;
		beat <= beat + 1;
	    end else if(en_d == 1) begin
		num_beats[num_frames] <= beat;
		end_cycle[num_frames] <= cycle;
		num_frames <= num_frames + 1;
		beat <= 0;
	    end

	    if((en == 1 && en_d == 0 && ack_d == 0) ||
	       (en == 1 && req == 1) ||
	       (ack_d == 1 && en == 0) ||
	       (en === 1'bx) || (req === 1'bx)) begin
		protocol_errors <= protocol_errors + 1;
		$display("[ERROR] %0t: ether_sink: protocol violation req=%b en=%b", $time, req, en);
	    end
	end
    end

endmodule // ether_sink

`default_nettype wire
