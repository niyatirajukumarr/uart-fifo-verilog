// -----------------------------------------------------------------------------
// tb_uart_tx.v  -  Owner: Niyati
// Test "TX frame": send 0xA5, sample the line at every bit centre and expect
//   start 0, data 1,0,1,0,0,1,0,1 (LSB first), stop 1;
//   tx_busy must last 10 bit times.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps
module tb_uart_tx;
    localparam integer CLK_FREQ = 100_000_000;
    localparam integer BAUD     = 115_200;
    localparam integer DIV      = CLK_FREQ / (BAUD * 16);   // 54
    localparam real    CLK_NS   = 10.0;
    localparam real    BIT_NS   = 16.0 * DIV * CLK_NS;      // 8640 ns
    localparam real    TICK_NS  = DIV * CLK_NS;             // 540 ns

    reg        clk = 1'b0;
    reg        rst = 1'b1;
    reg        tx_start = 1'b0;
    reg  [7:0] tx_data  = 8'h00;
    wire       tick, uart_txd, tx_busy;

    always #(CLK_NS/2) clk = ~clk;

    baud_gen #(.CLK_FREQ(CLK_FREQ), .BAUD(BAUD)) u_baud (
        .clk(clk), .rst(rst), .tick(tick));
    uart_tx u_dut (
        .clk(clk), .rst(rst), .tick(tick),
        .tx_start(tx_start), .tx_data(tx_data),
        .uart_txd(uart_txd), .tx_busy(tx_busy));

    integer errors = 0;
    integer i;
    reg [9:0] expected;          // {stop, data[7:0], start}, sent bit 0 first
    realtime t_busy_rise, t_busy_fall, busy_len;

    task check(input cond, input [8*48-1:0] msg);
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("  FAIL @%0t ns: %0s", $time, msg);
            end
        end
    endtask

    // send one byte, sample the line at every bit centre, check tx_busy length
    task send_and_check(input [7:0] b);
        begin
            tx_data  = b;                // one-clock tx_start pulse
            tx_start = 1'b1;
            @(negedge clk);
            tx_start = 1'b0;
            tx_data  = 8'h00;            // DUT must have latched the byte already
            expected = {1'b1, b, 1'b0};

            @(negedge clk);              // start bit began at the last rising edge
            #(BIT_NS/2 - 2*CLK_NS);      // centre of start bit
            for (i = 0; i < 10; i = i + 1) begin
                if (uart_txd !== expected[i]) begin
                    errors = errors + 1;
                    $display("  FAIL byte %h bit %0d: got %b expected %b", b, i, uart_txd, expected[i]);
                end
                #(BIT_NS);
            end

            wait (tx_busy == 1'b0);
            @(negedge clk);
            busy_len = t_busy_fall - t_busy_rise;
            $display("  0x%h: tx_busy high for %0.1f ns (10 bit times = %0.1f ns)", b, busy_len, 10.0*BIT_NS);
            // start bit can be up to one tick short (it is not tick-aligned)
            check((busy_len > 10.0*BIT_NS - TICK_NS - 2*CLK_NS) &&
                  (busy_len < 10.0*BIT_NS + 2*CLK_NS), "tx_busy length is not 10 bit times");
            check(uart_txd == 1'b1, "line not idle-high after frame");
        end
    endtask

    // record tx_busy edges
    always @(posedge tx_busy) t_busy_rise = $realtime;
    always @(negedge tx_busy) t_busy_fall = $realtime;

    initial begin
`ifdef DUMP_VCD
        $dumpfile("tb_uart_tx.vcd");
        $dumpvars(0, tb_uart_tx);
`endif
        $display("=== tb_uart_tx ===");
        repeat (5) @(negedge clk);
        rst = 1'b0;
        repeat (5) @(negedge clk);
        check(uart_txd == 1'b1, "line not idle-high after reset");

        // 0xA5 is the frame from the plan (and the waveform screenshot).
        // 0xA5 = 1010_0101 is a bit-palindrome, so it cannot catch an
        // MSB-first bug; 0x4B = 0100_1011 can.
        send_and_check(8'hA5);
        repeat (20) @(negedge clk);
        send_and_check(8'h4B);

        if (errors == 0) $display("TX frame            : PASS");
        else             $display("TX frame            : FAIL (%0d errors)", errors);
        $display("tb_uart_tx done: %0d errors", errors);
        $finish;
    end
endmodule
