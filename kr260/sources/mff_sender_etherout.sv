`default_nettype none

module mff_sender_etherout
  (
   input wire clk,
   input wire reset,

   input wire ether_frame_we,
   input wire [351:0] ether_frame_din,
   /*
    (+ 48 ;; destination
       48 ;; source
       16 ;; type
       16 ;; version
       64 ;; step id
       32 ;; device id
       32 ;; #. of qubits
       32 ;; #. of info bits
       64 ;; payload (64qubits)
    );; 352
   */

   output reg [127:0] ether_out_data,
   output reg         ether_out_req,
   output reg         ether_out_en,
   input wire         ether_out_ack,

   input wire [63:0] tick_counter,

   input wire [15:0] wait_const
   );


    enum logic[7:0] {IDLE, WAIT_ACK, DATA1, DATA2, DATA3, DATA4, END_FRAME} state;
    reg [15:0] wait_counter;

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
    wire [63:0] payload;

    assign {dest_mac, src_mac, ether_type, version, step_id,
	    device_id, num_qubits, num_info, payload} = ether_frame_dout_r;

    always @(posedge clk) begin
	if (reset == 1) begin
	    state <= IDLE;
	    ether_out_req <= 0;
	    ether_out_en <= 0;
	    ether_out_data <= 0;
	    wait_counter <= wait_const;
	    ether_frame_rd <= 0;
	end else begin
	    case(state)
		IDLE: begin
		    if(ether_frame_valid == 1 && ether_frame_empty == 0 && wait_counter == 0) begin
			ether_out_req <= 1;
			state <= WAIT_ACK;
		    end else begin
			ether_out_req <= 0;
			if(wait_counter > 0) begin
			    wait_counter <= wait_counter - 1;
			end
		    end
		    ether_out_en <= 0;
		    ether_out_data <= 0;
		    ether_frame_rd <= 0;
		    ether_frame_dout_r <= ether_frame_dout;
		end
		WAIT_ACK: begin // 80bit=10B
		    if(ether_out_ack == 1) begin // 16-Bytes
			state <= DATA1;
			ether_frame_rd <= 1;
			ether_out_req <= 0;
			ether_out_en <= 1;
			ether_out_data <= {48'd64, dest_mac, src_mac[47:16]}; // 48'd64: frame length
		    end
		end
		DATA1: begin  // 128bit=16B
		    state <= DATA2;
		    ether_frame_rd <= 0;
		    ether_out_en <= 1;
		    ether_out_data <= {src_mac[15:0], ether_type, version, step_id, device_id[31:16]};
		end
		DATA2: begin  // 128bit=16B
		    state <= DATA3;
		    ether_frame_rd <= 0;
		    ether_out_en <= 1;
		    ether_out_data <= {device_id[15:0], num_qubits, num_info, payload[63:16]};
		end
		DATA3: begin  // 128bit=16B
		    state <= DATA4;
		    ether_frame_rd <= 0;
		    ether_out_en <= 1;
		    ether_out_data <= {payload[15:0], tick_counter, 48'd0};
		end
		DATA4: begin  // 128bit=16B
		    state <= END_FRAME;
		    ether_frame_rd <= 0;
		    ether_out_en <= 1;
		    ether_out_data <= 0;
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
		    ether_frame_dout_r <= ether_frame_dout;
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

       .full(),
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
