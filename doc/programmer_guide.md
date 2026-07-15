## 3. TPM-Lite SPI Protocol & Header Format

In the current design phase (Phase 3), the SPI Slave implements a simplified protocol based on the TPM-Lite specification. Every SPI transaction must begin with a Header to define the data direction and target address before any payload is transferred.

### 3.1. Header Configuration (`HEADER_BYTES`)
* **Size:** `HEADER_BYTES` is locally parameterized in the FSM to **1 byte** (8 bits). 
* **Behavior:** Upon the assertion of Chip Select (`cs_sync`), the FSM transitions to the `ST_HEADER` state. It captures the very first byte received on the MOSI line into the internal `header_reg`. The payload phase (`ST_PAYLOAD`) strictly begins from the second byte onwards.

### 3.2. `header_reg` Bitfield Definition
The 8-bit header byte is decoded by the FSM as follows:

| Bit(s) | Field Name | Description / Function |
| :--- | :--- | :--- |
| **[7]** | `R/W` (Direction) | Defines the data direction for the subsequent payload:<br>- **`1` (Write):** Master writes data to the Slave. The FSM will route subsequent MOSI bytes to the **RX FIFO**.<br>- **`0` (Read):** Master reads data from the Slave. The FSM will fetch bytes from the **TX FIFO** and shift them out via MISO. |
| **[6:0]**| `CMD / ADDR` | Command code or internal Register Address. (Currently reserved/ignored by the FSM, to be fully utilized in the complete TPM specification). |

### 3.3. Interface with FIFO/Buffer (Step 5 Integration)
The FSM acts as the bridge between the SPI Front-end and the Backend FIFOs based on the `R/W` bit:
* **Write Transactions (Bit 7 = 1):** During `ST_PAYLOAD`, every time a byte is fully received (`byte_done`), the FSM asserts `rx_fifo_wr_en` to push the `mosi_shift_reg` data into the RX FIFO.
* **Read Transactions (Bit 7 = 0):** To meet strict SPI timing, immediately upon recognizing a Read command at the end of `ST_HEADER`, the FSM asserts `tx_fifo_rd_en` and `load` to **pre-fetch** the first byte from the TX FIFO into the MISO shift register. During `ST_PAYLOAD`, it continues to fetch the next byte upon every `byte_done` pulse.
