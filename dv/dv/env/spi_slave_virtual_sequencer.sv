// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

class spi_slave_virtual_sequencer extends dv_base_virtual_sequencer #(
    .CFG_T(spi_slave_env_cfg),
    .COV_T(spi_slave_env_cov)
  );
  `uvm_component_utils(spi_slave_virtual_sequencer)


  `uvm_component_new

endclass
