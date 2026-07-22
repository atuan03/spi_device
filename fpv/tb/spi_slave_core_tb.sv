// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0
//
// Testbench module for spi_slave_core.
// Intended to be used with a formal tool.

module spi_slave_core_tb (
  input logic sys_clk,
  input logic sys_rst_n,
  input logic sclk_i,
  input logic cs_n_i,
  input logic mosi_i,
  output logic miso_o,
  input logic csr_fifo_mode,
  input logic csr_tx_we,
  input logic[7:0] csr_tx_wdata,
  input logic csr_rx_re,
  output logic[7:0] csr_rx_rdata,
  input logic[5:0] csr_buf_rd_idx,
  output logic[7:0] csr_buf_rdata,
  output logic status_tx_empty,
  output logic status_tx_full,
  output logic status_rx_empty,
  output logic status_rx_full,
  output logic intr_rx_overflow,
  output logic intr_cs_rise
);


  spi_slave_core dut (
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


endmodule : spi_slave_core_tb
