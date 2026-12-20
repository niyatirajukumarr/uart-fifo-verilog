// -----------------------------------------------------------------------------
// baud_gen.v  -  Owner: Niyati
// Pulses `tick` for one clock at 16 x BAUD.
//   DIV = CLK_FREQ / (BAUD * 16) = 100e6 / 1_843_200 = 54   (integer division)
//   Real tick rate = 100e6 / 54 = 1.8519 MHz -> 115740 baud, +0.47 % error
// uart_tx counts 16 ticks per bit; uart_rx uses the same tick to oversample.
// -----------------------------------------------------------------------------
`timescale 1ns / 1ps

module baud_gen #(
    parameter CLK_FREQ = 100_000_000,
    parameter BAUD     = 115_200
) (
    input  wire clk, rst,
    output reg  tick            // 1-clock pulse at 16 x BAUD
);
    localparam integer DIV  = CLK_FREQ / (BAUD * 16);
    localparam integer LAST = DIV - 1;
    localparam integer W    = (DIV > 1) ? $clog2(DIV) : 1;

    reg [W-1:0] cnt;

    always @(posedge clk) begin
        if (rst) begin
            cnt  <= {W{1'b0}};
            tick <= 1'b0;
        end else if (cnt == LAST[W-1:0]) begin
            cnt  <= {W{1'b0}};
            tick <= 1'b1;
        end else begin
            cnt  <= cnt + 1'b1;
            tick <= 1'b0;
        end
    end
endmodule
