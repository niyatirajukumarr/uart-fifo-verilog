// -----------------------------------------------------------------------------
// uart_tx.v  -  Owner: Niyati
// 8N1 transmitter. States IDLE -> START -> DATA (x8, LSB first) -> STOP.
// Each bit is held for 16 ticks of baud_gen (16 x BAUD).
// tx_start is sampled only in IDLE (i.e. when !tx_busy).
// tx_busy is high from the cycle after tx_start until the stop bit ends,
// so tx_busy == 0 exactly when the FSM is in IDLE.
// -----------------------------------------------------------------------------
`timescale 1ns / 1ps

module uart_tx (
    input  wire       clk, rst, tick,
    input  wire       tx_start,  // 1-clock pulse, sampled only when !tx_busy
    input  wire [7:0] tx_data,
    output reg        uart_txd,  // idles high
    output reg        tx_busy
);

    // TODO: body

endmodule
