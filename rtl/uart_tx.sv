module uart_tx #(
    parameter integer CLKS_PER_BIT = 868
) (
    input  wire       clk,
    input  wire       reset,
    input  wire       start,
    input  wire [7:0] data,
    output reg        tx = 1'b1,
    output reg        busy = 1'b0
);
    localparam [1:0] IDLE = 0, START = 1, DATA = 2, STOP = 3;
    reg [1:0] state = IDLE;
    reg [15:0] count = 0;
    reg [2:0] bit_index = 0;
    reg [7:0] shift = 0;

    always @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            count <= 0;
            bit_index <= 0;
            tx <= 1'b1;
            busy <= 1'b0;
        end else begin
            case (state)
                IDLE: if (start) begin
                    shift <= data;
                    busy <= 1'b1;
                    tx <= 1'b0;
                    count <= CLKS_PER_BIT - 1;
                    state <= START;
                end
                START: if (count == 0) begin
                    tx <= shift[0];
                    bit_index <= 0;
                    count <= CLKS_PER_BIT - 1;
                    state <= DATA;
                end else count <= count - 1'b1;
                DATA: if (count == 0) begin
                    count <= CLKS_PER_BIT - 1;
                    if (bit_index == 7) begin
                        tx <= 1'b1;
                        state <= STOP;
                    end else begin
                        bit_index <= bit_index + 1'b1;
                        tx <= shift[bit_index + 1'b1];
                    end
                end else count <= count - 1'b1;
                STOP: if (count == 0) begin
                    busy <= 1'b0;
                    state <= IDLE;
                end else count <= count - 1'b1;
                default: state <= IDLE;
            endcase
        end
    end
endmodule
