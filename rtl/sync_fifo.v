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

    // TODO: body

endmodule
