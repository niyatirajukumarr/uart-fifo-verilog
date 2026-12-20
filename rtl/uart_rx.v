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
    localparam [1:0] IDLE  = 2'd0,
                     START = 2'd1,
                     DATA  = 2'd2,
                     STOP  = 2'd3;

    // ---- 2-flop synchronizer + edge detect (line idles high, so reset to 1)
    reg rxd_meta, rxd_sync, rxd_prev;
    always @(posedge clk) begin
        if (rst) begin
            rxd_meta <= 1'b1;
            rxd_sync <= 1'b1;
            rxd_prev <= 1'b1;
        end else begin
            rxd_meta <= uart_rxd;
            rxd_sync <= rxd_meta;
            rxd_prev <= rxd_sync;
        end
    end
    wire fall = rxd_prev & ~rxd_sync;

    // ---- receive FSM
    reg [1:0] state;
    reg [3:0] tick_cnt;
    reg [2:0] bit_idx;
    reg [7:0] shreg;

    always @(posedge clk) begin
        if (rst) begin
            state     <= IDLE;
            tick_cnt  <= 4'd0;
            bit_idx   <= 3'd0;
            shreg     <= 8'd0;
            rx_data   <= 8'd0;
            rx_done   <= 1'b0;
            frame_err <= 1'b0;
        end else begin
            rx_done   <= 1'b0;      // default: pulses last one clock
            frame_err <= 1'b0;

            case (state)
                IDLE: if (fall) begin
                    tick_cnt <= 4'd0;
                    state    <= START;
                end

                START: if (tick) begin
                    if (tick_cnt == 4'd7) begin          // middle of start bit
                        tick_cnt <= 4'd0;
                        if (rxd_sync == 1'b0) begin
                            bit_idx <= 3'd0;
                            state   <= DATA;
                        end else begin
                            state   <= IDLE;             // false start (glitch)
                        end
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end

                DATA: if (tick) begin
                    if (tick_cnt == 4'd15) begin         // middle of data bit
                        tick_cnt <= 4'd0;
                        shreg    <= {rxd_sync, shreg[7:1]};  // LSB arrives first
                        if (bit_idx == 3'd7)
                            state <= STOP;
                        else
                            bit_idx <= bit_idx + 1'b1;
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end

                STOP: if (tick) begin
                    if (tick_cnt == 4'd15) begin         // middle of stop bit
                        tick_cnt <= 4'd0;
                        if (rxd_sync == 1'b1) begin
                            rx_data <= shreg;
                            rx_done <= 1'b1;
                        end else begin
                            frame_err <= 1'b1;
                        end
                        state <= IDLE;
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
