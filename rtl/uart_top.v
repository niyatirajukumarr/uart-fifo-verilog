// -----------------------------------------------------------------------------
// uart_top.v  -  Owners: Niyati + Sreenivas
//
//  user --tx_wr_en/tx_wr_data--> [TX FIFO] --rd_data--> [uart_tx] --> uart_txd
//                                    ^ rd_en = tx_start         ^ tick
//                                                          [baud_gen]
//                                                               v tick
//  user <--rx_rd_data/rx_rd_en-- [RX FIFO] <--rx_done/rx_data-- [uart_rx] <-- uart_rxd
//
//  * TX side : when the TX FIFO has data and the transmitter is idle, pulse
//              tx_start and rd_en in the same clock. FWFT means rd_data is
//              already the byte to send.
//  * RX side : each good byte (rx_done) is written to the RX FIFO unless it is
//              full; a byte arriving while full sets sticky rx_overflow.
// -----------------------------------------------------------------------------
`timescale 1ns / 1ps

module uart_top #(
    parameter CLK_FREQ = 100_000_000,
    parameter BAUD     = 115_200
) (
    input  wire       clk, rst,
    input  wire       tx_wr_en,
    input  wire [7:0] tx_wr_data,
    output wire       tx_full,
    input  wire       rx_rd_en,
    output wire [7:0] rx_rd_data,
    output wire       rx_empty,
    output wire       frame_err,
    output reg        rx_overflow,
    output wire       uart_txd,
    input  wire       uart_rxd
);
    // ---------------- baud tick (shared by TX and RX)
    wire tick;
    baud_gen #(.CLK_FREQ(CLK_FREQ), .BAUD(BAUD)) u_baud (
        .clk(clk), .rst(rst), .tick(tick)
    );

    // ---------------- transmit path
    wire [7:0] tx_fifo_data;
    wire       tx_empty;
    wire       tx_busy;
    wire       tx_start = ~tx_empty & ~tx_busy;

    sync_fifo #(.WIDTH(8), .DEPTH(16)) u_tx_fifo (
        .clk(clk), .rst(rst),
        .wr_en(tx_wr_en), .rd_en(tx_start),
        .wr_data(tx_wr_data), .rd_data(tx_fifo_data),
        .full(tx_full), .empty(tx_empty)
    );

    uart_tx u_tx (
        .clk(clk), .rst(rst), .tick(tick),
        .tx_start(tx_start), .tx_data(tx_fifo_data),
        .uart_txd(uart_txd), .tx_busy(tx_busy)
    );

    // ---------------- receive path
    wire [7:0] rx_byte;
    wire       rx_done;
    wire       rx_full;

    uart_rx u_rx (
        .clk(clk), .rst(rst), .tick(tick),
        .uart_rxd(uart_rxd),
        .rx_data(rx_byte), .rx_done(rx_done), .frame_err(frame_err)
    );

    sync_fifo #(.WIDTH(8), .DEPTH(16)) u_rx_fifo (
        .clk(clk), .rst(rst),
        .wr_en(rx_done & ~rx_full), .rd_en(rx_rd_en),
        .wr_data(rx_byte), .rd_data(rx_rd_data),
        .full(rx_full), .empty(rx_empty)
    );

    // ---------------- sticky overflow flag (cleared only by reset)
    always @(posedge clk) begin
        if (rst)
            rx_overflow <= 1'b0;
        else if (rx_done & rx_full)
            rx_overflow <= 1'b1;
    end
endmodule
