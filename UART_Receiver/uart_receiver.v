module uart_receiver #(
    parameter integer CLKS_PER_BIT = 217
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       serial_in,
    output reg  [7:0] data_out,
    output reg        data_ready
);

    localparam [1:0] IDLE  = 2'd0;
    localparam [1:0] START = 2'd1;
    localparam [1:0] RECV  = 2'd2;
    localparam [1:0] STOP  = 2'd3;

    // 8-bit width-matched timing thresholds (avoids WIDTHEXPAND/WIDTHTRUNC)
    localparam integer HALF_BIT_INT = (CLKS_PER_BIT - 1) / 2;
    localparam integer FULL_BIT_INT = CLKS_PER_BIT - 1;
    localparam [7:0]   HALF_BIT     = HALF_BIT_INT[7:0];
    localparam [7:0]   FULL_BIT     = FULL_BIT_INT[7:0];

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
                    if (clk_count == HALF_BIT) begin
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
                    if (clk_count == FULL_BIT) begin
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
                    if (clk_count == FULL_BIT) begin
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
