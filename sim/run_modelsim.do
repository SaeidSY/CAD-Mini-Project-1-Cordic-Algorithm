# -----------------------------------------------------------------------------
# run_modelsim.do - the same sweep in ModelSim / Questa
#
# Batch mode (prints the CSV to the transcript):
#     vsim -c -do run_modelsim.do
#
# GUI mode (waveforms): use the companion script instead
#     vsim -do run_modelsim_gui.do
#
# Note: VHDL generics are overridden with -g<NAME>=<value>.
# The testbenches call std.env.finish, so a run stops by itself; the bounded
# "run 200 us" is only a safety net in case a design hangs.
# -----------------------------------------------------------------------------

vlib work

vcom -2008 ../src/cordic_pkg.vhd
vcom -2008 ../src/cordic_step.vhd
vcom -2008 ../src/cordic_folded.vhd
vcom -2008 ../src/cordic_pipelined.vhd
vcom -2008 ../tb/tb_folded.vhd
vcom -2008 ../tb/tb_pipelined.vhd
vcom -2008 ../tb/tb_edge.vhd

# ---- folded architectures: one unit per N_UNITS -----------------------------
vsim -c work.tb_folded -gN_UNITS=1  -do "run 200 us; quit -f"
vsim -c work.tb_folded -gN_UNITS=2  -do "run 200 us; quit -f"
vsim -c work.tb_folded -gN_UNITS=4  -do "run 200 us; quit -f"
vsim -c work.tb_folded -gN_UNITS=8  -do "run 200 us; quit -f"
vsim -c work.tb_folded -gN_UNITS=16 -do "run 200 us; quit -f"

# ---- fully unrolled pipeline ------------------------------------------------
vsim -c work.tb_pipelined -do "run 200 us; quit -f"

# ---- corner cases ------------------------------------------------------------
vsim -c work.tb_edge -gN_UNITS=4 -do "run 200 us; quit -f"
