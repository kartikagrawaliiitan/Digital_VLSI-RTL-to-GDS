
# UART Receiver (FSM-Based, 8N1)

A synchronous Finite State Machine (FSM) UART receiver written in Verilog[cite: 4]. It captures asynchronous serial data (`serial_in`), synchronizes it with a 2-FF synchronizer, samples each bit at the center of the bit window, and reconstructs it into an 8-bit parallel byte (`data_out`)[cite: 4, 5].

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

## Timing & Baud Rate Parameters

* **Frame Format (8N1):** 1 Start bit (`0`) + 8 Data bits (LSB first) + 1 Stop bit (`1`)
* **System Clock (`clk`):** 25 MHz (Period = 40 ns)
* **Baud Rate:** 115200 bps
* **Bit Period:** 1 / 115200 ≈ 8.68 µs
* **Clocks Per Bit (`CLKS_PER_BIT`):** 25,000,000 / 115,200 ≈ **217 clock cycles**[cite: 4, 7, 8, 12]

---

## FSM State Machine

| State | Encoding | Description | Next State Condition |
| :--- | :---: | :--- | :--- |
| **IDLE** | `2'd0` | Waits for `rx_sync` to go low (falling edge of start bit) | `rx_sync == 0` → **START** |
| **START** | `2'd1` | Waits **half a bit period** (`CLKS_PER_BIT/2`) to sample the center and validate the start bit | `rx_sync == 0` → **RECV**<br>`rx_sync == 1` → **IDLE** (false glitch) |
| **RECV** | `2'd2` | Waits full `CLKS_PER_BIT` intervals, sampling 8 data bits (LSB first) into `data_buf` | `bit_index == 7` → **STOP** |
| **STOP** | `2'd3` | Waits one bit period for the stop bit, loads `data_out <= data_buf`, pulses `data_ready <= 1` for 1 cycle | Always → **IDLE**[cite: 4, 5, 7, 9, 11, 12, 13] |

---

## Files
* [`uart_receiver.v`](./uart_receiver.v) — RTL design module
* [`uart_receiver_tb.v`](./uart_receiver_tb.v) — Testbench (sends `0x3C` and `0x2F`)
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

    // 2-stage synchronizer to prevent metastability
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
```[cite: 9, 10, 11, 12, 13]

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

    // Task to transmit one 8N1 UART frame (LSB first)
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
```[cite: 14, 15, 16, 17, 18]

---

## How to Run (Verilator)

```bash
verilator --binary -j 0 -Wall uart_receiver.v uart_receiver_tb.v --top uart_receiver_tb --timing --CFLAGS "-std=c++20" --trace
./obj_dir/Vuart_receiver_tb
```

---

## Simulation Output

Testbench sends `0x3C` (`00111100`) and `0x2F` (`00101111`)[cite: 19]:

```text
RX [1] @ 83220000 ns = 3c
RX [2] @ 178700000 ns = 2f
Final data_out = 2f
PASS: Two bytes received successfully
```[cite: 19]

---

## Waveform

![UART Receiver Simulation Waveform](./waveform.png)

### View Waveform Locally
```bash
gtkwave uart_receiver_tb.vcd
```

---

## Quick Interview Revision Notes

1. **Why do we need a 2-FF synchronizer (`rx_meta`, `rx_sync`)?**
   `serial_in` is asynchronous to the receiver's 25 MHz `clk`. Passing it through two flip-flops greatly reduces the chance of **metastability** propagating into the FSM.
2. **Why wait half a bit period (`CLKS_PER_BIT/2`) in the `START` state?**
   To sample at the **center** of the start bit. This filters out short noise glitches and guarantees that every subsequent data bit (counted every full `CLKS_PER_BIT` from there) is also sampled right in the middle of its bit window.
3. **Which bit does UART transmit first?**
   **LSB first** (Least Significant Bit, `data_buf[0]` up to `data_buf[7]`).
4. **How is `data_ready` handled?**
   It is asserted high for **one clock cycle** inside `STOP` when `data_buf` is transferred to `data_out`, and cleared back to `0` on the very next clock edge.
