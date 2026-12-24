// -----------------------------------------------------------------------------
// tb_sync_fifo.v  -  Owner: Sreenivas
// Tests: fill and full, drain and order, read+write together, reset.
// Inputs are driven on the falling edge, checks happen on the falling edge
// (half a clock after the rising edge that updated the FIFO).
// -----------------------------------------------------------------------------
`timescale 1ns/1ps
module tb_sync_fifo;
    localparam integer WIDTH = 8;
    localparam integer DEPTH = 16;

    reg              clk = 1'b0;
    reg              rst = 1'b1;
    reg              wr_en = 1'b0, rd_en = 1'b0;
    reg  [WIDTH-1:0] wr_data = 0;
    wire [WIDTH-1:0] rd_data;
    wire             full, empty;

    always #5 clk = ~clk;

    sync_fifo #(.WIDTH(WIDTH), .DEPTH(DEPTH)) u_dut (
        .clk(clk), .rst(rst), .wr_en(wr_en), .rd_en(rd_en),
        .wr_data(wr_data), .rd_data(rd_data), .full(full), .empty(empty));

    integer errors = 0, test_start_err, i;
    reg [WIDTH-1:0] next_wr, next_rd;   // reference model: values are sequential

    task check(input cond, input [8*48-1:0] msg);
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("  FAIL @%0t ns: %0s", $time, msg);
            end
        end
    endtask

    // one clock with the given controls; returns at the next falling edge
    task cycle(input w, input r, input [WIDTH-1:0] d);
        begin
            wr_en = w; rd_en = r; wr_data = d;
            @(negedge clk);
            wr_en = 1'b0; rd_en = 1'b0;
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
            rst = 1'b1; @(negedge clk); @(negedge clk); rst = 1'b0; @(negedge clk);
        end
    endtask

    initial begin
`ifdef DUMP_VCD
        $dumpfile("tb_sync_fifo.vcd");
        $dumpvars(0, tb_sync_fifo);
`endif
        $display("=== tb_sync_fifo ===");
        test_start_err = 0;
        @(negedge clk);
        do_reset;
        check(empty && !full, "flags wrong after reset");

        // ---------------- 1. fill and full
        next_wr = 8'h10;
        for (i = 1; i <= DEPTH; i = i + 1) begin
            cycle(1'b1, 1'b0, next_wr);
            next_wr = next_wr + 1'b1;
            check(!empty, "empty high while filling");
            if (i < DEPTH) check(!full, "full rose too early");
            else           check(full,  "full did not rise on 16th write");
        end
        cycle(1'b1, 1'b0, 8'hEE);                  // 17th write: must be ignored
        check(full, "full dropped after ignored write");
        report("FIFO fill and full  ");

        // ---------------- 2. drain and order
        next_rd = 8'h10;
        for (i = 1; i <= DEPTH; i = i + 1) begin
            check(rd_data == next_rd, "wrong data / order on drain");
            if (rd_data != next_rd)
                $display("    got %h expected %h", rd_data, next_rd);
            cycle(1'b0, 1'b1, 8'h00);
            next_rd = next_rd + 1'b1;
            check(!full, "full still high after a read");
            if (i < DEPTH) check(!empty, "empty rose too early");
            else           check(empty,  "empty did not rise after last read");
        end
        cycle(1'b0, 1'b1, 8'h00);                  // read when empty: ignored
        check(empty && !full, "read-when-empty changed flags");
        report("FIFO drain and order");

        // ---------------- 3. read and write in the same cycle while half full
        next_wr = 8'h40; next_rd = 8'h40;
        for (i = 0; i < DEPTH/2; i = i + 1) begin
            cycle(1'b1, 1'b0, next_wr); next_wr = next_wr + 1'b1;
        end
        for (i = 0; i < 20; i = i + 1) begin
            check(rd_data == next_rd, "wrong data during simultaneous rd/wr");
            cycle(1'b1, 1'b1, next_wr);
            next_wr = next_wr + 1'b1; next_rd = next_rd + 1'b1;
            check(!empty && !full, "flags changed during simultaneous rd/wr");
        end
        // count must still be DEPTH/2: exactly 8 reads empty it
        for (i = 1; i <= DEPTH/2; i = i + 1) begin
            check(rd_data == next_rd, "wrong data draining after rd/wr");
            cycle(1'b0, 1'b1, 8'h00); next_rd = next_rd + 1'b1;
            if (i < DEPTH/2) check(!empty, "count dropped during rd/wr test");
            else             check(empty,  "count grew during rd/wr test");
        end
        report("FIFO read+write     ");

        // ---------------- 4. reset while half full
        for (i = 0; i < DEPTH/2; i = i + 1) cycle(1'b1, 1'b0, i[7:0]);
        check(!empty, "FIFO should hold data before reset");
        do_reset;
        check(empty && !full, "flags wrong after reset while half full");
        report("FIFO reset          ");

        $display("tb_sync_fifo done: %0d errors", errors);
        $finish;
    end
endmodule
