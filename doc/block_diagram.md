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

    %% Ngoại vi vào CDC

    sclk --> sync_sclk

    cs --> sync_cs

    mosi --> sync_mosi

   

    %% CDC vào Edge Detect & FSM

    sync_sclk --> edge

    sync_cs --> edge

    sync_mosi --> edge

    edge --> fsm

   

    %% FSM ghi vào Backend

    fsm -->|"Ghi Data"| demux

    demux -->|"Mode = 1"| rx_fifo

    demux -->|"Mode = 0"| payload_buf

   

    %% Backend tương tác với Register File

    rx_fifo -->|"Đọc RX_DATA"| csr

    payload_buf -.->|"Đọc ngẫu nhiên"| csr

    csr -->|"Ghi TX_DATA"| tx_fifo

   

    %% Báo lỗi ngắt lên CSR

    rx_fifo -.->|"rx_full"| csr

    payload_buf -.->|"rx_overflow (C6)"| csr

   

    %% Backend xuất dữ liệu ra FSM

    tx_fifo --> mux

    payload_buf --> mux

    mux -->|"Mode = 1 / 0"| fsm

   

    %% FSM xuất ra chân vật lý

    fsm -->|"MISO Shift"| miso

   

    %% Giao tiếp với hệ thống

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


