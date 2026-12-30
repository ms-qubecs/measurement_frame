// Check frames of mff_sender recorded in "sink". Include this file inside a testbench module
// after tb_util.svh. The testbench has to provide expected_word(addr), a word of the storage.
//
// frame: length(6 bytes), header(36), payload in 8-byte words, tick_counter(8), and zeros

    // bytes of the payload
    function automatic integer payload_size(input integer num_qubits, input integer num_info);
	payload_size = ((num_qubits + 7) / 8) * num_info;
    endfunction

    // n-th 64bit word after the header
    function automatic [63:0] get_word(input integer f, input integer n);
	logic [255:0] beats;
	beats = {sink.get_beat(f, 2 + n/2), sink.get_beat(f, 3 + n/2)};
	get_word = (n % 2 == 0) ? beats[175:112] : beats[111:48];
    endfunction

    task check_mff_frame(input integer f, input [287:0] header, input integer bytes,
			 input integer addr, input [63:0] mask);
	integer words, length, nbeats, n;
	logic [63:0] expected;
	logic [127:0] b;
	words = (bytes + 7) / 8;
	length = 36 + 8*words + 8;
	if(length < 64) length = 64;
	nbeats = (6 + length + 15) / 16;
	// a gap in ether_out_en divides the frame, and changes the number of beats
	check_eq("number of beats", sink.num_beats[f], nbeats);
	b = sink.get_beat(f, 0);
	check_eq("length", b[127:80], length);
	b = sink.get_beat(f, 2);
	check_eq("header", {sink.get_beat(f, 0), sink.get_beat(f, 1), b[127:48]}, {48'(length), header});
	for(n = 0; n < 2*nbeats - 6; n = n + 1) begin
	    if(n < words) begin
		expected = expected_word((addr + n) % 4096) & mask;
		if(n == words - 1 && bytes % 8 != 0) // unused bytes are cleared
		    expected = expected & ~(64'hFFFF_FFFF_FFFF_FFFF >> (8 * (bytes % 8)));
		check_eq("payload", get_word(f, n), expected);
	    end else if(n == words) begin
		check_eq("tick_counter", get_word(f, n), sink.get_tick(f, 3));
	    end else begin
		check_eq("padding", get_word(f, n), 0);
	    end
	end
	b = sink.get_beat(f, nbeats - 1);
	check_eq("end of frame", b[47:0], 48'(tail_of(f, words, nbeats)));
    endtask

    // the lowest 48bit of the last beat: only tick_counter may be there
    function automatic [63:0] tail_of(input integer f, input integer words, input integer nbeats);
	tail_of = (words == 2*nbeats - 6) ? sink.get_tick(f, 3) >> 16 : 0;
    endfunction
