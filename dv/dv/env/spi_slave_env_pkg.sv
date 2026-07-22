// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

package spi_slave_env_pkg;
  // dep packages
  import uvm_pkg::*;
  import top_pkg::*;
  import dv_utils_pkg::*;
  import dv_base_agent_pkg::*;
  import dv_lib_pkg::*;

  // macro includes
  `include "uvm_macros.svh"
  `include "dv_macros.svh"

  // parameters

  // types
  typedef dv_base_reg_block spi_slave_reg_block;

  // functions

  // package sources
  `include "spi_slave_env_cfg.sv"
  `include "spi_slave_env_cov.sv"
  `include "spi_slave_virtual_sequencer.sv"
  `include "spi_slave_scoreboard.sv"
  `include "spi_slave_env.sv"
  `include "spi_slave_vseq_list.sv"

endpackage
