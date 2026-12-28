`timescale 1ns/1ps

module mcp3008_ctrl #(
    parameter integer SPI_HALF_PERIOD = 50,
    parameter integer CS_HIGH_CYCLES  = 30
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        scan_enable,

    output reg  [79:0] adc_data,
    output reg  [7:0]  channel_valid,
    output reg         frame_valid,
    output wire        busy,

    output wire        spi_cs_n,
    output wire        spi_sclk,
    output wire        spi_mosi,
    input  wire        spi_miso
);

    localparam [2:0] ST_IDLE       = 3'd0;
    localparam [2:0] ST_START_SPI  = 3'd1;
    localparam [2:0] ST_WAIT_SPI   = 3'd2;
    localparam [2:0] ST_STORE      = 3'd3;
    localparam [2:0] ST_CS_GAP     = 3'd4;

    reg [2:0] state;
    reg [2:0] channel;
    reg [31:0] cs_gap_count;
    reg       spi_start;
    wire [23:0] spi_rx_data;
    wire        spi_busy;
    wire        spi_done;
    wire [23:0] spi_tx_data;

    // MCP3008 command: 0x01, (0x80 | channel<<4), 0x00.
    // Start=1, SGL/DIFF=1, D2:D0=channel[2:0].
    assign spi_tx_data = {8'h01, 1'b1, channel, 4'b0000, 8'h00};

    assign busy = (state != ST_IDLE) || spi_busy;

    spi_master #(
        .HALF_PERIOD(SPI_HALF_PERIOD)
    ) u_spi_master (
        .clk     (clk),
        .rst_n   (rst_n),
        .start   (spi_start),
        .tx_data (spi_tx_data),
        .rx_data (spi_rx_data),
        .busy    (spi_busy),
        .done    (spi_done),
        .cs_n    (spi_cs_n),
        .sclk    (spi_sclk),
        .mosi    (spi_mosi),
        .miso    (spi_miso)
    );

    always @(posedge clk) begin
        if (!rst_n) begin
            state         <= ST_IDLE;
            channel       <= 3'd0;
            cs_gap_count  <= 32'd0;
            spi_start     <= 1'b0;
            adc_data      <= 80'd0;
            channel_valid <= 8'd0;
            frame_valid   <= 1'b0;
        end else begin
            spi_start   <= 1'b0;
            channel_valid <= 8'd0;
            frame_valid <= 1'b0;

            case (state)
                ST_IDLE: begin
                    if (scan_enable)
                        state <= ST_START_SPI;
                end

                ST_START_SPI: begin
                    if (!spi_busy) begin
                        spi_start <= 1'b1;
                        state     <= ST_WAIT_SPI;
                    end
                end

                ST_WAIT_SPI: begin
                    if (spi_done)
                        state <= ST_STORE;
                end

                ST_STORE: begin
                    // RX bits [9:0] contain ADC result: two MSBs then eight LSBs.
                    adc_data[channel*10 +: 10] <=
                        {spi_rx_data[9:8], spi_rx_data[7:0]};
                    channel_valid[channel] <= 1'b1;

                    if (channel == 3'd7) begin
                        frame_valid <= 1'b1;
                        channel     <= 3'd0;
                    end else begin
                        channel <= channel + 1'b1;
                    end

                    cs_gap_count <= 32'd0;
                    state <= ST_CS_GAP;
                end

                ST_CS_GAP: begin
                    // MCP3008 specifies tCSH >= 270 ns.
                    // 30 cycles at 100 MHz gives 300 ns minimum CS-high gap.
                    if (cs_gap_count >= CS_HIGH_CYCLES - 1) begin
                        cs_gap_count <= 32'd0;
                        if (scan_enable)
                            state <= ST_START_SPI;
                        else
                            state <= ST_IDLE;
                    end else begin
                        cs_gap_count <= cs_gap_count + 1'b1;
                    end
                end

                default: state <= ST_IDLE;
            endcase
        end
    end

endmodule
