// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0
//

module spi_slave_core_bind_fpv;


  bind spi_slave_core spi_slave_core_assert_fpv i_spi_slave_core_assert_fpv (
    .sys_clk,
    .sys_rst_n,
    .sclk_i,
    .cs_n_i,
    .mosi_i,
    .miso_o,
    .csr_fifo_mode,
    .csr_tx_we,
    .csr_tx_wdata,
    .csr_rx_re,
    .csr_rx_rdata,
    .csr_buf_rd_idx,
    .csr_buf_rdata,
    .status_tx_empty,
    .status_tx_full,
    .status_rx_empty,
    .status_rx_full,
    .intr_rx_overflow,
    .intr_cs_rise
  );


  bind spi_slave_core tlul_assert #(
    .EndpointType("Device")
  ) i_tlul_assert_device (
    .clk_i,
    .rst_ni,
    .h2d  (tl_i),
    .d2h  (tl_o),
    .*
  );

  bind spi_slave_core spi_slave_core_csr_assert_fpv i_spi_slave_core_csr_assert_fpv (
    .clk_i,
    .rst_ni,
    .h2d    (tl_i),
    .d2h    (tl_o)
  );

endmodule : spi_slave_core_bind_fpv
