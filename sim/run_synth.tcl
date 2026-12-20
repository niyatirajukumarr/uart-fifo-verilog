# Vivado synthesis of uart_top for the README "Resource use" table.
#   vivado -mode batch -source sim/run_synth.tcl
# Out-of-context mode: no pin constraints needed, I/O buffers are not counted.
# Look for "Slice LUTs" and "Slice Registers" in build/utilization.txt.

set root [file normalize [file join [file dirname [info script]] ..]]
file mkdir [file join $root build]
read_verilog [glob [file join $root rtl *.v]]
synth_design -top uart_top -part xc7a35tcpg236-1 -mode out_of_context
report_utilization -file [file join $root build utilization.txt]
report_utilization
