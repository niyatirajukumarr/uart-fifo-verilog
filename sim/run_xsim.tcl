# Vivado (xsim) simulation of all testbenches.
#
# Batch, all tests (run from the repo root):
#   vivado -mode batch -source sim/run_xsim.tcl
# Batch, one test:
#   vivado -mode batch -source sim/run_xsim.tcl -tclargs tb_uart_top
# GUI, one test, waveform stays open for screenshots:
#   vivado -mode gui -source sim/run_xsim.tcl -tclargs tb_uart_tx gui
#
# Part is the Basys3 Artix-7 (xc7a35tcpg236-1); change it if your board differs.

set root [file normalize [file join [file dirname [info script]] ..]]
set tbs  {tb_sync_fifo tb_uart_tx tb_uart_top}
if {$argc > 0} { set tbs [list [lindex $argv 0]] }
set gui [expr {$argc > 1 && [lindex $argv 1] eq "gui"}]

create_project -force uart_sim [file join $root build vivado_sim] -part xc7a35tcpg236-1
add_files -norecurse [glob [file join $root rtl *.v]]
add_files -fileset sim_1 -norecurse [glob [file join $root tb *.v]]
set_property -name {xsim.simulate.runtime} -value {all} -objects [get_filesets sim_1]

foreach tb $tbs {
    puts "##### $tb"
    set_property top $tb [get_filesets sim_1]
    set_property top_lib xil_defaultlib [get_filesets sim_1]
    update_compile_order -fileset sim_1
    launch_simulation
    if {!$gui} { close_sim -force }
}
