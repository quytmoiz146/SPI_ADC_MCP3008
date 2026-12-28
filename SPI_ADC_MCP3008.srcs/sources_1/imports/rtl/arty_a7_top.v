`timescale 1ns/1ps

module arty_a7_top #(
    parameter integer FILTER_CYCLES = 500000  // 5 ms at 100 MHz, >= 1
)(
    input wire clk, input wire [3:0] sw, input wire btn0,
    input wire adc_miso,
    output wire adc_cs_n, adc_sclk, adc_mosi
);
    // Asynchronous assertion in reset chain, synchronous release to core.
    (* ASYNC_REG = "TRUE" *) reg [1:0] release_ff = 0;
    always @(posedge clk or negedge sw[0])
        if (!sw[0]) release_ff <= 0;
        else release_ff <= {release_ff[0],1'b1};
    wire rst_n = release_ff[1];

    // Filter the button separately so changing channels cannot mask a press.
    (* ASYNC_REG = "TRUE" *) reg [3:0] meta = 0, synced = 0;
    always @(posedge clk) begin
        meta <= {btn0,sw[3:1]};
        synced <= meta;
    end
    reg [2:0] sel, candidate;
    reg btn_level, armed, scan_enable;
    integer sel_count, btn_count;
    always @(posedge clk) begin
        if (!rst_n) begin
            sel <= 0;
            candidate <= 0;
            sel_count <= 0;
        end else if (candidate != synced[2:0]) begin
            candidate <= synced[2:0];
            sel_count <= 0;
        end else if (sel_count < FILTER_CYCLES-1)
            sel_count <= sel_count + 1;
        else sel <= candidate;
    end

    // Require a stable release after reset. Toggle once per stable press.
    always @(posedge clk) begin
        if (!rst_n) begin
            scan_enable <= 0;
            btn_level <= 1;
            armed <= 0;
            btn_count <= 0;
        end else if (synced[3] == btn_level)
            btn_count <= 0;
        else if (btn_count < FILTER_CYCLES-1)
            btn_count <= btn_count + 1;
        else begin
            btn_count <= 0;
            btn_level <= synced[3];
            if (!synced[3]) armed <= 1;
            else if (armed) begin
                scan_enable <= ~scan_enable;
                armed <= 0;
            end
        end
    end

    wire [79:0] adc_data;
    wire [7:0] channel_valid;
    wire frame_valid, busy;
    wire [9:0] selected_adc = adc_data[sel*10 +: 10];

    mcp3008_top core (
        .clk(clk), .rst_n(rst_n), .scan_enable(scan_enable),
        .adc_cs_n(adc_cs_n), .adc_sclk(adc_sclk),
        .adc_mosi(adc_mosi), .adc_miso(adc_miso),
        .adc_data(adc_data), .channel_valid(channel_valid),
        .frame_valid(frame_valid), .busy(busy)
    );
`ifdef SYNTHESIS
    ila_adc debug_adc (
        .clk(clk), .probe0(adc_data), .probe1(channel_valid),
        .probe2(frame_valid), .probe3(busy), .probe4(sel),
        .probe5(selected_adc), .probe6(adc_cs_n), .probe7(adc_sclk),
        .probe8(adc_mosi), .probe9(adc_miso), .probe10(scan_enable)
    );
`endif
endmodule
