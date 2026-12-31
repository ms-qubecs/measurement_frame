`default_nettype none

// The payload of a frame is num_info x ceil(num_qubits / 8) bytes (1-1000).
// A frame uses ceil(payload bytes / 8) words of the storage, and the frames of a kick use
// successive words from the address 0. Unused bytes of the last word are not sent.
//
// Frames are queued in the FIFO of mff_sender_etherout to keep the interval of generation, even
// if the transmission is blocked temporarily. The whole header is queued for each frame, so that
// changes of the settings do not affect the frames already generated. The payload is not queued,
// but read from the storage when the frame is sent.
//
// num_qubits and num_info must be stable for 4 cycles before kick.
module mff_sender#(
   parameter integer MEM_ADDR_WIDTH = 18, // 2^18 words x 64bit = 64 UltraRAM blocks
   parameter integer MEM_NUM_PIPE = 6     // the read latency of the storage is MEM_NUM_PIPE + 4
   )
  (
   input wire clk,
   input wire reset,

   input wire [63:0] mff_sender_mask,

   input wire mff_sender_reset,
   
   input wire mff_sender_mem_we,
   input wire [MEM_ADDR_WIDTH-1:0] mff_sender_mem_addr,
   input wire [63:0] mff_sender_mem_wdata,
   output wire [63:0] mff_sender_mem_rdata,

   input wire [47:0] mff_sender_dest_mac,
   input wire [15:0] mff_sender_device_id,
   input wire [15:0] mff_sender_num_qubits,
   input wire [15:0] mff_sender_num_info,
   input wire [15:0] mff_sender_round_num,
   input wire mff_sender_debug_tick, // put tick_counter in the upper 32 bits of the step ID

   input wire mff_sender_kick,
   output reg mff_sender_busy,

   output wire [127:0] ether_out_data,
   output wire         ether_out_req,
   output wire         ether_out_en,
   input  wire         ether_out_ack,

   input wire [63:0] tick_counter,
   input wire [15:0] wait_const,
   input wire [15:0] sender_measure_wait_const,
   input wire [47:0] BASE_SRC_MAC_ADDRESS // 48'hFC_E4_98_10_00_01
   );

    enum logic[7:0] {GEN_IDLE, DATA_PRE0, DATA_PRE1, DATA_GEN, PACKET_GEN, PACKET_PUT, MFF_MEASURE_WAIT} gen_state;
    reg mff_sender_kick_d;
    reg [15:0] mff_sender_round_counter;
    reg [63:0] step_id_counter;

    // payload size calculated from the settings
    localparam MAX_PAYLOAD_BYTES = 1000;
    reg [13:0] bytes_per_info; // ceil(num_qubits / 8)
    reg [15:0] num_info_d;
    reg [29:0] payload_bytes_calc;
    reg payload_bytes_valid;
    reg [9:0] payload_bytes_next;

    // latched at kick, not to be changed during a kick
    reg [15:0] num_qubits_r;
    reg [15:0] num_info_r;
    reg debug_tick_r;
    reg [9:0] payload_bytes;
    wire [7:0] payload_words = (payload_bytes + 11'd7) >> 3;

    reg ether_frame_we;

    reg [351:0] ether_frame_din;
    wire ether_frame_full;

    reg [47:0] dest_mac;
    reg [47:0] src_mac;
    reg [15:0] ether_type;
    reg [15:0] version;
    reg [63:0] step_id;
    reg [31:0] device_id;
    reg [31:0] num_qubits;
    reg [31:0] num_info;
    reg [MEM_ADDR_WIDTH-1:0] payload_addr;

    reg [MEM_ADDR_WIDTH-1:0] mem_addr; // address of the next frame

    wire storage_rd_en;
    wire [MEM_ADDR_WIDTH-1:0] storage_rd_addr;
    wire storage_rd_valid;
    wire [127:0] storage_rd_data;

    reg [15:0] mff_measure_wait_counter;

    always @(posedge clk) begin
	bytes_per_info <= ({1'b0, mff_sender_num_qubits} + 17'd7) >> 3;
	num_info_d <= mff_sender_num_info;
	payload_bytes_calc <= bytes_per_info * num_info_d;
	payload_bytes_valid <= payload_bytes_calc >= 1 && payload_bytes_calc <= MAX_PAYLOAD_BYTES;
	payload_bytes_next <= payload_bytes_calc[9:0];
    end

    always @(posedge clk) begin
	if(reset == 1 || mff_sender_reset == 1) begin
	    gen_state <= GEN_IDLE;
	    mff_sender_kick_d <= 0;
	    mff_sender_busy <= 0;
	    mem_addr <= 0;

	    ether_frame_we <= 0;
	    step_id_counter <= 0;
	end else begin
	    mff_sender_kick_d <= mff_sender_kick;
	    case(gen_state)
		GEN_IDLE: begin
		    if(
		       mff_sender_kick == 1 &&
		       mff_sender_kick_d == 0 &&
		       mff_sender_round_num > 0 &&
		       payload_bytes_valid == 1
		       ) begin
			gen_state <= DATA_PRE0;
			mff_sender_busy <= 1;
		    end else begin
			mff_sender_busy <= 0;
		    end
		    ether_frame_we <= 0;
		    mff_sender_round_counter <= 0;
		    mem_addr <= 0;
		    num_qubits_r <= mff_sender_num_qubits;
		    num_info_r <= mff_sender_num_info;
		    debug_tick_r <= mff_sender_debug_tick;
		    payload_bytes <= payload_bytes_next;
		end
		DATA_PRE0: begin
		    gen_state <= DATA_PRE1;
		    ether_frame_we <= 0;
		end
		DATA_PRE1: begin
		    gen_state <= DATA_GEN;
		    ether_frame_we <= 0;

		    payload_addr <= mem_addr;
		    mem_addr <= mem_addr + payload_words; // ready for next
		end
		DATA_GEN: begin
		    gen_state <= PACKET_GEN;
		    ether_frame_we <= 0;
		end
		PACKET_GEN: begin
		    gen_state <= PACKET_PUT;
		    ether_frame_we <= 0;
		    dest_mac <= mff_sender_dest_mac;
		    src_mac <= BASE_SRC_MAC_ADDRESS;
		    ether_type <= 16'h3434;
		    version <= 16'h0002;
		    step_id <= step_id_counter;
		    device_id <= {16'h0000, mff_sender_device_id};
		    num_qubits <= {16'h0000, num_qubits_r};
		    num_info <= {16'h0000, num_info_r};
		end
		PACKET_PUT: begin
		    ether_frame_din <= {
					dest_mac,          // 48bit
					src_mac,           // 48bit
					ether_type,        // 16bit
					version,           // 16bit
					step_id,           // 64bit
					device_id,         // 32bit,
					num_qubits,        // 32bit,
					num_info,          // 32bit
					debug_tick_r,      // 1bit
					5'd0, payload_bytes, // 15bit
					8'd0, payload_words, // 16bit
					32'(payload_addr)    // 32bit
					}; // (+ 48 48 16 16 64 32 32 32 1 15 16 32);; 352

		    // wait while the FIFO is full, not to lose frames
		    if(ether_frame_full == 0) begin
			ether_frame_we <= 1;
			if(mff_sender_round_counter + 1 < mff_sender_round_num) begin
			    mff_sender_round_counter <= mff_sender_round_counter + 1;
			    mff_measure_wait_counter <= sender_measure_wait_const;
			    gen_state <= MFF_MEASURE_WAIT;
			end else begin
			    gen_state <= GEN_IDLE;
			end
			step_id_counter <= step_id_counter + 1;
		    end else begin
			ether_frame_we <= 0;
		    end
		end
		MFF_MEASURE_WAIT: begin
		    ether_frame_we <= 0;
		    if(mff_measure_wait_counter == 0) begin
			gen_state <= DATA_PRE1;
		    end else begin
			mff_measure_wait_counter <= mff_measure_wait_counter - 1;
		    end
                end
		default: begin
		    ether_frame_we <= 0;
		    mff_sender_round_counter <= 0;
		    mem_addr <= 0;
		    gen_state <= GEN_IDLE;
		end
	    endcase // case (gen_state)
	end
    end

    mff_sender_storage#(.ADDR_WIDTH(MEM_ADDR_WIDTH), .NUM_PIPE(MEM_NUM_PIPE)) mff_sender_storage_i
      (
       .clk(clk),
       .reset(reset),
       .wea(mff_sender_mem_we),
       .addra(mff_sender_mem_addr),
       .dina(mff_sender_mem_wdata),
       .douta(mff_sender_mem_rdata),
       .enb(storage_rd_en),
       .addrb(storage_rd_addr),
       .validb(storage_rd_valid),
       .doutb(storage_rd_data)
       );

    ila_mff_sender ila_mff_sender_i(
				    .clk(clk),
				    .probe0(mff_sender_kick),
				    .probe1(mff_sender_kick_d),
				    .probe2(mff_sender_busy)
				    );

    mff_sender_etherout#(.MEM_ADDR_WIDTH(MEM_ADDR_WIDTH), .MEM_READ_LATENCY(MEM_NUM_PIPE + 4)) mff_sender_etherout_i
      (
       .clk(clk),
       .reset(reset),

       .ether_frame_we(ether_frame_we),
       .ether_frame_din(ether_frame_din),
       .ether_frame_full(ether_frame_full),

       .storage_rd_en(storage_rd_en),
       .storage_rd_addr(storage_rd_addr),
       .storage_rd_valid(storage_rd_valid),
       .storage_rd_data(storage_rd_data),
       .payload_mask(mff_sender_mask),

       .ether_out_data(ether_out_data),
       .ether_out_req(ether_out_req),
       .ether_out_en(ether_out_en),
       .ether_out_ack(ether_out_ack),

       .tick_counter(tick_counter),
       .wait_const(wait_const)
       );

endmodule // mff_sender


`default_nettype wire
