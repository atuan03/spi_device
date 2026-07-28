# OpenTitan SPI Device (TPM-Lite IP Core)

Đây là dự án thiết kế lõi IP ngoại vi SPI Slave hiệu năng cao hỗ trợ chuẩn **TPM-Lite**, bao gồm các chế độ hoạt động bộ đệm nâng cao (FIFO chuẩn và Payload Buffer 64-byte). Mã nguồn được mô tả bằng ngôn ngữ phần cứng chuyên dụng (SystemVerilog/Verilog), sẵn sàng tích hợp vào hệ sinh thái SoC mã nguồn mở chuyên sâu (OpenTitan, FABulous FPGA fabric) hoặc các luồng chip ASIC thương mại.

Mô-đun này cung cấp giao tiếp nối tiếp chuẩn SPI đồng bộ, hỗ trợ truyền nhận dữ liệu cấu hình và điều khiển giữa vi điều khiển Master (Host) và hệ thống bus nội bộ thông qua việc ánh xạ các thanh ghi chức năng.

---

## 📌 Tính năng nổi bật

- **Chuẩn giao tiếp chuẩn hóa:** Hỗ trợ đầy đủ các đường tín hiệu tiêu chuẩn của SPI (`sclk`, `mosi`, `miso`, `cs_n`).
- **Cấu hình Linh hoạt (SPI Modes):** Khả năng tùy biến linh hoạt theo cấu hình CPOL (Clock Polarity) và CPHA (Clock Phase), mặc định hỗ trợ Mode 0 ($CPOL=0, CPHA=0$) và Mode 3 ($CPOL=1, CPHA=1$).
- **Hỗ trợ Chuẩn TPM-Lite chuyên sâu:** Phân luồng luồng dữ liệu thông minh qua 2 chế độ (Mode) cấu hình bằng phần mềm:
  - **Chế độ FIFO Mode:** Tích hợp cặp hàng đợi TX FIFO (8x8) và RX FIFO (8x8) cho luồng dữ liệu tuần tự.
  - **Chế độ Payload Buffer Mode:** Sử dụng không gian bộ đệm phẳng tĩnh 64-byte (`64 x 8`), cho phép Master truy cập ghi/đọc ngẫu nhiên bằng địa chỉ chỉ định trong gói tin Header.
- **Khử nhiễu & Đồng bộ hóa miền xung nhịp (Boundary CDC & Glitch Filtering):** Sử dụng các bộ đồng bộ hóa nhiều tầng (2-FF Sync) và mạch lọc số tích hợp trên các đường tín hiệu bất đồng bộ đầu vào giúp chống hiện tượng bất định trạng thái (metastability), đảm bảo hệ thống vận hành ổn định trong môi trường nhiễu tần số cao.
- **Giao diện Bus Hệ thống Tiêu chuẩn:** Tích hợp sẵn cơ chế bắt tay giao tiếp dữ liệu thông qua Bus **TL-UL (TileLink Uncached Lite)** đặc trưng của OpenTitan hoặc Bus điều khiển Backend tùy biến (Address, Data, Write/Read Enable).
- **Tối ưu hóa tài nguyên:** Thiết kế dạng mô-đun hóa, dễ dàng tổng hợp (synthesis) trên cả thư viện ASIC chuẩn (Cell Library) lẫn kiến trúc định tuyến của FPGA mà không tốn nhiều tài nguyên cổng logic.

---

## 🏗 Kiến trúc Tổng thể (Block Diagram)

Mô-đun `spi_device` hoạt động dựa trên sự phối hợp đồng bộ giữa miền xung nhịp bus SPI ngoại vi và miền xung nhịp hệ thống nội bộ được thể hiện chi tiết qua sơ đồ khối dưới đây:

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
