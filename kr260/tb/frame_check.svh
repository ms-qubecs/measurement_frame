// Check frames of mff_sender recorded in "sink". Include this file inside a testbench module
// after tb_util.svh. The testbench has to provide expected_word(addr), a word of the storage,
// and MEM_WORDS, the number of the words.
//
// frame: length(6 bytes), header(36), payload, and zeros up to 64 bytes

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
	length = 36 + bytes;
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
		expected = expected_word((addr + n) % MEM_WORDS) & mask;
		if(n == words - 1 && bytes % 8 != 0) // unused bytes are cleared
		    expected = expected & ~(64'hFFFF_FFFF_FFFF_FFFF >> (8 * (bytes % 8)));
		check_eq("payload", get_word(f, n), expected);
	    end else begin
		check_eq("padding", get_word(f, n), 0);
	    end
	end
	// the lowest 48bit of the last beat: only the payload may be there
	n = 2*nbeats - 6;
	expected = 0;
	if(n < words) begin
	    expected = expected_word((addr + n) % MEM_WORDS) & mask;
	    if(n == words - 1 && bytes % 8 != 0)
		expected = expected & ~(64'hFFFF_FFFF_FFFF_FFFF >> (8 * (bytes % 8)));
	end
	b = sink.get_beat(f, nbeats - 1);
	check_eq("end of frame", b[47:0], expected[63:16]);
	check_eq("payload is in the frame", n + 1 >= words && expected[15:0] == 0, 1);
    endtask

    // The header sent with debug_tick: tick_counter is in the upper 32 bits of the step ID
    function automatic [287:0] with_tick(input integer f, input [287:0] header);
	logic [63:0] tick;
	tick = sink.get_tick(f, 1);
	with_tick = {header[287:160], tick[31:0], header[127:0]};
    endfunction
