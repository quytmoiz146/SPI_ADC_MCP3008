`timescale 1ns/1ps

module tb_original;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg scan_enable = 1'b0;
    wire adc_cs_n;
    wire adc_sclk;
    wire adc_mosi;
    reg  adc_miso = 1'b0;
    wire [79:0] adc_data;
    wire [7:0] channel_valid;
    wire frame_valid;
    wire busy;

    // Faster divider for simulation. Hardware default is 50 for 1 MHz SCLK.
    mcp3008_top #(
        .SPI_HALF_PERIOD(2)
    ) dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .scan_enable   (scan_enable),
        .adc_cs_n      (adc_cs_n),
        .adc_sclk      (adc_sclk),
        .adc_mosi      (adc_mosi),
        .adc_miso      (adc_miso),
        .adc_data      (adc_data),
        .channel_valid (channel_valid),
        .frame_valid   (frame_valid),
        .busy          (busy)
    );

    always #5 clk = ~clk; // 100 MHz

    reg [9:0] samples [0:7];
    reg [23:0] response_bits;
    integer transaction_index;
    integer i;

    // MCP3008 behavioural response model.
    // 14 leading zeros followed by the 10-bit conversion result.
    // Drive each MISO bit on SCLK falling edges so it is stable at rising edges.
    initial begin
        samples[0] = 10'd100;
        samples[1] = 10'd256;
        samples[2] = 10'd512;
        samples[3] = 10'd768;
        samples[4] = 10'd900;
        samples[5] = 10'd1023;
        samples[6] = 10'd1;
        samples[7] = 10'd42;
        transaction_index = 0;
    end

    always begin
        @(negedge adc_cs_n);
        response_bits = {14'd0, samples[transaction_index % 8]};
        adc_miso = response_bits[23];

        for (i = 1; i < 24; i = i + 1) begin
            @(negedge adc_sclk);
            adc_miso = response_bits[23-i];
        end

        @(posedge adc_cs_n);
        transaction_index = transaction_index + 1;
    end

    initial begin
        $display("Starting MCP3008 8-channel scan test...");
        repeat (5) @(negedge clk);
        rst_n = 1'b1;
        scan_enable = 1'b1;

        @(posedge frame_valid);
        #1;

        $display("CH0=%0d CH1=%0d CH2=%0d CH3=%0d",
                 adc_data[9:0], adc_data[19:10],
                 adc_data[29:20], adc_data[39:30]);
        $display("CH4=%0d CH5=%0d CH6=%0d CH7=%0d",
                 adc_data[49:40], adc_data[59:50],
                 adc_data[69:60], adc_data[79:70]);

        if (adc_data[9:0]    !== 10'd100  ||
            adc_data[19:10] !== 10'd256  ||
            adc_data[29:20] !== 10'd512  ||
            adc_data[39:30] !== 10'd768  ||
            adc_data[49:40] !== 10'd900  ||
            adc_data[59:50] !== 10'd1023 ||
            adc_data[69:60] !== 10'd1    ||
            adc_data[79:70] !== 10'd42) begin
            $display("TEST FAILED");
            $stop;
        end else begin
            $display("TEST PASSED: all 8 channels match expected values.");
            $finish;
        end
    end

    initial begin
        #2_000_000;
        $display("TIMEOUT: test did not complete.");
        $stop;
    end

endmodule
