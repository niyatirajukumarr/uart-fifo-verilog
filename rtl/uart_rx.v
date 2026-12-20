// -----------------------------------------------------------------------------
// uart_rx.v  -  Owner: Niyati
// 8N1 receiver with 16x oversampling.
//  1. uart_rxd -> 2-flop synchronizer (rxd_meta -> rxd_sync), avoids metastability
//  2. IDLE : wait for a falling edge (rxd_prev=1, rxd_sync=0)
//  3. START: count 8 ticks to the middle of the start bit and re-check the line.
//            Still low -> real start. High -> glitch, back to IDLE (false start).
//  4. DATA : every 16 ticks sample one bit (centre of the bit), LSB first.
//  5. STOP : 16 ticks later sample the stop bit.
//            1 -> rx_done pulse with rx_data.  0 -> frame_err pulse, byte dropped.
// -----------------------------------------------------------------------------
`timescale 1ns / 1ps

module uart_rx (
    input  wire       clk, rst, tick,
    input  wire       uart_rxd,  // raw pin, synchronize inside
    output reg  [7:0] rx_data,
    output reg        rx_done,   // 1-clock pulse, good byte
    output reg        frame_err  // 1-clock pulse, bad stop bit
);

    // TODO: body

endmodule
