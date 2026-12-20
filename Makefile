# Icarus Verilog + GTKWave flow
#   make            run all three testbenches
#   make fifo|tx|top    run one
#   make wave_tx    run tb_uart_tx with VCD dump and open GTKWave (also wave_fifo, wave_top)
#   make lint       iverilog -Wall on rtl/ (the pre-commit hook uses verilator if present)
#   make clean

RTL   := $(wildcard rtl/*.v)
BUILD := build
IVFLAGS := -g2005 -Wall

.PHONY: all fifo tx top lint clean wave_fifo wave_tx wave_top

all: fifo tx top

fifo: $(BUILD)/tb_sync_fifo.vvp ; vvp -n $<
tx:   $(BUILD)/tb_uart_tx.vvp   ; vvp -n $<
top:  $(BUILD)/tb_uart_top.vvp  ; vvp -n $<

$(BUILD)/%.vvp: tb/%.v $(RTL) | $(BUILD)
	iverilog $(IVFLAGS) -DDUMP_VCD -o $@ $(RTL) $<

$(BUILD):
	mkdir -p $(BUILD)

wave_fifo: $(BUILD)/tb_sync_fifo.vvp ; cd $(BUILD) && vvp -n tb_sync_fifo.vvp && gtkwave tb_sync_fifo.vcd &
wave_tx:   $(BUILD)/tb_uart_tx.vvp   ; cd $(BUILD) && vvp -n tb_uart_tx.vvp   && gtkwave tb_uart_tx.vcd &
wave_top:  $(BUILD)/tb_uart_top.vvp  ; cd $(BUILD) && vvp -n tb_uart_top.vvp  && gtkwave tb_uart_top.vcd &

lint:
	iverilog $(IVFLAGS) -tnull $(RTL)

clean:
	rm -rf $(BUILD) *.vcd
