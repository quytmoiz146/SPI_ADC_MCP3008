`timescale 1ns/1ps

module mcp3008_top #(
    parameter integer SPI_HALF_PERIOD = 50,
    parameter integer CS_HIGH_CYCLES  = 30
)(
    input  wire        clk,          // Arty A7 100 MHz clock, pin E3
    input  wire        rst_n,        // Active-low reset
    input  wire        scan_enable,  // Tie high for continuous CH0..CH7 scan

    output wire        adc_cs_n,
    output wire        adc_sclk,
    output wire        adc_mosi,
    input  wire        adc_miso,

    output wire [79:0] adc_data,
    output wire [7:0]  channel_valid,
    output wire        frame_valid,
    output wire        busy
);

    mcp3008_ctrl #(
        .SPI_HALF_PERIOD(SPI_HALF_PERIOD),
        .CS_HIGH_CYCLES (CS_HIGH_CYCLES)
    ) u_mcp3008_ctrl (
        .clk           (clk),
        .rst_n         (rst_n),
        .scan_enable   (scan_enable),
        .adc_data      (adc_data),
        .channel_valid (channel_valid),
        .frame_valid   (frame_valid),
        .busy          (busy),
        .spi_cs_n      (adc_cs_n),
        .spi_sclk      (adc_sclk),
        .spi_mosi      (adc_mosi),
        .spi_miso      (adc_miso)
    );

endmodule
