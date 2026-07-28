# OpenTitan SPI Device (TPM-Lite)

Đây là dự án thiết kế lõi IP SPI Slave hỗ trợ chuẩn TPM-Lite, bao gồm các chế độ hoạt động FIFO chuẩn và Payload Buffer 64-byte, được viết bằng SystemVerilog.

## Kiến trúc Tổng thể (Block Diagram)

```mermaid
flowchart LR
    %% 1. Tín hiệu ngoại vi
    subgraph PINS ["SPI Pins"]
        direction TB
        sclk["sclk_i"]
        cs["cs_n_i"]
        mosi["mosi_i"]
        miso["miso_o"]
    end

    %% 2. Boundary CDC và Máy trạng thái Front-end
    subgraph FRONTEND ["Front-end (Boundary CDC & FSM)"]
        direction LR
        sync_sclk["2-FF sync"]
        sync_cs["2-FF sync"]
        sync_mosi["2-FF sync"]
        
        edge["Edge detect<br/>+ Shift reg<br/>(8-bit)"]
        
        fsm["Transfer FSM<br/>- IDLE<br/>- HEADER<br/>- PAYLOAD<br/>- DESELECT"]
    end

    %% 3. Backend Memory (Đã tách rõ luồng FIFO và Buffer 64B)
    subgraph BACKEND ["Backend Memory (Phân luồng)"]
        direction TB
        demux{"Write<br/>Demux"}
        
        tx_fifo[("TX FIFO<br/>8 x 8")]
        rx_fifo[("RX FIFO<br/>8 x 8")]
        payload_buf[("Payload Buffer<br/>64 x 8")]
        
        mux{"Read<br/>Mux"}
    end

    %% 4. Register File
    subgraph REG_FILE ["Register File & INTR"]
        csr["Register file<br/>+ INTR block"]
    end
    
    tlul(("TL-UL Bus"))

    %% KẾT NỐI (ROUTING)
    sclk --> sync_sclk
    cs --> sync_cs
    mosi --> sync_mosi
    
    sync_sclk --> edge
    sync_cs --> edge
    sync_mosi --> edge
    edge --> fsm
    
    fsm -->|"Ghi Data"| demux
    demux -->|"Mode = 1"| rx_fifo
    demux -->|"Mode = 0"| payload_buf
    
    rx_fifo -->|"Đọc RX_DATA"| csr
    payload_buf -.->|"Đọc ngẫu nhiên"| csr
    csr -->|"Ghi TX_DATA"| tx_fifo
    
    rx_fifo -.->|"rx_full"| csr
    payload_buf -.->|"rx_overflow (C6)"| csr
    
    tx_fifo --> mux
    payload_buf --> mux
    mux -->|"Mode = 1 / 0"| fsm
    
    fsm -->|"MISO Shift"| miso
    
    csr <--> tlul

    %% Tinh chỉnh hiển thị (Styling)
    classDef sync fill:#e1f5fe,stroke:#0288d1
    classDef mem fill:#ffebee,stroke:#c62828
    classDef fsm fill:#fff8e1,stroke:#fbc02d
    classDef pins fill:#e8f5e9,stroke:#2e7d32
    
    class sync_sclk,sync_cs,sync_mosi,edge sync
    class tx_fifo,rx_fifo,payload_buf mem
    class fsm,demux,mux fsm
    class sclk,cs,mosi,miso pins
    # SPI Device (SPI Slave IP Core)

Một IP Core thiết bị ngoại vi SPI Slave (SPI Device) hiệu năng cao, được thiết kế và mô tả bằng ngôn ngữ phần cứng (Verilog/SystemVerilog), sẵn sàng cho việc tích hợp vào các hệ thống SoC (System-on-Chip) hoặc các dòng chip ASIC/FPGA mã nguồn mở (như OpenTitan, FABulous fabric).

Mô-đun này cung cấp giao tiếp nối tiếp chuẩn SPI đồng bộ, hỗ trợ truyền nhận dữ liệu cấu hình và điều khiển giữa vi điều khiển Master (Host) và các thanh ghi chức năng bên trong thiết bị.

---

## 📌 Tính năng nổi bật

- **Chuẩn giao tiếp chuẩn hóa:** Hỗ trợ đầy đủ các đường tín hiệu tiêu chuẩn của SPI (`SCK`, `MOSI`, `MISO`, `CS_N`).
- **Cấu hình Linh hoạt (SPI Modes):** Khả năng tùy biến linh hoạt theo cấu hình CPOL (Clock Polarity) và CPHA (Clock Phase), mặc định hỗ trợ Mode 0 ($CPOL=0, CPHA=0$) và Mode 3 ($CPOL=1, CPHA=1$).
- **Giao tiếp Bus Nội bộ:** Tích hợp sẵn cơ chế bắt tay giao tiếp với logic nội bộ qua hệ thống bus điều khiển (Address, Data In, Data Out, Write Enable, Read Enable).
- **Khử nhiễu tín hiệu (Glitch Filtering):** Bộ lọc số tích hợp trên các đường tín hiệu bất đồng bộ đầu vào giúp hệ thống vận hành ổn định trong môi trường nhiễu tần số cao.
- **Tối ưu hóa tài nguyên:** Thiết kế dạng mô-đun hóa, dễ dàng tổng hợp (synthesis) trên cả thư viện ASIC chuẩn (Cell Library) lẫn kiến trúc định tuyến của FPGA mà không tốn nhiều tài nguyên cổng logic.

---

## 🏗 Kế trúc Khối (Architecture Block Diagram)

Mô-đun `spi_device` bao gồm các phân nhánh chính hoạt động đồng bộ:

1. **Khối Đồng bộ hóa (Clock Domain Crossing & Synchronizer):** Chuyển đổi các tín hiệu từ miền xung nhịp SPI (`SCK`) sang miền xung nhịp hệ thống nội bộ (`sys_clk`) một cách an toàn, tránh hiện tượng bất định trạng thái (metastability).
2. **Khối Dịch Dữ liệu (Shift Register):** Dịch nối tiếp dữ liệu từ đường `MOSI` thành luồng song song (Parallel Data) và ngược lại, chuyển dữ liệu từ thanh ghi nội bộ thành luồng nối tiếp đẩy ra `MISO`.
3. **Bộ Điều khiển Trạng thái (FSM Controller):** Máy trạng thái tinh gọn quản lý các pha của chu kỳ SPI: *Nhận Command/Address* $\rightarrow$ *Giải mã* $\rightarrow$ *Đọc/Ghi dữ liệu nội bộ (Data Phase)*.
4. **Giao diện Thanh ghi (Register Interface):** Ánh xạ không gian địa chỉ để đọc/ghi các byte cấu hình hoặc dữ liệu chức năng của SoC.

---

## 🔌 Sơ đồ Chân & Tín hiệu (Pinout Interface)

### 1. Giao tiếp SPI (Phía Master)
| Tên Tín hiệu | Hướng (Direction) | Chiều rộng (Width) | Mô tả |
| :--- | :---: | :---: | :--- |
| `sck` | Input | 1 bit | Xung nhịp đồng bộ từ SPI Master |
| `mosi` | Input | 1 bit | Dữ liệu nối tiếp vào (Master Out Slave In) |
| `miso` | Output | 1 bit | Dữ liệu nối tiếp ra (Master In Slave Out) |
| `cs_n` | Input | 1 bit | Tín hiệu chọn chip tích cực thấp (Chip Select) |

### 2. Giao tiếp Hệ thống Nội bộ (Phía Backend/SoC)
| Tên Tín hiệu | Hướng (Direction) | Chiều rộng (Width) | Mô tả |
| :--- | :---: | :---: | :--- |
| `clk_i` | Input | 1 bit | Xung nhịp hệ thống (System Clock) |
| `rst_ni` | Input | 1 bit | Tín hiệu reset hệ thống, tích cực thấp |
| `addr_o` | Output | Tùy chọn | Địa chỉ thanh ghi nội bộ cần truy cập |
| `wdata_o` | Output | 8 bits / 32 bits | Dữ liệu ghi vào hệ thống nội bộ |
| `we_o` | Output | 1 bit | Tín hiệu cho phép ghi (Write Enable) |
| `rdata_i` | Input | 8 bits / 32 bits | Dữ liệu đọc từ hệ thống nội bộ trả về SPI |
| `re_o` | Output | 1 bit | Tín hiệu yêu cầu đọc (Read Enable) |

---

## ⏱ Nguyên lý hoạt động (Protocol & Timing)

1. **Khởi đầu Chu kỳ:** Khi `cs_n` kéo xuống mức thấp (`0`), khối FSM nội bộ được kích hoạt và chuẩn bị nhận dữ liệu.
2. **Giai đoạn Nhận lệnh:** Thiết bị dịch luồng bits trên chân `MOSI` vào thanh ghi tạm theo từng cạnh sườn của `SCK` để lấy byte lệnh (`Command`) và địa chỉ (`Address`).
3. **Xử lý Dữ liệu:**
   - **Giao dịch Ghi (Write):** Dữ liệu tiếp theo từ `MOSI` được gom lại và đẩy ra bus `wdata_o` kèm theo xung kích hoạt `we_o`.
   - **Giao dịch Đọc (Read):** Thiết bị lấy dữ liệu từ bus `rdata_i` (thông qua địa chỉ cung cấp trước đó), nạp vào thanh ghi dịch và phản hồi nối tiếp qua chân `MISO` đồng bộ với cấu hình cạnh xung nhịp.
4. **Kết thúc Chu kỳ:** Khi `cs_n` trả về mức cao (`1`), toàn bộ logic giao tiếp SPI được đưa về trạng thái nghỉ (Idle), chân `MISO` chuyển sang trạng thái trở kháng cao (High-Z) để giải phóng bus.

---

## 💻 Hướng dẫn Mô phỏng & Tổng hợp (Simulation & Synthesis)

### 1. Yêu cầu Môi trường (Prerequisites)
Để làm việc với mã nguồn này, hệ thống của bạn cần cài đặt các công cụ mã nguồn mở sau:
- **Mô phỏng:** `Icarus Verilog` (iVerilog) hoặc `Verilator` kèm `GTKWave` để xem giản đồ xung.
- **Tổng hợp / RTL-to-GDSII:** `Yosys`, `OpenROAD` hoặc bộ công cụ thương mại (`Vivado`, `Quartus`).

### 2. Chạy Mô phỏng (Simulation)
Sử dụng bộ testbench có sẵn để kiểm tra chức năng (Functional Verification):
```bash
# Biên dịch file source code cùng testbench bằng iVerilog
iverilog -o spi_device_tb.vvp spi_device.v spi_device_tb.v

# Chạy mô phỏng để sinh file dạng sóng (.vcd)
vvp spi_device_tb.vvp

# Quan sát giản đồ xung bằng GTKWave
gtkwave waves.vcd
