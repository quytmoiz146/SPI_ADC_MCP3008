# SPI ADC MCP3008 (Arty A7-35T)

FPGA design in Verilog/SystemVerilog for interfacing a **Microchip MCP3008** (8-channel, 10-bit ADC) over **SPI Mode 0** on a **Digilent Arty A7-35T** (`xc7a35ticsg324-1L`) using **Xilinx Vivado 2025.2**.

## Architecture

- **`arty_a7_top.v`**: Board-level top module (`100 MHz` system clock).
  - Asynchronous reset assertion / 2-FF synchronous release on `sw[0]` (active-low).
  - `5 ms` (`FILTER_CYCLES = 500000` at `100 MHz`) input synchronizer and debounce filter for channel select `sw[3:1]` and scan toggle button `btn0`.
  - Instantiates `mcp3008_top` and `ila_adc` (under `` `ifdef SYNTHESIS ``) to inspect ADC channels and SPI signals via Vivado Hardware Manager.
- **`mcp3008_top.v`**: Parameterizable wrapper (`SPI_HALF_PERIOD = 50`, `CS_HIGH_CYCLES = 30`) exposing the core controller ports.
- **`mcp3008_ctrl.v`**: 5-state FSM (`ST_IDLE`, `ST_START_SPI`, `ST_WAIT_SPI`, `ST_STORE`, `ST_CS_GAP`) that sequentially scans single-ended channels `CH0`–`CH7` (`{8'h01, 1'b1, channel, 4'b0000, 8'h00}`), stores each 10-bit sample into `adc_data[79:0]`, pulses `channel_valid` / `frame_valid`, and enforces a `300 ns` CS-high gap (`tCSH >= 270 ns`).
- **`spi_master.v`**: 24-bit SPI Mode 0 (`CPOL = 0`, `CPHA = 0`) master running at `1 MHz` SCLK (`HALF_PERIOD = 50` at `100 MHz`).

## Pin Mapping (Arty A7-35T)

Defined in `SPI_ADC_MCP3008.srcs/constrs_1/imports/constraints/mcp3008_arty_a7.xdc`:

| Signal | Pin | Board Resource | Description |
| :--- | :---: | :--- | :--- |
| `clk` | `E3` | System Clock | 100 MHz clock |
| `adc_cs_n` | `G13` | PMOD `JA1` | MCP3008 Chip Select (active-low) |
| `adc_sclk` | `B11` | PMOD `JA2` | SPI Clock (1 MHz) |
| `adc_mosi` | `A11` | PMOD `JA3` | SPI MOSI -> MCP3008 `DIN` |
| `adc_miso` | `D12` | PMOD `JA4` | SPI MISO <- MCP3008 `DOUT` |
| `sw[0]` | `A8` | Switch 0 | Active-low reset (`0` = reset, `1` = run) |
| `sw[3:1]` | `A10, C10, C11` | Switches 3..1 | Channel index (`0`–`7`) for `selected_adc` ILA probe |
| `btn0` | `D9` | Button 0 | Toggle continuous scan enable on press-and-release |

## Simulation

- **`tb_arty_a7.sv`** (active simulation top): Verifies debounce filtering, `btn0` scan toggle/pause, reset lockout when `btn0` is held, `sw[3:1]` channel selection independence, SPI Mode 0 timing, CS gap timing, and 16 consecutive conversions across `CH0`–`CH7`.
- **`tb_original.v`**: Standalone unit testbench for `mcp3008_top` (disabled by default in `sim_1`).
- **`tb_arty_a7_behav.wcfg`**: XSim waveform configuration.

## Getting Started in Vivado

1. Open `SPI_ADC_MCP3008.xpr` in **Vivado 2025.2**.
2. Run **Behavioral Simulation** (`tb_arty_a7`) to verify the RTL.
3. Run **Synthesis**, **Implementation**, and **Generate Bitstream** (Vivado will regenerate IP outputs from `ila_adc.xci`).
4. Connect the MCP3008 to **PMOD JA**, program the Arty A7-35T, and monitor `ila_adc` probes in Vivado Hardware Manager.
