// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0
//
// Assertions for spi_slave_core.
// Intended to be used with a formal tool.

`include "prim_assert.sv"

module spi_slave_core_assert_fpv (
  input logic sys_clk,
  input logic sys_rst_n,
  input logic sclk_i,
  input logic cs_n_i,
  input logic mosi_i,
  input logic miso_o,
  input logic csr_fifo_mode,
  input logic csr_tx_we,
  input logic[7:0] csr_tx_wdata,
  input logic csr_rx_re,
  input logic[7:0] csr_rx_rdata,
  input logic[5:0] csr_buf_rd_idx,
  input logic[7:0] csr_buf_rdata,
  input logic status_tx_empty,
  input logic status_tx_full,
  input logic status_rx_empty,
  input logic status_rx_full,
  input logic intr_rx_overflow,
  input logic intr_cs_rise
);

  ///////////////////////////////
  // Declarations & Parameters //
  ///////////////////////////////

  /////////////////
  // Assumptions //
  /////////////////

  // `ASSUME(MyAssumption_M, ...)

  ////////////////////////
  // Forward Assertions //
  ////////////////////////

  // `ASSERT(MyFwdAssertion_A, ...)

  /////////////////////////
  // Backward Assertions //
  /////////////////////////

  // `ASSERT(MyBkwdAssertion_A, ...)

endmodule : spi_slave_core_assert_fpv
