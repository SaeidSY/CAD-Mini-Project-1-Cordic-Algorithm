#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# run_ghdl.sh - analyse, elaborate and run every CORDIC configuration with GHDL
#
# Each run writes one CSV into sim/results/ and prints its summary line.
# Set GHDL=/path/to/ghdl if it is not on PATH.
# -----------------------------------------------------------------------------
set -e

GHDL=${GHDL:-ghdl}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT/sim"

echo "== analysing =="
rm -rf work && mkdir -p work
"$GHDL" -a --std=08 --workdir=work \
    ../src/cordic_pkg.vhd \
    ../src/cordic_step.vhd \
    ../src/cordic_folded.vhd \
    ../src/cordic_pipelined.vhd

"$GHDL" -a --std=08 --workdir=work \
    ../tb/tb_folded.vhd \
    ../tb/tb_pipelined.vhd \
    ../tb/tb_edge.vhd

echo "== elaborating =="
"$GHDL" -e --std=08 --workdir=work tb_folded
"$GHDL" -e --std=08 --workdir=work tb_pipelined
"$GHDL" -e --std=08 --workdir=work tb_edge

mkdir -p results

echo "== folded (iterative / hybrid) =="
for k in 1 2 4 8 16; do
    "$GHDL" -r --std=08 --workdir=work tb_folded -gN_UNITS=$k --stop-time=200us \
        | tr -d '\r' > results/folded_k$k.csv
    grep '^SUMMARY' results/folded_k$k.csv
done

echo "== fully unrolled pipeline =="
"$GHDL" -r --std=08 --workdir=work tb_pipelined --stop-time=200us \
    | tr -d '\r' > results/pipelined.csv
grep '^SUMMARY' results/pipelined.csv

echo "== demo: same core without the 180 degree pre-rotation =="
"$GHDL" -r --std=08 --workdir=work tb_folded -gN_UNITS=4 -gFULL_CIRCLE=false \
    --stop-time=200us | tr -d '\r' > results/folded_k4_no_prerot.csv || true
grep '^SUMMARY' results/folded_k4_no_prerot.csv

echo "== corner cases =="
"$GHDL" -r --std=08 --workdir=work tb_edge -gN_UNITS=4 2>/dev/null \
    | tr -d '\r' | grep -vE "metavalue|NUMERIC_STD" > results/edge_cases.txt
cat results/edge_cases.txt

echo
echo "CSV files written to $ROOT/sim/results/"
