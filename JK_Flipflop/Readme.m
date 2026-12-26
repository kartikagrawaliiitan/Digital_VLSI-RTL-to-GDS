# JK Flip-Flop (Async Active-High Preset)

## Overview
A JK flip-flop with an **active-high asynchronous preset**. Whenever `preset = 1`, `q` is forced to `1` immediately without waiting for `posedge clk`.

## Files
* `jk_ff.v` — JK Flip-Flop design module
* `jk_ff_tb.v` — Testbench module

## How to Run (Verilator)
```bash
verilator --binary -j 0 -Wall -Wno-SYNCASYNCNET jk_ff.v jk_ff_tb.v --top jk_ff_tb --timing --CFLAGS "-std=c++20" --trace
./obj_dir/Vjk_ff_tb
```

## Simulation Output
```text
0|preset=1 j=0 k=0 |q=0 qn=1
0|preset=1 j=0 k=0 |q=1 qn=0
7|preset=0 j=0 k=0 |q=1 qn=0
27|preset=0 j=0 k=1 |q=1 qn=0
35|preset=0 j=0 k=1 |q=0 qn=1
37|preset=0 j=1 k=0 |q=0 qn=1
45|preset=0 j=1 k=0 |q=1 qn=0
47|preset=0 j=1 k=1 |q=1 qn=0
55|preset=0 j=1 k=1 |q=0 qn=1
60|preset=1 j=1 k=1 |q=0 qn=1
60|preset=1 j=1 k=1 |q=1 qn=0
64|preset=0 j=1 k=1 |q=1 qn=0
65|preset=0 j=1 k=1 |q=0 qn=1
75|preset=0 j=1 k=1 |q=1 qn=0
```




