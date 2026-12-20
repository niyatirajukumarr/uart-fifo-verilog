# Coding rules

1. **Naming:** `snake_case` for modules, signals and files. Active-low signals end in `_n`.
2. **One module per file**, file name = module name (`rtl/uart_tx.v` holds `module uart_tx`).
3. **Synchronous, active-high `rst`** in every module. No asynchronous resets.
4. **No latches:** every `always` block is either `@(posedge clk)` with non-blocking `<=`,
   or fully assigns its outputs on every path. Every `case` has a `default`.
5. **Sized literals** in RTL (`4'd15`, `1'b1`), so lint has nothing to warn about.
6. **No tool-generated files in git** (see `.gitignore`: Vivado `.Xil/`, logs, `*.vcd`, `build/`).
7. **Every testbench checks itself** and prints `PASS` / `FAIL` with an error count.
8. **Commit only your own files** from your own GitHub account (owner table in `README.md`).

## Checks before every commit

Enable the hook once per clone:

```
git config core.hooksPath .githooks
```

It runs `verilator --lint-only -Wall` on `rtl/` (falls back to `iverilog -Wall` if
verilator is missing) and a `gitleaks` secrets scan, and blocks the commit on any
warning.
