`default_nettype none

// Send frames. The headers are queued in the FIFO, and the payload is read from the storage
// while sending.
//
// The payload follows the header. The frame is padded with zeros to 64 bytes.
//
// If debug_tick is set, the upper 32 bits of the step ID are replaced with the lower 32 bits of
// tick_counter when the 2nd beat, which contains the step ID, is output.
//
// ether_out_en must not be deasserted during a frame. Therefore, the storage is read ahead
// into a buffer. The request is asserted when the first words are ready by the time they are
// required, and the following words arrive in every cycle, unless the buffer is full.
module mff_sender_etherout#(
   parameter integer MEM_ADDR_WIDTH = 18,
   parameter integer MEM_READ_LATENCY = 10 // from storage_rd_en to storage_rd_valid, up to 24
   )
  (
   input wire clk,
   input wire reset,

   input wire ether_frame_we,
   input wire [351:0] ether_frame_din,
   output wire ether_frame_full,
   /*
    (+ 48 ;; destination
       48 ;; source
       16 ;; type
       16 ;; version
       64 ;; step id
       32 ;; device id
       32 ;; #. of qubits
       32 ;; #. of info bits
        1 ;; debug_tick
       15 ;; payload length in bytes (1-1000)
       16 ;; payload length in words = ceil(bytes / 8)
       32 ;; address of the payload in the storage
    );; 352
   */

   // 2 successive words are read
   output reg          storage_rd_en,
   output reg [MEM_ADDR_WIDTH-1:0] storage_rd_addr,
   input wire          storage_rd_valid,
   input wire [127:0]  storage_rd_data,
   input wire [63:0]   payload_mask, // for each word

   output reg [127:0] ether_out_data,
   output reg         ether_out_req,
   output reg         ether_out_en,
   input wire         ether_out_ack,

   input wire [63:0] tick_counter,

   input wire [15:0] wait_const
   );


    enum logic[7:0] {IDLE, PREPARE, WAIT_ACK, DATA1, DATA2, DATA3, END_FRAME} state;
    reg [15:0] wait_counter;
    reg [7:0] prepare_counter;

    reg ether_frame_rd;
    wire ether_frame_valid;
    wire [351:0] ether_frame_dout;
    wire ether_frame_empty;
    reg [351:0] ether_frame_dout_r;

    // fields of ether_frame_dout_r
    wire [47:0] dest_mac;
    wire [47:0] src_mac;
    wire [15:0] ether_type;
    wire [15:0] version;
    wire [63:0] step_id;
    wire [31:0] device_id;
    wire [31:0] num_qubits;
    wire [31:0] num_info;
    wire debug_tick;
    wire [14:0] payload_bytes;
    wire [15:0] payload_words;
    wire [31:0] payload_addr;

    assign {dest_mac, src_mac, ether_type, version, step_id,
	    device_id, num_qubits, num_info,
	    debug_tick, payload_bytes, payload_words, payload_addr} = ether_frame_dout_r;

    reg [15:0] frame_length; // without FCS
    reg [7:0] num_beats;
    reg [7:0] beat; // index of the beat to be output in DATA3
    reg [63:0] last_word_mask; // to clear unused bytes of the last word

    // ---- read the storage ----
    // The words after the header are numbered from 0:
    //   0 to payload_words-1: payload, and zeros after that.
    // The n-th pair is the words {2n - 1, 2n}. The word -1 is not used. The 3rd and later beats
    // of a frame use a pair for each.
    localparam BUF_ADDR_WIDTH = 5;
    localparam BUF_DEPTH = 1 << BUF_ADDR_WIDTH; // larger than MEM_READ_LATENCY + 6

    // The first pair is in the buffer MEM_READ_LATENCY + 4 cycles after the start of PREPARE,
    // and it is used 3 cycles after the end of PREPARE, at the earliest
    localparam PREPARE_LAST = MEM_READ_LATENCY + 1;

    wire prepare_start = (state == PREPARE && prepare_counter == 0);
    wire pair_rd = (state == DATA2 || state == DATA3);

    wire is_min_length = (payload_bytes <= 28); // 64 bytes
    wire [7:0] num_beats_next = is_min_length ? 8'd5 :
			       (payload_bytes[10:0] + 11'd57) >> 4; // ceil((6 + 36 + payload_bytes) / 16)

    reg [7:0] pairs_left; // pairs not requested yet
    reg [BUF_ADDR_WIDTH:0] num_pairs; // pairs requested to the storage or in the buffer
    reg [MEM_ADDR_WIDTH-1:0] next_rd_addr;
    wire issue = (pairs_left != 0 && num_pairs < BUF_DEPTH);

    reg [7:0] rd_index; // 2n
    reg [127:0] rd_data_r;
    reg rd_valid_r;
    reg hi_is_payload, lo_is_payload;
    reg hi_is_last, lo_is_last;

    (* ram_style = "distributed" *) reg [127:0] pair_buf [0:BUF_DEPTH-1];
    reg [BUF_ADDR_WIDTH-1:0] buf_wr_ptr, buf_rd_ptr;

    always @(posedge clk) begin
	if(reset == 1) begin
	    storage_rd_en <= 0;
	    pairs_left <= 0;
	    num_pairs <= 0;
	    rd_valid_r <= 0;
	    buf_wr_ptr <= 0;
	    buf_rd_ptr <= 0;
	end else begin
	    storage_rd_en <= issue;
	    if(prepare_start == 1) begin
		pairs_left <= num_beats_next - 8'd2;
	    end else if(issue == 1) begin
		pairs_left <= pairs_left - 8'd1;
	    end
	    num_pairs <= num_pairs + issue - pair_rd;
	    rd_valid_r <= storage_rd_valid;
	    if(rd_valid_r == 1) buf_wr_ptr <= buf_wr_ptr + 1'b1;
	    if(pair_rd == 1) buf_rd_ptr <= buf_rd_ptr + 1'b1;
	end

	storage_rd_addr <= next_rd_addr;
	if(prepare_start == 1) begin
	    next_rd_addr <= payload_addr[MEM_ADDR_WIDTH-1:0] - 1'b1;
	end else if(issue == 1) begin
	    next_rd_addr <= next_rd_addr + 2'd2;
	end

	if(prepare_start == 1) begin
	    rd_index <= 0;
	end else if(storage_rd_valid == 1) begin
	    rd_index <= rd_index + 8'd2;
	end
	rd_data_r <= storage_rd_data;
	hi_is_payload <= rd_index <= payload_words[7:0];
	hi_is_last    <= rd_index == payload_words[7:0];
	lo_is_payload <= rd_index < payload_words[7:0];
	lo_is_last    <= rd_index + 8'd1 == payload_words[7:0];

	if(rd_valid_r == 1) begin
	    pair_buf[buf_wr_ptr] <=
		{hi_is_payload == 0 ? 64'd0 : rd_data_r[127:64] & payload_mask & (hi_is_last ? last_word_mask : {64{1'b1}}),
		 lo_is_payload == 0 ? 64'd0 : rd_data_r[63:0] & payload_mask & (lo_is_last ? last_word_mask : {64{1'b1}})};
	end
    end

    wire [63:0] pair_hi, pair_lo;
    assign {pair_hi, pair_lo} = pair_buf[buf_rd_ptr];

    // ---- output ----
    reg [15:0] remained; // lower 16bit of the previous word
    wire [63:0] step_id_out = {debug_tick ? tick_counter[31:0] : step_id[63:32], step_id[31:0]};

    always @(posedge clk) begin
	if (reset == 1) begin
	    state <= IDLE;
	    ether_out_req <= 0;
	    ether_out_en <= 0;
	    ether_out_data <= 0;
	    wait_counter <= wait_const;
	    ether_frame_rd <= 0;
	    prepare_counter <= 0;
	end else begin
	    case(state)
		IDLE: begin
		    if(ether_frame_valid == 1 && ether_frame_empty == 0) begin
			state <= PREPARE;
		    end
		    if(wait_counter > 0) begin
			wait_counter <= wait_counter - 1;
		    end
		    prepare_counter <= 0;
		    ether_out_req <= 0;
		    ether_out_en <= 0;
		    ether_out_data <= 0;
		    ether_frame_rd <= 0;
		    ether_frame_dout_r <= ether_frame_dout;
		end
		PREPARE: begin
		    if(wait_counter > 0) begin
			wait_counter <= wait_counter - 1;
		    end
		    if(prepare_counter < PREPARE_LAST) begin
			prepare_counter <= prepare_counter + 1;
		    end else if(wait_counter == 0) begin
			ether_out_req <= 1;
			state <= WAIT_ACK;
		    end
		    if(prepare_counter == 0) begin
			frame_length <= is_min_length ? 16'd64 : 16'd36 + payload_bytes;
			last_word_mask <= payload_bytes[2:0] == 0 ? {64{1'b1}} :
					  ~({64{1'b1}} >> {payload_bytes[2:0], 3'b000});
			num_beats <= num_beats_next;
		    end
		end
		WAIT_ACK: begin // 80bit=10B
		    if(ether_out_ack == 1) begin // 16-Bytes
			state <= DATA1;
			ether_frame_rd <= 1;
			ether_out_req <= 0;
			ether_out_en <= 1;
			ether_out_data <= {32'd0, frame_length, dest_mac, src_mac[47:16]};
		    end
		end
		DATA1: begin  // 128bit=16B
		    state <= DATA2;
		    ether_frame_rd <= 0;
		    ether_out_en <= 1;
		    ether_out_data <= {src_mac[15:0], ether_type, version, step_id_out, device_id[31:16]};
		end
		DATA2: begin  // 128bit=16B
		    state <= DATA3;
		    ether_out_en <= 1;
		    ether_out_data <= {device_id[15:0], num_qubits, num_info, pair_lo[63:16]};
		    remained <= pair_lo[15:0];
		    beat <= 3;
		end
		DATA3: begin  // 128bit=16B, repeated until the end of the frame
		    ether_out_en <= 1;
		    ether_out_data <= {remained, pair_hi, pair_lo[63:16]};
		    remained <= pair_lo[15:0];
		    if(beat + 8'd1 == num_beats) begin
			state <= END_FRAME;
		    end
		    beat <= beat + 8'd1;
		end
		END_FRAME: begin
		    state <= IDLE;
		    wait_counter <= wait_const;
		    ether_frame_rd <= 0;
		    ether_out_en <= 0;
		    ether_out_data <= 0;
		end
		default: begin
		    state <= IDLE;
		    ether_out_en <= 0;
		    ether_out_req <= 0;
		    ether_out_data <= 0;
		    ether_frame_rd <= 0;
		end
	    endcase // case (state)
	end
    end // always @ (posedge clk)

    dummy_sender_frame_fifo dummy_sender_frame_fifo_i
      (
       .clk(clk),
       .srst(reset),

       .din(ether_frame_din),
       .wr_en(ether_frame_we),
       .rd_en(ether_frame_rd),
       .dout(ether_frame_dout),

       .full(ether_frame_full),
       .empty(ether_frame_empty),
       .valid(ether_frame_valid),

       .wr_rst_busy(),
       .rd_rst_busy()
       );

    ila_mff_sender_etherout ila_mff_sender_etherout_i
      (
       .clk(clk),
       .probe0(ether_frame_we), // 1
       .probe1(ether_frame_rd), // 1
       .probe2(ether_frame_dout), // 352
       .probe3({ether_frame_empty, ether_frame_valid}), // 2
       .probe4(ether_out_data), // 128
       .probe5({ether_out_req, ether_out_en, ether_out_ack}), // 3
       .probe6({wait_counter, wait_const}) // 32
       );

endmodule // mff_sender_etherout

`default_nettype wire
