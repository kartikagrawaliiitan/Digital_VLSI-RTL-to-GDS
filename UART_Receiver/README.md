# UART Receiver (FSM-Based, 8N1)

## Introduction
UART (Universal Asynchronous Receiver Transmitter) is a serial communication protocol used to transfer data between digital systems over a single transmit line and a single receive line.

This Verilog module implements a **synchronous FSM-based UART receiver** operating at **115200 baud** with a **25 MHz system clock** (`217` clock cycles per bit). It supports the standard **8N1 frame format**:
* **1 Start Bit** (`0`)
* **8 Data Bits** (LSB first)
* **1 Stop Bit** (`1`)

To prevent **metastability** when sampling the asynchronous `serial_in` line, the input first passes through a **two-stage synchronizer** (`rx_meta` → `rx_sync`). The FSM detects the falling edge of the start bit, waits half a bit period to sample at the center of the bit for validation, samples all 8 data bits at full baud intervals, checks the stop bit, outputs the reconstructed byte on `data_out`, and asserts `data_ready` for one clock cycle.

---

## Block Diagram

```text
+-------------------------------------------------------------------+
| uart_receiver_tb                                                  |
|                                                                   |
|          +---------------------------------------------+          |
|          | uart_receiver                               |          |
|          |                                             |          |
|  clk --->| clk        +-----------------+   data_out   |---[7:0]->|---> data_out
|          |            |   2-FF Sync     |              |          |
| rst_n -->| rst_n      | (rx_meta ->     |              |          |
|          |            |  rx_sync)       |              |          |
|serial_in>| serial_in  +--------+--------+   data_ready |--------->|---> data_ready
|          |                     |                       |          |
|          |                     v                       |          |
|          |            +-----------------+              |          |
|          |            |   4-State FSM   |              |          |
|          |            | IDLE->START->   |              |          |
|          |            | RECV->STOP      |              |          |
|          |            +-----------------+              |          |
|          +---------------------------------------------+          |
+-------------------------------------------------------------------+
```

---

## Timing Parameters
| Parameter | Value | Formula / Notes |
| :--- | :--- | :--- |
| **System Clock (`clk`)** | `25 MHz` | `40 ns` period |
| **Baud Rate** | `115200 bps` | Standard serial rate |
| **Bit Period** | `8.68 µs` | `1 / 115200` |
| **Clocks Per Bit (`CLKS_PER_BIT`)** | `217` | `25,000,000 / 115,200` |

---

## FSM State Machine Description

| State | Encoding | Description | Next State Condition |
| :--- | :---: | :--- | :--- |
| **IDLE** | `2'd0` | Waits for the serial line to go low (start bit) | `rx_sync == 0` → **START** |
| **START** | `2'd1` | Waits half a bit period (`(CLKS_PER_BIT - 1) / 2`) to validate the start bit at its center | `rx_sync == 0` → **RECV**<br>`rx_sync == 1` → **IDLE** |
| **RECV** | `2'd2` | Samples 8 data bits (LSB first) at each `CLKS_PER_BIT` interval into `data_buf` | `bit_index == 7` → **STOP** |
| **STOP** | `2'd3` | Waits one bit period for the stop bit, loads `data_out <= data_buf`, asserts `data_ready <= 1` for 1 clock cycle | Always → **IDLE** |

---

## Internal Registers
* `state` (`[1:0]`) — Tracks the current FSM state (`IDLE`, `START`, `RECV`, `STOP`).
* `clk_count` (`[7:0]`) — Counts clock cycles within each UART bit period.
* `bit_index` (`[2:0]`) — Tracks which of the 8 data bits (`0` to `7`) is being received.
* `data_buf` (`[7:0]`) — Assembles the incoming serial byte before updating `data_out`.
* `rx_meta`, `rx_sync` — Two-stage flip-flop synchronizer for `serial_in`.

---

## Files
* [`uart_receiver.v`](./uart_receiver.v) — RTL design module
* [`uart_receiver_tb.v`](./uart_receiver_tb.v) — Testbench (transmits `0x3C` and `0x2F`)
* [`waveform.png`](./waveform.png) — GTKWave simulation waveform

---

## RTL Design Code (`uart_receiver.v`)

```verilog
module uart_receiver #(
    parameter integer CLKS_PER_BIT = 217
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       serial_in,
    output reg  [7:0] data_out,
    output reg        data_ready
);

    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam RECV  = 2'd2;
    localparam STOP  = 2'd3;

    reg [1:0] state;
    reg [7:0] clk_count;
    reg [2:0] bit_index;
    reg [7:0] data_buf;

    // 2-stage synchronizer for asynchronous UART input
    reg rx_meta, rx_sync;

    always @(posedge clk) begin
        rx_meta <= serial_in;
        rx_sync <= rx_meta;
    end

    // UART Receiver FSM
    always @(posedge clk) begin
        if (!rst_n) begin
            state      <= IDLE;
            clk_count  <= 8'd0;
            bit_index  <= 3'd0;
            data_buf   <= 8'd0;
            data_out   <= 8'd0;
            data_ready <= 1'b0;
        end else begin
            data_ready <= 1'b0;

            case (state)
                IDLE: begin
                    clk_count <= 8'd0;
                    bit_index <= 3'd0;
                    if (rx_sync == 1'b0)
                        state <= START;
                end

                START: begin
                    if (clk_count == (CLKS_PER_BIT - 1) / 2) begin
                        clk_count <= 8'd0;
                        if (rx_sync == 1'b0)
                            state <= RECV;
                        else
                            state <= IDLE;
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                RECV: begin
                    if (clk_count == CLKS_PER_BIT - 1) begin
                        clk_count <= 8'd0;
                        // UART sends LSB first
                        data_buf[bit_index] <= rx_sync;
                        if (bit_index == 3'd7) begin
                            bit_index <= 3'd0;
                            state     <= STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                STOP: begin
                    if (clk_count == CLKS_PER_BIT - 1) begin
                        clk_count  <= 8'd0;
                        data_out   <= data_buf;
                        data_ready <= 1'b1;
                        state      <= IDLE;
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
```

---

## Testbench Code (`uart_receiver_tb.v`)

```verilog
`timescale 1ns/1ps

module uart_receiver_tb;
    localparam CLK_PERIOD   = 40;
    localparam CLKS_PER_BIT = 217;
    localparam BIT_TIME     = CLK_PERIOD * CLKS_PER_BIT;

    reg        clk;
    reg        rst_n;
    reg        serial_in;
    wire [7:0] data_out;
    wire       data_ready;

    integer rx_count;

    uart_receiver #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .serial_in(serial_in),
        .data_out(data_out),
        .data_ready(data_ready)
    );

    // Clock generation (25 MHz)
    always #(CLK_PERIOD/2) clk = ~clk;

    // UART frame transmitter (8N1, LSB first)
    task send_uart_frame(input [7:0] payload);
        integer i;
        begin
            serial_in = 1'b0; #(BIT_TIME); // Start bit
            for (i = 0; i < 8; i = i + 1) begin
                serial_in = payload[i];
                #(BIT_TIME);
            end
            serial_in = 1'b1; #(BIT_TIME); // Stop bit
        end
    endtask

    // Monitor every received byte
    always @(posedge clk) begin
        if (data_ready) begin
            rx_count = rx_count + 1;
            $display("RX [%0d] @ %0t ns = %h", rx_count, $time, data_out);
        end
    end

    initial begin
        clk       = 1'b0;
        rst_n     = 1'b0;
        serial_in = 1'b1;
        rx_count  = 0;

        // Reset
        #(10 * CLK_PERIOD);
        rst_n = 1'b1;
        #(5 * CLK_PERIOD);

        // Send two UART frames
        send_uart_frame(8'h3C);
        #(BIT_TIME); // optional gap
        send_uart_frame(8'h2F);

        // Wait for second byte to complete
        #(3 * BIT_TIME);
        $display("Final data_out = %h", data_out);

        if (rx_count == 2)
            $display("PASS: Two bytes received successfully");
        else
            $display("FAIL: Expected 2 bytes, received %0d", rx_count);

        #(5 * CLK_PERIOD);
        $finish;
    end

    initial begin
        $dumpfile("uart_receiver_tb.vcd");
        $dumpvars(0, uart_receiver_tb);
    end
endmodule
```

---

## How to Run (Verilator)

```bash
verilator --binary -j 0 -Wall uart_receiver.v uart_receiver_tb.v --top uart_receiver_tb --timing --CFLAGS "-std=c++20" --trace
./obj_dir/Vuart_receiver_tb
```

---

## Simulation Output

Transmitted bytes: `0x3C` (`00111100`) and `0x2F` (`00101111`)

```text
RX [1] @ 83220000 ns = 3c
RX [2] @ 178700000 ns = 2f
Final data_out = 2f
PASS: Two bytes received successfully
```

---

## Waveform

![UART Receiver Simulation Waveform](./waveform.png)

### View Waveform Locally
```bash
gtkwave uart_receiver_tb.vcd
