module autocorr_top #(
    parameter integer UART_CLKS_PER_BIT = 868
) (
    input  wire       clk_100mhz,
    input  wire       btn_reset,
    input  wire       uart_rx_i,
    output wire       uart_tx_o,
    output wire [3:0] led
);
    // Protocol: A5 5A + 512 signed 8-bit samples, then wait for reply.
    // Reply: 5A A5 status lag frequency_hi frequency_lo.
    // Samples are assumed to represent fs = 16000 samples/s; UART baud is 115200.
    localparam integer N = 512;
    localparam integer K_FIRST = 7;  // guard lag before the 2000 Hz limit
    localparam integer K_LAST = 81;  // guard lag after the 200 Hz limit
    localparam integer M = N - K_LAST; // 431 equal-length products per lag

    localparam [3:0] S_SYNC_A5 = 0, S_SYNC_5A = 1, S_CAPTURE = 2,
                     S_PREP = 3, S_ADDR = 4, S_READ = 5,
                     S_CENTER = 6, S_MULT = 7, S_ADD = 8,
                     S_LAG_DONE = 9, S_TX_LAUNCH = 10,
                     S_TX_WAIT_BUSY = 11, S_TX_WAIT_DONE = 12;
    reg [3:0] state = S_SYNC_A5;

    wire [7:0] rx_data;
    wire rx_valid;
    reg [7:0] tx_data = 0;
    reg tx_start = 0;
    wire tx_busy;
    uart_rx #(.CLKS_PER_BIT(UART_CLKS_PER_BIT)) rx_unit (
        .clk(clk_100mhz), .reset(btn_reset), .rx(uart_rx_i),
        .data(rx_data), .valid(rx_valid)
    );
    uart_tx #(.CLKS_PER_BIT(UART_CLKS_PER_BIT)) tx_unit (
        .clk(clk_100mhz), .reset(btn_reset), .start(tx_start),
        .data(tx_data), .tx(uart_tx_o), .busy(tx_busy)
    );

    (* ram_style = "block" *) reg [7:0] samples [0:N-1];
    reg [8:0] mem_addr_a = 0, mem_addr_b = 0;
    reg [7:0] mem_din = 0;
    reg mem_we = 0;
    reg [7:0] mem_q_a, mem_q_b;
    always @(posedge clk_100mhz) begin
        if (mem_we) samples[mem_addr_a] <= mem_din;
        mem_q_a <= samples[mem_addr_a];
        mem_q_b <= samples[mem_addr_b];
    end

    reg [8:0] sample_count = 0;
    reg signed [17:0] capture_sum = 0;
    reg signed [8:0] mean = 0;
    reg [7:0] lag = 0;
    reg [8:0] n = 0;
    // 431 * 255^2 = 28,025,775, which fits in a signed 26-bit sum.
    reg signed [25:0] acc = 0, r0 = 0;
    reg signed [25:0] prev2 = 0, prev1 = 0;
    reg found = 0;
    reg [7:0] best_lag = 0;
    reg [2:0] tx_index = 0;

    wire signed [8:0] a_centered = $signed({mem_q_a[7], mem_q_a}) - mean;
    wire signed [8:0] b_centered = $signed({mem_q_b[7], mem_q_b}) - mean;
    reg signed [8:0] a_pipe = 0, b_pipe = 0;
    (* use_dsp = "yes" *) reg signed [17:0] product_pipe = 0;

    function automatic [15:0] frequency_hz(input [7:0] period_samples);
        begin
            case (period_samples)
                // Cases generated from round(16000 / period_samples).
                8'd8: frequency_hz = 16'd2000;
                8'd9: frequency_hz = 16'd1778;
                8'd10: frequency_hz = 16'd1600;
                8'd11: frequency_hz = 16'd1455;
                8'd12: frequency_hz = 16'd1333;
                8'd13: frequency_hz = 16'd1231;
                8'd14: frequency_hz = 16'd1143;
                8'd15: frequency_hz = 16'd1067;
                8'd16: frequency_hz = 16'd1000;
                8'd17: frequency_hz = 16'd941;
                8'd18: frequency_hz = 16'd889;
                8'd19: frequency_hz = 16'd842;
                8'd20: frequency_hz = 16'd800;
                8'd21: frequency_hz = 16'd762;
                8'd22: frequency_hz = 16'd727;
                8'd23: frequency_hz = 16'd696;
                8'd24: frequency_hz = 16'd667;
                8'd25: frequency_hz = 16'd640;
                8'd26: frequency_hz = 16'd615;
                8'd27: frequency_hz = 16'd593;
                8'd28: frequency_hz = 16'd571;
                8'd29: frequency_hz = 16'd552;
                8'd30: frequency_hz = 16'd533;
                8'd31: frequency_hz = 16'd516;
                8'd32: frequency_hz = 16'd500;
                8'd33: frequency_hz = 16'd485;
                8'd34: frequency_hz = 16'd471;
                8'd35: frequency_hz = 16'd457;
                8'd36: frequency_hz = 16'd444;
                8'd37: frequency_hz = 16'd432;
                8'd38: frequency_hz = 16'd421;
                8'd39: frequency_hz = 16'd410;
                8'd40: frequency_hz = 16'd400;
                8'd41: frequency_hz = 16'd390;
                8'd42: frequency_hz = 16'd381;
                8'd43: frequency_hz = 16'd372;
                8'd44: frequency_hz = 16'd364;
                8'd45: frequency_hz = 16'd356;
                8'd46: frequency_hz = 16'd348;
                8'd47: frequency_hz = 16'd340;
                8'd48: frequency_hz = 16'd333;
                8'd49: frequency_hz = 16'd327;
                8'd50: frequency_hz = 16'd320;
                8'd51: frequency_hz = 16'd314;
                8'd52: frequency_hz = 16'd308;
                8'd53: frequency_hz = 16'd302;
                8'd54: frequency_hz = 16'd296;
                8'd55: frequency_hz = 16'd291;
                8'd56: frequency_hz = 16'd286;
                8'd57: frequency_hz = 16'd281;
                8'd58: frequency_hz = 16'd276;
                8'd59: frequency_hz = 16'd271;
                8'd60: frequency_hz = 16'd267;
                8'd61: frequency_hz = 16'd262;
                8'd62: frequency_hz = 16'd258;
                8'd63: frequency_hz = 16'd254;
                8'd64: frequency_hz = 16'd250;
                8'd65: frequency_hz = 16'd246;
                8'd66: frequency_hz = 16'd242;
                8'd67: frequency_hz = 16'd239;
                8'd68: frequency_hz = 16'd235;
                8'd69: frequency_hz = 16'd232;
                8'd70: frequency_hz = 16'd229;
                8'd71: frequency_hz = 16'd225;
                8'd72: frequency_hz = 16'd222;
                8'd73: frequency_hz = 16'd219;
                8'd74: frequency_hz = 16'd216;
                8'd75: frequency_hz = 16'd213;
                8'd76: frequency_hz = 16'd211;
                8'd77: frequency_hz = 16'd208;
                8'd78: frequency_hz = 16'd205;
                8'd79: frequency_hz = 16'd203;
                8'd80: frequency_hz = 16'd200;
                default: frequency_hz = 0;
            endcase
        end
    endfunction
    wire [15:0] frequency_word = frequency_hz(best_lag);

    always @(posedge clk_100mhz) begin
        mem_we <= 1'b0;
        tx_start <= 1'b0;
        if (btn_reset) begin
            state <= S_SYNC_A5;
            sample_count <= 0;
            capture_sum <= 0;
            mean <= 0;
            lag <= 0;
            n <= 0;
            acc <= 0;
            r0 <= 0;
            prev2 <= 0;
            prev1 <= 0;
            a_pipe <= 0;
            b_pipe <= 0;
            product_pipe <= 0;
            found <= 0;
            best_lag <= 0;
            tx_index <= 0;
        end else begin
            case (state)
                S_SYNC_A5: if (rx_valid && rx_data == 8'hA5) state <= S_SYNC_5A;
                S_SYNC_5A: if (rx_valid) begin
                    if (rx_data == 8'h5A) begin
                        sample_count <= 0;
                        capture_sum <= 0;
                        state <= S_CAPTURE;
                    end else if (rx_data != 8'hA5) state <= S_SYNC_A5;
                end
                S_CAPTURE: if (rx_valid) begin
                    mem_addr_a <= sample_count;
                    mem_din <= rx_data;
                    mem_we <= 1'b1;
                    capture_sum <= capture_sum + $signed(rx_data);
                    if (sample_count == N - 1) state <= S_PREP;
                    else sample_count <= sample_count + 1'b1;
                end
                S_PREP: begin
                    mean <= capture_sum >>> 9;
                    lag <= 0;
                    n <= 0;
                    acc <= 0;
                    r0 <= 0;
                    prev2 <= 0;
                    prev1 <= 0;
                    found <= 0;
                    best_lag <= 0;
                    state <= S_ADDR;
                end
                S_ADDR: begin
                    mem_addr_a <= n;
                    mem_addr_b <= n + lag;
                    state <= S_READ;
                end
                S_READ: state <= S_CENTER;
                S_CENTER: begin
                    a_pipe <= a_centered;
                    b_pipe <= b_centered;
                    state <= S_MULT;
                end
                S_MULT: begin
                    product_pipe <= a_pipe * b_pipe;
                    state <= S_ADD;
                end
                S_ADD: begin
                    acc <= acc + product_pipe;
                    if (n == M - 1) state <= S_LAG_DONE;
                    else begin
                        n <= n + 1'b1;
                        state <= S_ADDR;
                    end
                end
                S_LAG_DONE: begin
                    if (lag == 0) r0 <= acc;
                    else if (lag == K_FIRST) prev2 <= acc;
                    else if (lag == K_FIRST + 1) prev1 <= acc;
                    else begin
                        // At lag k, evaluate the local peak at k-1.
                        if (!found && prev1 >= prev2 && prev1 > acc &&
                            prev1 > 0 && prev1 >= (r0 >>> 1)) begin
                            found <= 1'b1;
                            best_lag <= lag - 1'b1;
                        end
                        prev2 <= prev1;
                        prev1 <= acc;
                    end
                    if (lag == K_LAST) begin
                        tx_index <= 0;
                        state <= S_TX_LAUNCH;
                    end else begin
                        if (lag == 0) lag <= K_FIRST;
                        else lag <= lag + 1'b1;
                        n <= 0;
                        acc <= 0;
                        state <= S_ADDR;
                    end
                end
                S_TX_LAUNCH: if (!tx_busy) begin
                    case (tx_index)
                        0: tx_data <= 8'h5A;
                        1: tx_data <= 8'hA5;
                        2: tx_data <= found ? 8'h00 : 8'h01;
                        3: tx_data <= found ? best_lag : 8'h00;
                        4: tx_data <= found ? frequency_word[15:8] : 8'h00;
                        5: tx_data <= found ? frequency_word[7:0] : 8'h00;
                        default: tx_data <= 8'h00;
                    endcase
                    tx_start <= 1'b1;
                    state <= S_TX_WAIT_BUSY;
                end
                S_TX_WAIT_BUSY: if (tx_busy) state <= S_TX_WAIT_DONE;
                S_TX_WAIT_DONE: if (!tx_busy) begin
                    if (tx_index == 5) state <= S_SYNC_A5;
                    else begin
                        tx_index <= tx_index + 1'b1;
                        state <= S_TX_LAUNCH;
                    end
                end
                default: state <= S_SYNC_A5;
            endcase
        end
    end

    assign led[0] = (state == S_CAPTURE);
    assign led[1] = (state >= S_PREP && state <= S_LAG_DONE);
    assign led[2] = found;
    assign led[3] = (state >= S_TX_LAUNCH && state <= S_TX_WAIT_DONE);
endmodule
