# JK Flip-Flop (Async Active-High Preset)

## Overview
A JK flip-flop with an **active-high asynchronous preset**. When `preset = 1`, the output `q` is forced to `1` immediately without waiting for a rising clock edge (`posedge clk`). When `preset = 0`, it operates normally on `posedge clk` based on the `j` and `k` inputs.

### Truth Table
| `preset` | `clk` | `j` | `k` | `q` (Next) | Operation |
| :---: | :---: | :---: | :---: | :---: | :--- |
| `1` | X | X | X | `1` | Async Preset |
| `0` | ↑ | `0` | `0` | `q` | Hold |
| `0` | ↑ | `0` | `1` | `0` | Reset |
| `0` | ↑ | `1` | `0` | `1` | Set |
| `0` | ↑ | `1` | `1` | `~q` | Toggle |

---

## Files
* [`jk_ff.v`](./jk_ff.v) — Design module
* [`jk_ff_tb.v`](./jk_ff_tb.v) — Testbench module
* [`waveform.png`](./waveform.png) — GTKWave simulation waveform

---

## Design Code (`jk_ff.v`)
```verilog
module jk_ff (
	input preset,
	input clk,
	input j, k,
	output reg q,
	output qn
);

	assign qn = ~q;

	always @(posedge clk or posedge preset) begin
		if (preset)
			q <= 1'b1;         // Async Preset
		else begin
			case ({j, k})
				2'b00: q <= q;     // Hold
				2'b01: q <= 1'b0;  // Reset
				2'b10: q <= 1'b1;  // Set
				2'b11: q <= ~q;    // Toggle
			endcase
		end
	end
endmodule
```

---

## Testbench Code (`jk_ff_tb.v`)
```verilog
module jk_ff_tb;
	reg preset;
	reg clk;
	reg j, k;
	wire q, qn;

	jk_ff dut(.preset(preset), .clk(clk), .j(j), .k(k), .q(q), .qn(qn));

	always #5 clk = ~clk;

	initial begin
		$monitor("%0t|preset=%b j=%b k=%b |q=%b qn=%b", $time, preset, j, k, q, qn);
	end

	initial begin
		clk = 0;
		preset = 1;
		j = 0; k = 0;
		#7
		preset = 0;

		#10 j = 0; k = 0;
		#10 j = 0; k = 1;
		#10 j = 1; k = 0;
		#10 j = 1; k = 1;
		#10 j = 1; k = 1;   // Toggle again

		// Assert async preset in middle of clock cycle
		#3 preset = 1;
		#4 preset = 0;
		#20
		$finish;
	end

	initial begin
		$dumpfile("jk_ff_async.vcd");
		$dumpvars(0, jk_ff_tb);
	end
endmodule
```

---

## How to Run (Verilator)
```bash
verilator --binary -j 0 -Wall -Wno-SYNCASYNCNET jk_ff.v jk_ff_tb.v --top jk_ff_tb --timing --CFLAGS "-std=c++20" --trace
./obj_dir/Vjk_ff_tb
```
*(Note: `-Wno-SYNCASYNCNET` suppresses Verilator's false-positive warning caused by `$monitor`.)*

---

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
- jk_ff_tb.v:33: Verilog $finish
- S i m u l a t i o n   R e p o r t: Verilator 5.038 2025-07-08
- Verilator: $finish at 85ps; walltime 0.002 s; speed 39.111 ns/s
```

---

## Waveform
![JK Flip-Flop Simulation Waveform](./waveform.png)

### How to View the Waveform Locally
```bash
gtkwave jk_ff_async.vcd
```



