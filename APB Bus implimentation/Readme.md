# A Simple APB Bus Interface for a timer

## Introduction
The Advanced Peripheral Bus(APB) is a part of ARM's AMBA protocol family and is widely used for simple, low-power peripherals such as timers, UARTs, GPIO and watchdogs. It is designed for low-bandwidth communication and provides a straightforward register-based interface between a processor and peripheral logic. In this project, the APB protocol is used to build a simple timer peripheral that can be programmed, started, and monitored through memory-mapped registers.

## Objective
The timer is controlled through APB-accessible registers that allow software to load a countdown value, start or stop the timer, and read its completion status. Through this design, candidates will learn how APB handshaking works, how peripheral registers are mapped into memory space, and how bus transaction interact with internal timer logic during simulation.

Every APB transaction occurs in two phases:
* **Setup Phase:** `PSEL = 1`, `PENABLE = 0` — Address (`PADDR`), direction (`PWRITE`), and write data (`PWDATA`) become valid.
* **Access Phase:** `PSEL = 1`, `PENABLE = 1` — The actual read or write transfer takes place.

---

## Block Diagram

```text
+-------------------------------------------------------+
|                   apb_timer_tb                        |
|                                                       |
|  PCLK ------->| PCLK                    |             |
|  PRESETn ---->| PRESETn                 |             |
|  PSEL ------->| PSEL       apb_timer    |--> PRDATA   |
|  PENABLE ---->| PENABLE  (DUT, WIDTH=8) |    [31:0]   |
|  PWRITE ----->| PWRITE                  |             |
|  PADDR[7:0] ->| PADDR                   |--> timer_   |
|  PWDATA[31:0]>| PWDATA                  |    done     |
+-------------------------------------------------------+
```

---

## Register Map
| Address | Register Name | Access | Description |
| :---: | :--- | :---: | :--- |
| `0x00` | **Load Register (`load_val`)** | R/W | Programs the 8-bit countdown value |
| `0x04` | **Control Register (`running`)** | R/W | `bit[0] = 1` starts the timer, `0` stops it |
| `0x08` | **Status Register (`timer_done`)** | RO | `bit[0] = 1` when countdown reaches `0` |

---

## APB Signal Summary
| Signal | Width | Direction | Purpose |
| :--- | :---: | :---: | :--- |
| `PCLK` | 1 | Input | APB clock driving all bus activity |
| `PRESETn` | 1 | Input | Active-low reset |
| `PSEL` | 1 | Input | Selects the peripheral |
| `PENABLE` | 1 | Input | Indicates the Access phase |
| `PWRITE` | 1 | Input | Transfer direction (`1` = Write, `0` = Read) |
| `PADDR` | 8 | Input | Register address |
| `PWDATA` | 32 | Input | Write data from master to peripheral |
| `PRDATA` | 32 | Output | Read data from peripheral to master |
| `timer_done` | 1 | Output | Asserted high when counter reaches `0` |

---

## Files
* [`apb_timer.v`](./apb_timer.v) — RTL design module
* [`apb_timer_tb.v`](./apb_timer_tb.v) — Testbench (writes `load_val = 5`, starts timer, reads status `0x08`)
* [`waveform.png`](./waveform.png) — GTKWave simulation waveform

---

## How to Run (Verilator)

```bash
verilator --binary -j 0 -Wall apb_timer.v apb_timer_tb.v --top apb_timer_tb --timing --CFLAGS "-std=c++20" --trace
./obj_dir/Vapb_timer_tb
gtkwave apb_timer.vcd
```

---

## Waveform

![APB Timer Simulation Waveform](./waveform.png)
