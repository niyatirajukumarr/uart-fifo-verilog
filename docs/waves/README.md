Put the four Vivado waveform screenshots here:

| File | Testbench | Signals | Where to zoom |
|---|---|---|---|
| `tx_frame.png` | tb_uart_tx | clk, tx_start, tx_data, uart_txd, tx_busy, u_dut/state | 0 to 90 us (first frame, 0xA5) |
| `loopback.png` | tb_uart_top | tx_wr_en, tx_wr_data, uart_txd, rx_empty, rx_rd_en, rx_rd_data | first ~90 us (byte 0x00 in, 0x00 out) |
| `fifo_flags.png` | tb_sync_fifo | clk, wr_en, wr_data, rd_en, rd_data, full, empty | 0 to ~400 ns (fill, then drain) |
| `frame_err.png` | tb_uart_top | uart_rxd, dut/u_rx/state, frame_err, rx_empty | the framing test: the `frame_err` pulse is at about 2.864 ms |
