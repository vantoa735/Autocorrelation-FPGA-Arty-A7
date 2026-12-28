module uart_rx #(
    parameter integer CLKS_PER_BIT = 868
) (
    input  wire       clk,
    input  wire       reset,
    input  wire       rx,
    output reg [7:0]  data,
    output reg        valid
);
    localparam [1:0] IDLE = 0, START = 1, DATA = 2, STOP = 3;
    reg [1:0] state = IDLE;
    reg [15:0] count = 0;
    reg [2:0] bit_index = 0;
    reg [7:0] shift = 0;
    reg rx_meta = 1'b1, rx_sync = 1'b1;

    always @(posedge clk) begin
        rx_meta <= rx;
        rx_sync <= rx_meta;
        valid <= 1'b0;
        if (reset) begin
            state <= IDLE;
            count <= 0;
            bit_index <= 0;
            data <= 0;
        end else begin
            case (state)
                IDLE: if (!rx_sync) begin
                    count <= CLKS_PER_BIT / 2;
                    state <= START;
                end
                START: if (count == 0) begin
                    if (!rx_sync) begin
                        count <= CLKS_PER_BIT - 1;
                        bit_index <= 0;
                        state <= DATA;
                    end else state <= IDLE;
                end else count <= count - 1'b1;
                DATA: if (count == 0) begin
                    shift[bit_index] <= rx_sync;
                    count <= CLKS_PER_BIT - 1;
                    if (bit_index == 7) state <= STOP;
                    else bit_index <= bit_index + 1'b1;
                end else count <= count - 1'b1;
                STOP: if (count == 0) begin
                    if (rx_sync) begin
                        data <= shift;
                        valid <= 1'b1;
                    end
                    state <= IDLE;
                end else count <= count - 1'b1;
                default: state <= IDLE;
            endcase
        end
    end
endmodule
