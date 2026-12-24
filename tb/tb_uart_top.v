// -----------------------------------------------------------------------------
// tb_uart_top.v  -  Owner: Sreenivas
// Self-checking system tests for uart_top:
//   1. Loopback          : uart_txd tied to uart_rxd, 6 corner bytes + 10 random
//   2. Back-to-back burst: 16 bytes written in 16 clocks, arrive in order, no gaps
//   3. Framing error     : stop bit = 0 -> frame_err pulse, RX FIFO stays empty
//   4. False start       : rxd low for 1/4 bit -> nothing received, no error
//   5. RX overflow       : 17 bytes, no reads -> rx_overflow sticky until reset
// The direct-drive tests (3, 4) use the TRUE 115200 bit time (8680.6 ns),
// not the design's 8640 ns, to show the receiver tolerates the 0.5 % mismatch
// it would see from a real PC.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps
module tb_uart_top;
    localparam integer CLK_FREQ = 100_000_000;
    localparam integer BAUD     = 115_200;
    localparam real    CLK_NS   = 10.0;
    localparam real    BIT_NS   = 1.0e9 / BAUD;              // 8680.6 ns
    localparam integer FRAME_CLKS = 10 * (CLK_FREQ / BAUD);  // ~8680 clocks
    localparam integer TIMEOUT    = 3 * FRAME_CLKS;

    // ---------------- DUT signals
    reg        clk = 1'b0;
    reg        rst = 1'b1;
    reg        tx_wr_en = 1'b0;
    reg  [7:0] tx_wr_data = 8'h00;
    reg        rx_rd_en = 1'b0;
    wire       tx_full, rx_empty, frame_err, rx_overflow, uart_txd;
    wire [7:0] rx_rd_data;

    reg  loopback = 1'b1;     // 1: rxd = txd   0: rxd driven by the testbench
    reg  rxd_drv  = 1'b1;
    wire uart_rxd = loopback ? uart_txd : rxd_drv;

    always #(CLK_NS/2) clk = ~clk;

    uart_top #(.CLK_FREQ(CLK_FREQ), .BAUD(BAUD)) dut (
        .clk(clk), .rst(rst),
        .tx_wr_en(tx_wr_en), .tx_wr_data(tx_wr_data), .tx_full(tx_full),
        .rx_rd_en(rx_rd_en), .rx_rd_data(rx_rd_data), .rx_empty(rx_empty),
        .frame_err(frame_err), .rx_overflow(rx_overflow),
        .uart_txd(uart_txd), .uart_rxd(uart_rxd));

    // ---------------- bookkeeping
    integer errors = 0, test_start_err = 0, i;
    integer seed = 2026;      // fixed seed -> same 'random' bytes every run
    integer fe_count  = 0;    // frame_err pulses seen
    integer gap_clks  = 0;    // clocks where TX FIFO had data but TX was idle
    reg [7:0] sent [0:31];
    reg [7:0] corner [0:5];

    always @(posedge clk) begin
        if (frame_err) fe_count = fe_count + 1;
        if (!dut.tx_empty && !dut.tx_busy) gap_clks = gap_clks + 1;
    end

    task check(input cond, input [8*56-1:0] msg);
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("  FAIL @%0t ns: %0s", $time, msg);
            end
        end
    endtask

    task report(input [8*20-1:0] name);
        begin
            if (errors == test_start_err) $display("%0s: PASS", name);
            else $display("%0s: FAIL (%0d errors)", name, errors - test_start_err);
            test_start_err = errors;
        end
    endtask

    task do_reset;
        begin
            rst = 1'b1; repeat (4) @(negedge clk); rst = 1'b0; repeat (4) @(negedge clk);
        end
    endtask

    // write one byte into the TX FIFO (waits while full)
    task send_byte(input [7:0] b);
        begin
            while (tx_full) @(negedge clk);
            tx_wr_en = 1'b1; tx_wr_data = b;
            @(negedge clk);
            tx_wr_en = 1'b0;
        end
    endtask

    // wait for a byte in the RX FIFO, compare, pop it
    task read_byte(input [7:0] expected);
        integer t;
        begin
            t = 0;
            while (rx_empty && t < TIMEOUT) begin @(negedge clk); t = t + 1; end
            if (rx_empty) begin
                errors = errors + 1;
                $display("  FAIL @%0t ns: timeout waiting for byte %h", $time, expected);
            end else begin
                if (rx_rd_data !== expected) begin
                    errors = errors + 1;
                    $display("  FAIL @%0t ns: got %h expected %h", $time, rx_rd_data, expected);
                end
                rx_rd_en = 1'b1; @(negedge clk); rx_rd_en = 1'b0;
            end
        end
    endtask

    // drive one raw serial frame on uart_rxd (loopback must be 0)
    task drive_frame(input [7:0] b, input stop_bit);
        integer k;
        begin
            rxd_drv = 1'b0; #(BIT_NS);                       // start
            for (k = 0; k < 8; k = k + 1) begin
                rxd_drv = b[k]; #(BIT_NS);                   // data, LSB first
            end
            rxd_drv = stop_bit; #(BIT_NS);                   // stop
            rxd_drv = 1'b1;                                  // back to idle
        end
    endtask

    task idle_bits(input integer n);
        begin
            #(n * BIT_NS);
            @(negedge clk);
        end
    endtask

    initial begin
`ifdef DUMP_VCD
        $dumpfile("tb_uart_top.vcd");
        $dumpvars(0, tb_uart_top);
`endif
        $display("=== tb_uart_top ===");
        corner[0] = 8'h00; corner[1] = 8'hFF; corner[2] = 8'h55;
        corner[3] = 8'hAA; corner[4] = 8'h01; corner[5] = 8'h80;
        for (i = 0; i < 6;  i = i + 1) sent[i] = corner[i];
        for (i = 6; i < 16; i = i + 1) sent[i] = $random(seed);

        @(negedge clk);
        do_reset;
        check(rx_empty && !tx_full && uart_txd && !rx_overflow, "bad state after reset");

        // ---------------- 1. loopback, one byte at a time
        loopback = 1'b1;
        for (i = 0; i < 16; i = i + 1) begin
            send_byte(sent[i]);
            read_byte(sent[i]);
        end
        check(fe_count == 0, "unexpected frame_err in loopback");
        check(rx_empty, "RX FIFO not empty after loopback");
        report("Loopback            ");

        // ---------------- 2. back-to-back burst: 16 writes in 16 clocks
        for (i = 0; i < 16; i = i + 1) sent[i] = 8'hC0 + i;
        gap_clks = 0;
        for (i = 0; i < 16; i = i + 1) begin
            tx_wr_en = 1'b1; tx_wr_data = sent[i];
            @(negedge clk);
            check(!(tx_full && i < 15), "TX FIFO full during 16-byte burst");
        end
        tx_wr_en = 1'b0;
        for (i = 0; i < 16; i = i + 1) read_byte(sent[i]);
        wait (!dut.tx_busy); @(negedge clk);
        // TX may sit idle for exactly 1 clock per frame (the tx_start cycle)
        $display("  idle clocks with data waiting: %0d for 16 frames", gap_clks);
        check(gap_clks <= 16, "gaps between back-to-back frames");
        report("Back-to-back burst  ");

        // ---------------- 3. framing error
        loopback = 1'b0; rxd_drv = 1'b1;
        idle_bits(2);
        fe_count = 0;
        drive_frame(8'h3C, 1'b0);                        // bad stop bit
        idle_bits(2);
        check(fe_count == 1, "frame_err did not pulse exactly once");
        check(rx_empty, "byte with bad stop bit was written to RX FIFO");
        // receiver must recover and take the next good frame
        drive_frame(8'h3C, 1'b1);
        idle_bits(1);
        read_byte(8'h3C);
        check(fe_count == 1, "frame_err on a good frame");
        report("Framing error       ");

        // ---------------- 4. false start (glitch of 1/4 bit)
        fe_count = 0;
        rxd_drv = 1'b0; #(BIT_NS/4); rxd_drv = 1'b1;
        idle_bits(12);
        check(rx_empty, "glitch produced a byte");
        check(fe_count == 0, "glitch produced frame_err");
        // and a real frame right after still works
        drive_frame(8'h96, 1'b1);
        idle_bits(1);
        read_byte(8'h96);
        report("False start         ");

        // ---------------- 5. RX overflow: 17 bytes, never read
        loopback = 1'b1;
        for (i = 0; i < 17; i = i + 1) sent[i] = 8'h20 + i;
        for (i = 0; i < 16; i = i + 1) send_byte(sent[i]);
        wait (dut.rx_full); @(negedge clk);
        check(!rx_overflow, "rx_overflow set before the 17th byte");
        send_byte(sent[16]);
        for (i = 0; i < TIMEOUT && !rx_overflow; i = i + 1) @(negedge clk);
        check(rx_overflow, "rx_overflow not set by 17th byte");
        idle_bits(20);
        check(rx_overflow, "rx_overflow is not sticky");
        // the 16 stored bytes are the first 16, in order (17th dropped)
        for (i = 0; i < 16; i = i + 1) read_byte(sent[i]);
        check(rx_empty, "dropped byte ended up in RX FIFO");
        check(rx_overflow, "rx_overflow cleared by reading");
        do_reset;
        check(!rx_overflow, "rx_overflow not cleared by reset");
        report("RX overflow         ");

        $display("tb_uart_top done: %0d errors", errors);
        if (errors == 0) $display("ALL TESTS PASSED");
        $finish;
    end

    // global watchdog
    initial begin
        #20_000_000;
        $display("FAIL: global timeout");
        $finish;
    end
endmodule
