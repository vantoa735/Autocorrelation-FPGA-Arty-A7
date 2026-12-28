`timescale 1ns/1ps
module tb_autocorr_top;
    localparam integer BIT_CLKS = 16;
    reg clk = 1'b0;
    always #5 clk = ~clk;
    reg reset = 1'b1;
    reg uart_rx = 1'b1;
    wire uart_tx;
    wire [3:0] led;

    autocorr_top #(.UART_CLKS_PER_BIT(BIT_CLKS)) dut (
        .clk_100mhz(clk), .btn_reset(reset),
        .uart_rx_i(uart_rx), .uart_tx_o(uart_tx), .led(led)
    );

    task automatic send_byte(input [7:0] value);
        integer b;
        begin
            @(negedge clk);
            uart_rx = 1'b0;
            repeat (BIT_CLKS) @(negedge clk);
            for (b = 0; b < 8; b = b + 1) begin
                uart_rx = value[b];
                repeat (BIT_CLKS) @(negedge clk);
            end
            uart_rx = 1'b1;
            repeat (BIT_CLKS) @(negedge clk);
        end
    endtask

    task automatic receive_byte(output reg [7:0] value);
        integer b;
        begin
            @(negedge uart_tx);
            repeat (BIT_CLKS / 2) @(posedge clk);
            if (uart_tx !== 1'b0) $fatal(1, "Bad UART start bit");
            for (b = 0; b < 8; b = b + 1) begin
                repeat (BIT_CLKS) @(posedge clk);
                value[b] = uart_tx;
            end
            repeat (BIT_CLKS) @(posedge clk);
            if (uart_tx !== 1'b1) $fatal(1, "Bad UART stop bit");
        end
    endtask

    task automatic send_frame(input integer period, input integer offset);
        integer i;
        integer sample_value;
        real phase;
        begin
            send_byte(8'hA5);
            send_byte(8'h5A);
            for (i = 0; i < 512; i = i + 1) begin
                if (period == 0) sample_value = offset;
                else begin
                    phase = 2.0 * 3.141592653589793 * i / period;
                    sample_value = $rtoi(60.0 * $sin(phase)) + offset;
                end
                send_byte(sample_value[7:0]);
            end
        end
    endtask

    task automatic check_reply(input [7:0] expected_status,
                               input [7:0] expected_lag,
                               input [15:0] expected_hz);
        reg [7:0] b0, b1, b2, b3, b4, b5;
        begin
            receive_byte(b0);
            receive_byte(b1);
            receive_byte(b2);
            receive_byte(b3);
            receive_byte(b4);
            receive_byte(b5);
            if (b0 !== 8'h5A || b1 !== 8'hA5 ||
                b2 !== expected_status || b3 !== expected_lag ||
                {b4,b5} !== expected_hz)
                $fatal(1, "Reply mismatch: %02x %02x %02x %02x %02x %02x",
                       b0, b1, b2, b3, b4, b5);
            $display("PASS: status=%0d lag=%0d frequency=%0d Hz",
                     b2, b3, {b4,b5});
        end
    endtask

    initial begin
        #100000000;
        $fatal(1, "Simulation timeout");
    end

    initial begin
        repeat (8) @(posedge clk);
        @(negedge clk);
        reset = 1'b0;
        send_frame(16, 10);
        check_reply(0, 16, 1000);
        send_frame(64, -10);
        check_reply(0, 64, 250);
        send_frame(8, 0);
        check_reply(0, 8, 2000);
        send_frame(80, 0);
        check_reply(0, 80, 200);
        send_frame(0, 20);
        check_reply(1, 0, 0);
        $display("ALL TESTS PASSED");
        $finish;
    end
endmodule
