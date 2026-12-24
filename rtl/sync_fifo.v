// -----------------------------------------------------------------------------
// sync_fifo.v  -  Owner: Sreenivas
// Synchronous first-word-fall-through FIFO.
//  * rd_data always shows the oldest word (combinational read), valid when !empty.
//    rd_en just pops it - no extra wait cycle for the reader.
//  * Pointers are AW+1 bits. The extra MSB is a wrap bit:
//        empty : pointers fully equal
//        full  : address bits equal, wrap bits different
//  * Write when full and read when empty are ignored.
//  * DEPTH must be a power of two.
// -----------------------------------------------------------------------------
`timescale 1ns / 1ps

module sync_fifo #(
    parameter WIDTH = 8,
    parameter DEPTH = 16
) (
    input  wire             clk, rst,
    input  wire             wr_en, rd_en,
    input  wire [WIDTH-1:0] wr_data,
    output wire [WIDTH-1:0] rd_data, // oldest word, valid when !empty
    output wire             full, empty
);
    localparam integer AW = $clog2(DEPTH);

    reg [WIDTH-1:0] mem [0:DEPTH-1];
    reg [AW:0]      wr_ptr, rd_ptr;     // one extra wrap bit

    wire do_wr = wr_en & ~full;
    wire do_rd = rd_en & ~empty;

    assign empty   = (wr_ptr == rd_ptr);
    assign full    = (wr_ptr[AW] != rd_ptr[AW]) &&
                     (wr_ptr[AW-1:0] == rd_ptr[AW-1:0]);
    assign rd_data = mem[rd_ptr[AW-1:0]];

    // memory has no reset (maps to distributed RAM); only pointers reset
    always @(posedge clk) begin
        if (do_wr)
            mem[wr_ptr[AW-1:0]] <= wr_data;
    end

    always @(posedge clk) begin
        if (rst) begin
            wr_ptr <= {(AW+1){1'b0}};
            rd_ptr <= {(AW+1){1'b0}};
        end else begin
            if (do_wr) wr_ptr <= wr_ptr + 1'b1;
            if (do_rd) rd_ptr <= rd_ptr + 1'b1;
        end
    end
endmodule
