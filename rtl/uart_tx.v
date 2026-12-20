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
    localparam [1:0] IDLE  = 2'd0,
                     START = 2'd1,
                     DATA  = 2'd2,
                     STOP  = 2'd3;

    reg [1:0] state;
    reg [3:0] tick_cnt;   // 0..15 ticks inside one bit
    reg [2:0] bit_idx;    // 0..7 data bit number
    reg [7:0] shreg;      // byte being sent, shifted right each bit

    always @(posedge clk) begin
        if (rst) begin
            state    <= IDLE;
            tick_cnt <= 4'd0;
            bit_idx  <= 3'd0;
            shreg    <= 8'd0;
            uart_txd <= 1'b1;
            tx_busy  <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    uart_txd <= 1'b1;
                    if (tx_start) begin
                        shreg    <= tx_data;   // latch byte; tx_data may change now
                        tick_cnt <= 4'd0;
                        uart_txd <= 1'b0;      // start bit begins immediately
                        tx_busy  <= 1'b1;
                        state    <= START;
                    end
                end

                START: if (tick) begin
                    if (tick_cnt == 4'd15) begin
                        tick_cnt <= 4'd0;
                        bit_idx  <= 3'd0;
                        uart_txd <= shreg[0];  // first data bit = LSB
                        state    <= DATA;
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end

                DATA: if (tick) begin
                    if (tick_cnt == 4'd15) begin
                        tick_cnt <= 4'd0;
                        if (bit_idx == 3'd7) begin
                            uart_txd <= 1'b1;  // stop bit
                            state    <= STOP;
                        end else begin
                            bit_idx  <= bit_idx + 1'b1;
                            shreg    <= {1'b0, shreg[7:1]};
                            uart_txd <= shreg[1];   // next bit (before shift lands)
                        end
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end

                STOP: if (tick) begin
                    if (tick_cnt == 4'd15) begin
                        tick_cnt <= 4'd0;
                        tx_busy  <= 1'b0;
                        state    <= IDLE;
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
