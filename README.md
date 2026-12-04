# مینی‌پروژه CAD — الگوریتم کوردیک

پیاده‌سازی و مقایسه‌ی سه معماری سخت‌افزاری برای الگوریتم کوردیک در VHDL.

| معماری | توضیح | فایل |
|---|---|---|
| **folded / iterative** | یک واحد محاسباتی که N بار استفاده می‌شود | `src/cordic_folded.vhd` با `N_UNITS = 1` |
| **hybrid** | k واحد موازی، N/k پاس | همان فایل با `N_UNITS = 2, 4, 8` |
| **unrolled / pipelined** | هر دور یک واحد جدا، جریان‌دار | `src/cordic_pipelined.vhd` |

هر سه از یک «پله»ی مشترک (`src/cordic_step.vhd`) و یک جدول `atan` ساخته
می‌شوند. هسته تبدیل کارتزین به قطبی (vectoring) انجام می‌دهد و با پیش‌چرخش
۱۸۰ درجه کل ۳۶۰ درجه را پوشش می‌دهد.

## اجرا

### GHDL

```bash
cd sim
./run_ghdl.sh
```

یا دستی:

```bash
cd sim
mkdir -p work
ghdl -a --std=08 --workdir=work ../src/cordic_pkg.vhd \
                                ../src/cordic_step.vhd \
                                ../src/cordic_folded.vhd \
                                ../src/cordic_pipelined.vhd
ghdl -a --std=08 --workdir=work ../tb/tb_folded.vhd ../tb/tb_pipelined.vhd
ghdl -e --std=08 --workdir=work tb_folded
ghdl -e --std=08 --workdir=work tb_pipelined

ghdl -r --std=08 --workdir=work tb_folded -gN_UNITS=1
ghdl -r --std=08 --workdir=work tb_folded -gN_UNITS=4
ghdl -r --std=08 --workdir=work tb_folded -gN_UNITS=16
ghdl -r --std=08 --workdir=work tb_pipelined
```

شکل‌موج:

```bash
ghdl -r --std=08 --workdir=work tb_folded -gN_UNITS=1 --vcd=results/wave.vcd
```

### ModelSim / Questa

```tcl
vsim -do run_modelsim.do          # حالت خط فرمان
vsim work.tb_folded -gN_UNITS=4   # حالت گرافیکی
```

## پارامترها

| generic | معنی | پیش‌فرض |
|---|---|---|
| `SIZE` | عرض داده و زاویه | 16 |
| `ITER` | تعداد تکرار کوردیک | 16 |
| `N_UNITS` | تعداد واحد موازی در folded | 1 |
| `FULL_CIRCLE` | پیش‌چرخش ۱۸۰ درجه | true |

## خروجی‌ها

تست‌بنچ برای هر بردار یک خط CSV چاپ می‌کند و در پایان یک خط `SUMMARY` با
latency، throughput، بیشترین خطا و تعداد شکست. اگر خطا از ۱ درجه بگذرد،
شبیه‌سازی با `RESULT: FAIL` تمام می‌شود.

## نتایج

خلاصه‌ی اندازه‌گیری‌ها در `docs/results.md`، مقایسه‌ی مزایا و معایب در
`docs/comparison.md`، توضیح معماری و نقشه‌ی دفاع در `docs/architecture.md` و
تطبیق با خواسته‌های سند و TA در `docs/checklist.md` است. فایل‌های خام در
`sim/results/`.

## منابع

- سورس اولیه: <https://github.com/ericsonj/cordic_vhdl>
  (نسخه‌ی ساده‌شده‌ی بخش cordic از <https://github.com/kevinpt/vhdl-extras>، لایسنس MIT)
- R. Andraka, *A Survey of CORDIC Algorithms for FPGA Based Computers*, FPGA '98.
- P. K. Meher et al., *CORDIC Architectures: A Survey*, VLSI Design, 2010.
