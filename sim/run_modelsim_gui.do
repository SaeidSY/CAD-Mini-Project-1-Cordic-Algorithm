# -----------------------------------------------------------------------------
# run_modelsim_gui.do - same thing, but leaves the waveforms on screen
#
#     vsim -do run_modelsim_gui.do
# -----------------------------------------------------------------------------

vlib work

vcom -2008 ../src/cordic_pkg.vhd
vcom -2008 ../src/cordic_step.vhd
vcom -2008 ../src/cordic_folded.vhd
vcom -2008 ../src/cordic_pipelined.vhd
vcom -2008 ../tb/tb_folded.vhd
vcom -2008 ../tb/tb_pipelined.vhd
vcom -2008 ../tb/tb_edge.vhd

# change N_UNITS here to look at a different architecture
vsim work.tb_folded -gN_UNITS=4

add wave -divider "control"
add wave -radix binary /tb_folded/clk
add wave -radix binary /tb_folded/rst
add wave -radix binary /tb_folded/start
add wave -radix binary /tb_folded/done

add wave -divider "input"
add wave -radix decimal /tb_folded/x_i
add wave -radix decimal /tb_folded/y_i

add wave -divider "output"
add wave -radix decimal /tb_folded/x_o
add wave -radix decimal /tb_folded/z_o

add wave -divider "internal state"
add wave -radix decimal /tb_folded/dut/state
add wave -radix decimal /tb_folded/dut/pass
add wave -radix decimal /tb_folded/dut/xr
add wave -radix decimal /tb_folded/dut/zr

run -all
