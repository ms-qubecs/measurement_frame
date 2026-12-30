`default_nettype none

// Send frames. The headers are queued in the FIFO, and the payload is read from the storage
// while sending.
//
// {payload, zeros up to a multiple of 8 bytes, tick_counter (8 bytes)} follows the header.
// The frame is padded with zeros to 64 bytes. tick_counter is the value when the 4th beat is
// output, regardless of the payload length.
//
// ether_out_en must not be deasserted during a frame. Therefore, the first 3 words are read
// before the request, and 2 words are read in every cycle after ether_out_ack.
module mff_sender_etherout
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
       32 ;; payload length in bytes (1-1000)
       16 ;; payload length in words = ceil(bytes / 8)
       16 ;; address of the payload in the storage
    );; 352
   */

   // 2 successive words are read. The read latency is 2.
   output reg [11:0]   storage_rd_addr,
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
    reg [2:0] prepare_counter;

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
    wire [31:0] payload_bytes;
    wire [15:0] payload_words;
    wire [15:0] payload_addr;

    assign {dest_mac, src_mac, ether_type, version, step_id,
	    device_id, num_qubits, num_info,
	    payload_bytes, payload_words, payload_addr} = ether_frame_dout_r;

    reg [15:0] frame_length; // without FCS
    reg [7:0] num_beats;
    reg [7:0] beat; // index of the beat to be output in DATA3
    reg [63:0] last_word_mask; // to clear unused bytes of the last word

    // ---- read the storage ----
    // The words after the header are numbered from 0:
    //   0 to payload_words-1: payload, payload_words: tick_counter, and zeros after that.
    // A pair is the words {rd_index - 1, rd_index}. It is in pair_* 3 cycles after
    // storage_rd_addr and rd_index are set.
    reg [7:0] rd_index;

    reg [1:0] hi_is_payload, lo_is_payload;
    reg [1:0] hi_is_last, lo_is_last;
    reg [1:0] hi_is_tick, lo_is_tick;

    reg [63:0] pair_hi, pair_lo;
    reg pair_hi_is_tick, pair_lo_is_tick;

    always @(posedge clk) begin
	hi_is_payload <= {hi_is_payload[0], rd_index <= payload_words[7:0]};
	hi_is_last    <= {hi_is_last[0],    rd_index == payload_words[7:0]};
	hi_is_tick    <= {hi_is_tick[0],    rd_index == payload_words[7:0] + 8'd1};
	lo_is_payload <= {lo_is_payload[0], rd_index < payload_words[7:0]};
	lo_is_last    <= {lo_is_last[0],    rd_index + 8'd1 == payload_words[7:0]};
	lo_is_tick    <= {lo_is_tick[0],    rd_index == payload_words[7:0]};

	pair_hi <= hi_is_payload[1] == 0 ? 64'd0 :
		   storage_rd_data[127:64] & payload_mask & (hi_is_last[1] ? last_word_mask : {64{1'b1}});
	pair_lo <= lo_is_payload[1] == 0 ? 64'd0 :
		   storage_rd_data[63:0] & payload_mask & (lo_is_last[1] ? last_word_mask : {64{1'b1}});
	pair_hi_is_tick <= hi_is_tick[1];
	pair_lo_is_tick <= lo_is_tick[1];
    end

    // ---- output ----
    reg [63:0] first_word;
    reg [15:0] remained; // lower 16bit of the previous word
    reg [63:0] tick_counter_r;

    wire [63:0] frame_tick = (beat == 3) ? tick_counter : tick_counter_r;
    wire [63:0] word_hi = pair_hi_is_tick ? frame_tick : pair_hi;
    wire [63:0] word_lo = pair_lo_is_tick ? frame_tick : pair_lo;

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
		    if(prepare_counter < 5) begin
			prepare_counter <= prepare_counter + 1;
		    end else if(wait_counter == 0) begin
			ether_out_req <= 1;
			state <= WAIT_ACK;
		    end
		    case(prepare_counter)
			0: begin
			    // words {-1, 0}. The word -1 is not used
			    storage_rd_addr <= payload_addr[11:0] - 12'd1;
			    rd_index <= 0;
			    // (+ 36 (* 8 payload_words) 8), at least 64
			    frame_length <= payload_words <= 2 ? 16'd64 : 16'd44 + {payload_words[12:0], 3'b000};
			    last_word_mask <= payload_bytes[2:0] == 0 ? {64{1'b1}} :
					      ~({64{1'b1}} >> {payload_bytes[2:0], 3'b000});
			end
			1: begin
			    // words {1, 2}. They are kept in pair_* until ether_out_ack
			    storage_rd_addr <= storage_rd_addr + 12'd2;
			    rd_index <= rd_index + 8'd2;
			    num_beats <= (frame_length + 16'd21) >> 4; // ceil((6 + frame_length) / 16)
			end
			4: begin
			    first_word <= pair_lo;
			end
			default: begin
			end
		    endcase // case (prepare_counter)
		end
		WAIT_ACK: begin // 80bit=10B
		    if(ether_out_ack == 1) begin // 16-Bytes
			state <= DATA1;
			ether_frame_rd <= 1;
			ether_out_req <= 0;
			ether_out_en <= 1;
			ether_out_data <= {32'd0, frame_length, dest_mac, src_mac[47:16]};
			storage_rd_addr <= storage_rd_addr + 12'd2;
			rd_index <= rd_index + 8'd2;
		    end
		end
		DATA1: begin  // 128bit=16B
		    state <= DATA2;
		    ether_frame_rd <= 0;
		    ether_out_en <= 1;
		    ether_out_data <= {src_mac[15:0], ether_type, version, step_id, device_id[31:16]};
		    storage_rd_addr <= storage_rd_addr + 12'd2;
		    rd_index <= rd_index + 8'd2;
		end
		DATA2: begin  // 128bit=16B
		    state <= DATA3;
		    ether_out_en <= 1;
		    ether_out_data <= {device_id[15:0], num_qubits, num_info, first_word[63:16]};
		    remained <= first_word[15:0];
		    beat <= 3;
		    storage_rd_addr <= storage_rd_addr + 12'd2;
		    rd_index <= rd_index + 8'd2;
		end
		DATA3: begin  // 128bit=16B, repeated until the end of the frame
		    ether_out_en <= 1;
		    ether_out_data <= {remained, word_hi, word_lo[63:16]};
		    remained <= word_lo[15:0];
		    if(beat == 3) begin
			tick_counter_r <= tick_counter;
		    end
		    if(beat + 8'd1 == num_beats) begin
			state <= END_FRAME;
		    end
		    beat <= beat + 8'd1;
		    storage_rd_addr <= storage_rd_addr + 12'd2;
		    rd_index <= rd_index + 8'd2;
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
