`timescale 1ns/1ps
// SPI Master: 24-bit transfer, Mode 0 (CPOL=0, CPHA=0).
// HALF_PERIOD = 50 with clk=100 MHz gives SCLK=1 MHz.
module spi_master #(
    parameter integer HALF_PERIOD = 50
)(
    input  wire        clk,
    input  wire        rst_n,

    input  wire        start,
    input  wire [23:0] tx_data,
    output reg  [23:0] rx_data,
    output reg         busy,
    output reg         done,

    output reg         cs_n,
    output reg         sclk,
    output reg         mosi,
    input  wire        miso
);

    reg [23:0] tx_shift;
    reg [23:0] rx_shift;
    reg [5:0]  bit_count;   // 0..24 rising edges counted
    reg [31:0] div_count;

    always @(posedge clk) begin
        if (!rst_n) begin
            tx_shift  <= 24'd0;
            rx_shift  <= 24'd0;
            rx_data   <= 24'd0;
            bit_count <= 6'd0;
            div_count <= 32'd0;
            busy      <= 1'b0;
            done      <= 1'b0;
            cs_n      <= 1'b1;
            sclk      <= 1'b0;
            mosi      <= 1'b0;
        end else begin
            done <= 1'b0;

            if (!busy) begin
                if (start) begin
                    tx_shift  <= tx_data;
                    rx_shift  <= 24'd0;
                    bit_count <= 6'd0;
                    div_count <= 32'd0;
                    busy      <= 1'b1;
                    cs_n      <= 1'b0;
                    sclk      <= 1'b0;
                    mosi      <= tx_data[23]; // MSB first
                end
            end else begin
                if (div_count == HALF_PERIOD - 1) begin
                    div_count <= 32'd0;

                    if (sclk == 1'b0) begin
                        // Rising edge: MCP3008 data is sampled here.
                        sclk      <= 1'b1;
                        rx_shift  <= {rx_shift[22:0], miso};
                        bit_count <= bit_count + 1'b1;
                    end else begin
                        // Falling edge: prepare next MOSI bit.
                        sclk <= 1'b0;

                        if (bit_count == 6'd24) begin
                            // Complete the final clock pulse before releasing CS.
                            rx_data <= rx_shift;
                            busy    <= 1'b0;
                            done    <= 1'b1;
                            cs_n    <= 1'b1;
                            mosi    <= 1'b0;
                        end else begin
                            tx_shift <= {tx_shift[22:0], 1'b0};
                            mosi     <= tx_shift[22];
                        end
                    end
                end else begin
                    div_count <= div_count + 1'b1;
                end
            end
        end
    end

endmodule
