# UART with FIFO in Verilog

## Overview

A full-duplex UART (8N1, 115200 baud, 100 MHz clock) with a 16 x 8-bit FIFO on
each side. The user writes bytes into the TX FIFO and the transmitter sends them
out on `uart_txd` back to back. The receiver oversamples `uart_rxd` 16x and
samples each bit at its centre. It rejects glitches (false starts), flags bad
stop bits (`frame_err`) and pushes each good byte into the RX FIFO. A sticky
`rx_overflow` flag is set if a byte arrives while the RX FIFO is full.

## Block diagram

```mermaid
flowchart LR
    U1[user write<br/>tx_wr_en / tx_wr_data] --> TXF[TX FIFO<br/>16 x 8 FWFT]
    TXF -- rd_data --> TX[uart_tx<br/>IDLE/START/DATA/STOP]
    TX -- tx_busy --> CTL{{"tx_start = !empty & !tx_busy"}}
    CTL -- rd_en / tx_start --> TXF
    TX --> TXD((uart_txd))
    BG[baud_gen<br/>tick = 16 x baud] -- tick --> TX
    BG -- tick --> RX
    RXD((uart_rxd)) --> SYNC[2-flop sync] --> RX[uart_rx<br/>mid-bit sampling]
    RX -- rx_done / rx_data --> RXF[RX FIFO<br/>16 x 8 FWFT]
    RX -- frame_err --> ST[status]
    RXF -- full & rx_done --> OVF[rx_overflow<br/>sticky]
    RXF --> U2[user read<br/>rx_rd_en / rx_rd_data]
```

<!-- Day 2: export a PNG to docs/block_diagram.png and link it here if you prefer an image. -->

## Spec

| Item | Choice |
|---|---|
| Clock | 100 MHz, single domain (`CLK_FREQ` parameter) |
| Baud rate | 115200 (`BAUD` parameter) |
| Baud tick | 16 x baud, divisor 100e6 / (115200 x 16) = 54 (about 0.5 % error) |
| Frame | 8N1: start 0, 8 data bits LSB first, no parity, stop 1. Line idles high |
| RX sampling | Falling edge, wait 8 ticks to the middle of the start bit and recheck, then sample every 16 ticks |
| Framing error | Stop bit sampled as 0: `frame_err` pulses for one clock and the byte is dropped |
| FIFO | Synchronous, 8 wide, 16 deep (`DEPTH`), first-word fall-through, wrap-bit pointers |
| Overflow | Byte arrives while RX FIFO is full: sticky `rx_overflow` until reset |
| Reset | Synchronous, active-high `rst` in every module |
| Async input | `uart_rxd` goes through a 2-flop synchronizer |

## Modules and authors

| File | Owner | What it does |
|---|---|---|
| `rtl/baud_gen.v` | Niyati | Counter that pulses `tick` at 16 x baud |
| `rtl/uart_tx.v` | Niyati | FSM IDLE, START, DATA, STOP. Shifts out LSB first |
| `rtl/uart_rx.v` | Niyati | Synchronizer, false-start check, mid-bit sampling, framing error |
| `tb/tb_uart_tx.v` | Niyati | Checks transmitted frames bit by bit |
| `rtl/sync_fifo.v` | Sreenivas | 16 x 8 FWFT FIFO with full, empty, wrap-bit pointers |
| `tb/tb_sync_fifo.v` | Sreenivas | Fill, drain, order and boundary checks |
| `tb/tb_uart_top.v` | Sreenivas | Self-checking loopback and error tests |
| `rtl/uart_top.v` | Both | Wires two FIFOs, TX, RX and the baud generator together |

## How to simulate

**Icarus Verilog + GTKWave**

```
make              # all testbenches (Linux / macOS / Git Bash with make)
make wave_tx      # run tb_uart_tx and open the waveform
```

On Windows without `make`:

```
.\sim\run_tests.ps1
.\sim\run_tests.ps1 tb_uart_tx -Wave
```

**Vivado (xsim)**, from the repo root:

```
vivado -mode batch -source sim/run_xsim.tcl                       # all tests
vivado -mode gui   -source sim/run_xsim.tcl -tclargs tb_uart_tx gui   # waveform
vivado -mode batch -source sim/run_synth.tcl                      # LUT / FF counts
```

## Test results

Every testbench checks itself and prints PASS or FAIL with an error count.

| Test | Testbench | Stimulus | Icarus 12 | Vivado 2026.2 xsim |
|---|---|---|---|---|
| FIFO fill and full | tb_sync_fifo | Write 16, then a 17th | PASS | PASS |
| FIFO drain and order | tb_sync_fifo | Read all 16 | PASS | PASS |
| FIFO read and write together | tb_sync_fifo | 20 cycles of rd+wr while half full | PASS | PASS |
| FIFO reset | tb_sync_fifo | `rst` while half full | PASS | PASS |
| TX frame | tb_uart_tx | 0xA5 and 0x4B, sampled at bit centres; `tx_busy` = 10 bit times | PASS | PASS |
| Loopback | tb_uart_top | 0x00, 0xFF, 0x55, 0xAA, 0x01, 0x80 + 10 random | PASS | PASS |
| Back-to-back burst | tb_uart_top | 16 bytes in 16 clocks | PASS | PASS |
| Framing error | tb_uart_top | Stop bit = 0, then a good frame | PASS | PASS |
| False start | tb_uart_top | `uart_rxd` low for 1/4 bit | PASS | PASS |
| RX overflow | tb_uart_top | 17 bytes, no reads | PASS | PASS |

The tests that drive `uart_rxd` directly use the true 115200 bit time (8680.6 ns).
The design's own bit time is 8640 ns, so these tests also show that the receiver
handles the 0.5 % rate mismatch it would see from a real PC.

TX also uses 0x4B because 0xA5 (1010_0101) reads the same in both bit orders and
would not catch an MSB-first bug.

## Waveforms

| | |
|---|---|
| ![TX frame](docs/waves/tx_frame.png) | One TX frame of 0xA5: start, 8 data bits LSB first, stop |
| ![Loopback](docs/waves/loopback.png) | A byte written to the TX FIFO comes out of the RX FIFO |
| ![FIFO flags](docs/waves/fifo_flags.png) | `full` rises on the 16th write, `empty` after the last read |
| ![Framing error](docs/waves/frame_err.png) | Stop bit sampled low and the `frame_err` pulse |

## Resource use

Vivado 2026.2 synthesis of `uart_top`, xc7a35tcpg236-1 (Basys3), out-of-context
(`sim/run_synth.tcl`). 0 warnings, 0 latches.

| Resource | Used | Available | Util |
|---|---|---|---|
| Slice LUTs | 78 | 20800 | 0.38 % |
| of which LUT as logic | 62 | | |
| of which LUT as distributed RAM (the two FIFOs) | 16 | | |
| Slice registers (flip-flops) | 77 | 41600 | 0.19 % |
| Latches | 0 | | |
