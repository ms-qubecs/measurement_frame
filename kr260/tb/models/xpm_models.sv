// Behavioral models of the Xilinx XPM macros used in kr260/sources.
// Only the configurations used by this project are supported.
// When simulating with Vivado, use the real XPM library instead of this file.
`timescale 1ns/1ps
`default_nettype none

// Synchronous FWFT FIFO without ECC
module xpm_fifo_sync
  #(
    parameter CASCADE_HEIGHT = 0,
    parameter DOUT_RESET_VALUE = "0",
    parameter ECC_MODE = "no_ecc",
    parameter EN_SIM_ASSERT_ERR = "warning",
    parameter FIFO_MEMORY_TYPE = "auto",
    parameter FIFO_READ_LATENCY = 0,
    parameter FIFO_WRITE_DEPTH = 512,
    parameter FULL_RESET_VALUE = 0,
    parameter PROG_EMPTY_THRESH = 10,
    parameter PROG_FULL_THRESH = 10,
    parameter RD_DATA_COUNT_WIDTH = 9,
    parameter READ_DATA_WIDTH = 32,
    parameter READ_MODE = "fwft",
    parameter SIM_ASSERT_CHK = 0,
    parameter USE_ADV_FEATURES = "1000",
    parameter WAKEUP_TIME = 0,
    parameter WRITE_DATA_WIDTH = 32,
    parameter WR_DATA_COUNT_WIDTH = 9
    )
   (
    input  wire sleep,
    input  wire rst,
    input  wire wr_clk,
    input  wire wr_en,
    input  wire [WRITE_DATA_WIDTH-1:0] din,
    output wire full,
    output wire prog_full,
    output wire [WR_DATA_COUNT_WIDTH-1:0] wr_data_count,
    output wire overflow,
    output wire wr_rst_busy,
    output wire almost_full,
    output wire wr_ack,
    input  wire rd_en,
    output wire [READ_DATA_WIDTH-1:0] dout,
    output wire empty,
    output wire prog_empty,
    output wire [RD_DATA_COUNT_WIDTH-1:0] rd_data_count,
    output wire underflow,
    output wire rd_rst_busy,
    output wire almost_empty,
    output wire data_valid,
    input  wire injectsbiterr,
    input  wire injectdbiterr,
    output wire sbiterr,
    output wire dbiterr
    );

    localparam RST_BUSY_CYCLES = 4;

    reg [WRITE_DATA_WIDTH-1:0] mem [0:FIFO_WRITE_DEPTH-1];
    integer wr_ptr = 0, rd_ptr = 0, count = 0;
    integer rst_busy = 0;
    reg [READ_DATA_WIDTH-1:0] dout_r = 0;
    reg valid_r = 0;

    // Stored words, including the one already presented on dout
    wire full_i = (count >= FIFO_WRITE_DEPTH);
    wire busy = (rst_busy != 0);
    wire do_write = wr_en && !full_i && !busy && !rst;
    wire do_read = rd_en && valid_r && !busy && !rst;

    always @(posedge wr_clk) begin
	if(rst) begin
	    wr_ptr <= 0;
	    rd_ptr <= 0;
	    count <= 0;
	    valid_r <= 0;
	    dout_r <= 0;
	    rst_busy <= RST_BUSY_CYCLES;
	end else begin
	    if(rst_busy != 0) rst_busy <= rst_busy - 1;
	    if(do_write) begin
		mem[wr_ptr] <= din;
		wr_ptr <= (wr_ptr + 1) % FIFO_WRITE_DEPTH;
	    end
	    count <= count + (do_write ? 1 : 0) - (do_read ? 1 : 0);
	    if(do_read) begin
		rd_ptr <= (rd_ptr + 1) % FIFO_WRITE_DEPTH;
		valid_r <= (count > 1);
		if(count > 1) dout_r <= mem[(rd_ptr + 1) % FIFO_WRITE_DEPTH];
	    end else if(!valid_r && count > 0) begin
		valid_r <= 1;
		dout_r <= mem[rd_ptr];
	    end
	end
    end

    assign full = full_i;
    assign empty = !valid_r;
    assign data_valid = valid_r;
    assign dout = dout_r;
    assign wr_rst_busy = busy;
    assign rd_rst_busy = busy;

    // Features which are disabled in this project
    assign prog_full = 1'b0;
    assign wr_data_count = 0;
    assign overflow = 1'b0;
    assign almost_full = 1'b0;
    assign wr_ack = 1'b0;
    assign prog_empty = 1'b0;
    assign rd_data_count = 0;
    assign underflow = 1'b0;
    assign almost_empty = 1'b0;
    assign sbiterr = 1'b0;
    assign dbiterr = 1'b0;

    initial begin
	if(READ_MODE != "fwft" || READ_DATA_WIDTH != WRITE_DATA_WIDTH ||
	   USE_ADV_FEATURES != "1000") begin
	    $display("ERROR: xpm_fifo_sync model: unsupported configuration");
	    $finish;
	end
    end

endmodule // xpm_fifo_sync

// True dual port RAM, write-first, whole-word write enable, latency >= 1
module xpm_memory_tdpram
  #(
    parameter ADDR_WIDTH_A = 6,
    parameter ADDR_WIDTH_B = 6,
    parameter AUTO_SLEEP_TIME = 0,
    parameter BYTE_WRITE_WIDTH_A = 32,
    parameter BYTE_WRITE_WIDTH_B = 32,
    parameter CASCADE_HEIGHT = 0,
    parameter CLOCKING_MODE = "common_clock",
    parameter ECC_BIT_RANGE = "7:0",
    parameter ECC_MODE = "no_ecc",
    parameter ECC_TYPE = "none",
    parameter IGNORE_INIT_SYNTH = 0,
    parameter MEMORY_INIT_FILE = "none",
    parameter MEMORY_INIT_PARAM = "0",
    parameter MEMORY_OPTIMIZATION = "true",
    parameter MEMORY_PRIMITIVE = "auto",
    parameter MEMORY_SIZE = 2048,
    parameter MESSAGE_CONTROL = 0,
    parameter RAM_DECOMP = "auto",
    parameter READ_DATA_WIDTH_A = 32,
    parameter READ_DATA_WIDTH_B = 32,
    parameter READ_LATENCY_A = 2,
    parameter READ_LATENCY_B = 2,
    parameter READ_RESET_VALUE_A = "0",
    parameter READ_RESET_VALUE_B = "0",
    parameter RST_MODE_A = "SYNC",
    parameter RST_MODE_B = "SYNC",
    parameter SIM_ASSERT_CHK = 0,
    parameter USE_EMBEDDED_CONSTRAINT = 0,
    parameter USE_MEM_INIT = 1,
    parameter USE_MEM_INIT_MMI = 0,
    parameter WAKEUP_TIME = "disable_sleep",
    parameter WRITE_DATA_WIDTH_A = 32,
    parameter WRITE_DATA_WIDTH_B = 32,
    parameter WRITE_MODE_A = "no_change",
    parameter WRITE_MODE_B = "no_change",
    parameter WRITE_PROTECT = 1
    )
   (
    input  wire sleep,
    input  wire clka,
    input  wire rsta,
    input  wire ena,
    input  wire regcea,
    input  wire [0:0] wea,
    input  wire [ADDR_WIDTH_A-1:0] addra,
    input  wire [WRITE_DATA_WIDTH_A-1:0] dina,
    input  wire injectsbiterra,
    input  wire injectdbiterra,
    output wire [READ_DATA_WIDTH_A-1:0] douta,
    output wire sbiterra,
    output wire dbiterra,
    input  wire clkb,
    input  wire rstb,
    input  wire enb,
    input  wire regceb,
    input  wire [0:0] web,
    input  wire [ADDR_WIDTH_B-1:0] addrb,
    input  wire [WRITE_DATA_WIDTH_B-1:0] dinb,
    input  wire injectsbiterrb,
    input  wire injectdbiterrb,
    output wire [READ_DATA_WIDTH_B-1:0] doutb,
    output wire sbiterrb,
    output wire dbiterrb
    );

    localparam DEPTH = MEMORY_SIZE / WRITE_DATA_WIDTH_A;

    reg [WRITE_DATA_WIDTH_A-1:0] mem [0:DEPTH-1];
    reg [READ_DATA_WIDTH_A-1:0] pipe_a [0:READ_LATENCY_A-1];
    reg [READ_DATA_WIDTH_B-1:0] pipe_b [0:READ_LATENCY_B-1];
    integer i, ia, ib;

    initial begin
	for(i = 0; i < DEPTH; i = i + 1) mem[i] = 0; // MEMORY_INIT_PARAM = "0"
	for(i = 0; i < READ_LATENCY_A; i = i + 1) pipe_a[i] = 0;
	for(i = 0; i < READ_LATENCY_B; i = i + 1) pipe_b[i] = 0;
	if(READ_DATA_WIDTH_A != WRITE_DATA_WIDTH_A || READ_DATA_WIDTH_B != WRITE_DATA_WIDTH_A ||
	   WRITE_DATA_WIDTH_B != WRITE_DATA_WIDTH_A ||
	   BYTE_WRITE_WIDTH_A != WRITE_DATA_WIDTH_A || BYTE_WRITE_WIDTH_B != WRITE_DATA_WIDTH_B ||
	   WRITE_MODE_A != "write_first" || WRITE_MODE_B != "write_first") begin
	    $display("ERROR: xpm_memory_tdpram model: unsupported configuration");
	    $finish;
	end
    end

    always @(posedge clka) begin
	if(ena) begin
	    if(wea[0]) mem[addra] <= dina;
	    pipe_a[0] <= wea[0] ? dina : mem[addra];
	end
	for(ia = 1; ia < READ_LATENCY_A; ia = ia + 1)
	  if(regcea) pipe_a[ia] <= pipe_a[ia-1];
    end

    always @(posedge clkb) begin
	if(enb) begin
	    if(web[0]) mem[addrb] <= dinb;
	    pipe_b[0] <= web[0] ? dinb : mem[addrb];
	end
	for(ib = 1; ib < READ_LATENCY_B; ib = ib + 1)
	  if(regceb) pipe_b[ib] <= pipe_b[ib-1];
    end

    assign douta = pipe_a[READ_LATENCY_A-1];
    assign doutb = pipe_b[READ_LATENCY_B-1];
    assign sbiterra = 1'b0;
    assign dbiterra = 1'b0;
    assign sbiterrb = 1'b0;
    assign dbiterrb = 1'b0;

endmodule // xpm_memory_tdpram

`default_nettype wire
