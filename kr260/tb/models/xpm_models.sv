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


// True dual port RAM, write_first and full-word write only
module xpm_memory_tdpram#(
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
     output wire dbiterra,
     output wire dbiterrb,
     output wire [READ_DATA_WIDTH_A-1:0] douta,
     output wire [READ_DATA_WIDTH_B-1:0] doutb,
     output wire sbiterra,
     output wire sbiterrb,
     input wire [ADDR_WIDTH_A-1:0] addra,
     input wire [ADDR_WIDTH_B-1:0] addrb,
     input wire clka,
     input wire clkb,
     input wire [WRITE_DATA_WIDTH_A-1:0] dina,
     input wire [WRITE_DATA_WIDTH_B-1:0] dinb,
     input wire ena,
     input wire enb,
     input wire injectdbiterra,
     input wire injectdbiterrb,
     input wire injectsbiterra,
     input wire injectsbiterrb,
     input wire regcea,
     input wire regceb,
     input wire rsta,
     input wire rstb,
     input wire sleep,
     input wire [WRITE_DATA_WIDTH_A/BYTE_WRITE_WIDTH_A-1:0] wea,
     input wire [WRITE_DATA_WIDTH_B/BYTE_WRITE_WIDTH_B-1:0] web
     );

    localparam DEPTH = MEMORY_SIZE / WRITE_DATA_WIDTH_A;

    initial begin
	if(READ_LATENCY_A != 2 || READ_LATENCY_B != 2 ||
	   BYTE_WRITE_WIDTH_A != WRITE_DATA_WIDTH_A || BYTE_WRITE_WIDTH_B != WRITE_DATA_WIDTH_B ||
	   WRITE_DATA_WIDTH_A != WRITE_DATA_WIDTH_B) begin
	    $display("xpm_memory_tdpram model: unsupported configuration");
	    $fatal(1);
	end
    end

    reg [WRITE_DATA_WIDTH_A-1:0] mem [0:DEPTH-1];
    reg [READ_DATA_WIDTH_A-1:0] a0 = 0, a1 = 0;
    reg [READ_DATA_WIDTH_B-1:0] b0 = 0, b1 = 0;

    integer i;
    initial for(i = 0; i < DEPTH; i = i + 1) mem[i] = 0;

    always @(posedge clka) begin
	if(ena) begin
	    if(wea[0]) mem[addra] <= dina;
	    a0 <= wea[0] ? dina : mem[addra];
	end
	if(rsta) a1 <= 0;
	else if(regcea) a1 <= a0;
    end

    always @(posedge clkb) begin
	if(enb) begin
	    if(web[0]) mem[addrb] <= dinb;
	    b0 <= web[0] ? dinb : mem[addrb];
	end
	if(rstb) b1 <= 0;
	else if(regceb) b1 <= b0;
    end

    assign douta = a1;
    assign doutb = b1;
    assign dbiterra = 0;
    assign dbiterrb = 0;
    assign sbiterra = 0;
    assign sbiterrb = 0;

endmodule // xpm_memory_tdpram

`default_nettype wire
