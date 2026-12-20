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

    // TODO: body

endmodule
