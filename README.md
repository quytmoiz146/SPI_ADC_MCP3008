# SPI ADC MCP3008 (Arty A7-35T)

Thiết kế FPGA bằng Verilog/SystemVerilog giao tiếp bộ chuyển đổi tương tự sang số **Microchip MCP3008** (8 kênh, 10-bit) qua chuẩn **SPI Mode 0** trên bo mạch **Digilent Arty A7-35T** (`xc7a35ticsg324-1L`) sử dụng **Xilinx Vivado 2025.2**.

## Tài liệu & Báo cáo

- 📄 [Báo cáo TTCS2: Thiết kế và triển khai bộ điều khiển SPI Master đọc ADC MCP3008 trên FPGA Arty A7-35T (PDF)](docs/B%C3%A1o_c%C3%A1o_TTCS2_SPI_ADC_MCP3008.pdf)

## Kiến trúc hệ thống

Mã nguồn RTL nằm tại `SPI_ADC_MCP3008.srcs/sources_1/imports/rtl/`:

- **`arty_a7_top.v`**: Module top-level cho bo mạch Arty A7-35T (xung clock hệ thống `100 MHz`).
  - Mạch reset kích hoạt mức thấp bất đồng bộ và nhả đồng bộ 2 tầng Flip-Flop trên `sw[0]`.
  - Bộ đồng bộ ngõ vào và lọc chống dội `5 ms` (`FILTER_CYCLES = 500000` tại `100 MHz`) cho công tắc chọn kênh `sw[3:1]` và nút nhấn bật/tắt quét `btn0`.
  - Tích hợp `mcp3008_top` cùng lõi debug `ila_adc` (trong `` `ifdef SYNTHESIS ``) để quan sát tín hiệu SPI và giá trị ADC trực tiếp qua Vivado Hardware Manager.
- **`mcp3008_top.v`**: Module bọc cho phép cấu hình tham số (`SPI_HALF_PERIOD = 50`, `CS_HIGH_CYCLES = 30`).
- **`mcp3008_ctrl.v`**: Máy trạng thái hữu hạn (FSM) 5 trạng thái (`ST_IDLE`, `ST_START_SPI`, `ST_WAIT_SPI`, `ST_STORE`, `ST_CS_GAP`) quét tuần tự 8 kênh single-ended `CH0`–`CH7` (`{8'h01, 1'b1, channel, 4'b0000, 8'h00}`), lưu kết quả 10-bit vào `adc_data[79:0]`, tạo xung `channel_valid` / `frame_valid`, và đảm bảo thời gian nghỉ `CS_n` mức cao tối thiểu `300 ns` (`tCSH >= 270 ns`).
- **`spi_master.v`**: Khối SPI Master 24-bit hoạt động ở Mode 0 (`CPOL = 0`, `CPHA = 0`) với tần số `SCLK = 1 MHz` (`HALF_PERIOD = 50` tại `100 MHz`).

## Sơ đồ chân trên Arty A7-35T

Định nghĩa tại `SPI_ADC_MCP3008.srcs/constrs_1/imports/constraints/mcp3008_arty_a7.xdc`:

| Tín hiệu | Chân FPGA | Tài nguyên trên board | Mô tả |
| :--- | :---: | :--- | :--- |
| `clk` | `E3` | System Clock | Xung clock hệ thống `100 MHz` |
| `adc_cs_n` | `G13` | PMOD `JA1` | Chọn chip MCP3008 (tích cực mức thấp) |
| `adc_sclk` | `B11` | PMOD `JA2` | Xung clock SPI (`1 MHz`) |
| `adc_mosi` | `A11` | PMOD `JA3` | Dữ liệu Master gửi ra (`MOSI` -> `DIN` MCP3008) |
| `adc_miso` | `D12` | PMOD `JA4` | Dữ liệu Master nhận về (`MISO` <- `DOUT` MCP3008) |
| `sw[0]` | `A8` | Switch 0 | Reset tích cực mức thấp (`0` = reset, `1` = chạy) |
| `sw[3:1]` | `A10, C10, C11` | Switches 3..1 | Chọn kênh (`0`–`7`) đưa vào probe `selected_adc` trên ILA |
| `btn0` | `D9` | Button 0 | Nhấn và nhả để bật/tắt chế độ quét liên tục |

## Mô phỏng (Simulation)

Nằm tại `SPI_ADC_MCP3008.srcs/sim_1/imports/sim/` và file cấu hình sóng ở thư mục gốc:

- **`tb_arty_a7.sv`** (testbench chính đang kích hoạt): Kiểm tra bộ lọc chống dội, thao tác bật/tắt `btn0`, cơ chế khóa nút giữ khi reset, tính độc lập khi đổi kênh `sw[3:1]`, chuẩn thời gian SPI Mode 0, khoảng nghỉ `CS_n` và 16 chu kỳ chuyển đổi liên tiếp trên `CH0`–`CH7`.
- **`tb_original.v`**: Testbench kiểm thử riêng cho `mcp3008_top` (mặc định tắt trong `sim_1`).
- **`tb_arty_a7_behav.wcfg`**: File cấu hình hiển thị dạng sóng trên Vivado XSim.

## Hướng dẫn chạy trên Vivado

1. Mở file `SPI_ADC_MCP3008.xpr` bằng **Vivado 2025.2**.
2. Chạy **Run Behavioral Simulation** (`tb_arty_a7`) để kiểm tra hoạt động của RTL.
3. Chạy **Synthesis**, **Implementation** và **Generate Bitstream** (Vivado sẽ tự tạo lại output của IP từ `ila_adc.xci`).
4. Kết nối module **MCP3008** vào cổng **PMOD JA** (nguồn `3.3V`), nạp bitstream xuống **Arty A7-35T** và theo dõi tín hiệu trên các probe của `ila_adc` trong **Vivado Hardware Manager**.
