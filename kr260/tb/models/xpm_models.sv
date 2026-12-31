// Simplified behavioral models of the Xilinx XPM macros used in kr260/sources.
// For simulators without Vivado libraries. DO NOT add this file to Vivado projects.
// Only the configurations used in this repository are supported.
`default_nettype none

// Synchronous FIFO, first-word-fall-through only
module xpm_fifo_sync#(
    parameter CASCADE_HEIGHT = 0,
    parameter DOUT_RESET_VALUE = "0",
    parameter ECC_MODE = "no_ecc",
    parameter EN_SIM_ASSERT_ERR = "warning",
    parameter FIFO_MEMORY_TYPE = "auto",
    parameter FIFO_READ_LATENCY = 0,
    parameter FIFO_WRITE_DEPTH = 2048,
    parameter FULL_RESET_VALUE = 0,
    parameter PROG_EMPTY_THRESH = 10,
    parameter PROG_FULL_THRESH = 10,
    parameter RD_DATA_COUNT_WIDTH = 1,
    parameter READ_DATA_WIDTH = 32,
    parameter READ_MODE = "fwft",
    parameter SIM_ASSERT_CHK = 0,
    parameter USE_ADV_FEATURES = "1000",
    parameter WAKEUP_TIME = 0,
    parameter WRITE_DATA_WIDTH = 32,
    parameter WR_DATA_COUNT_WIDTH = 1
    )
    (
     output wire almost_empty,
     output wire almost_full,
     output wire data_valid,
     output wire dbiterr,
     output wire [READ_DATA_WIDTH-1:0] dout,
     output wire empty,
     output wire full,
     output wire overflow,
     output wire prog_empty,
     output wire prog_full,
     output wire [RD_DATA_COUNT_WIDTH-1:0] rd_data_count,
     output wire rd_rst_busy,
     output wire sbiterr,
     output wire underflow,
     output wire wr_ack,
     output wire [WR_DATA_COUNT_WIDTH-1:0] wr_data_count,
     output wire wr_rst_busy,
     input wire [WRITE_DATA_WIDTH-1:0] din,
     input wire injectdbiterr,
     input wire injectsbiterr,
     input wire rd_en,
     input wire rst,
     input wire sleep,
     input wire wr_clk,
     input wire wr_en
     );

    initial begin
	if(READ_DATA_WIDTH != WRITE_DATA_WIDTH || FIFO_READ_LATENCY != 0) begin
	    $display("xpm_fifo_sync model: unsupported configuration");
	    $fatal(1);
	end
    end

    reg [WRITE_DATA_WIDTH-1:0] mem [0:FIFO_WRITE_DEPTH-1];
    reg [WRITE_DATA_WIDTH-1:0] dout_r = 0;
    reg valid_r = 0;
    reg rst_d = 0;
    integer wr_ptr = 0;
    integer rd_ptr = 0;
    integer count = 0; // words in mem, excluding dout_r

    wire busy = rst | rst_d;
    wire do_write = wr_en && !full && !busy;
    wire do_fetch = count > 0 && (!valid_r || rd_en);

    assign full = count >= FIFO_WRITE_DEPTH;
    assign empty = !valid_r;
    assign data_valid = valid_r;
    assign dout = dout_r;
    assign wr_rst_busy = busy;
    assign rd_rst_busy = busy;

    always @(posedge wr_clk) begin
	rst_d <= rst;
	if(rst) begin
	    wr_ptr <= 0;
	    rd_ptr <= 0;
	    count <= 0;
	    valid_r <= 0;
	    dout_r <= 0;
	end else begin
	    if(do_write) begin
		mem[wr_ptr] <= din;
		wr_ptr <= (wr_ptr + 1) % FIFO_WRITE_DEPTH;
	    end
	    if(do_fetch) begin
		dout_r <= mem[rd_ptr];
		rd_ptr <= (rd_ptr + 1) % FIFO_WRITE_DEPTH;
		valid_r <= 1;
	    end else if(rd_en) begin
		valid_r <= 0;
	    end
	    count <= count + (do_write ? 1 : 0) - (do_fetch ? 1 : 0);
	end
    end

    // features not enabled by USE_ADV_FEATURES="1000"
    assign almost_empty = 0;
    assign almost_full = 0;
    assign dbiterr = 0;
    assign overflow = 0;
    assign prog_empty = 0;
    assign prog_full = 0;
    assign rd_data_count = 0;
    assign sbiterr = 0;
    assign underflow = 0;
    assign wr_ack = 0;
    assign wr_data_count = 0;

endmodule // xpm_fifo_sync

`default_nettype wire
