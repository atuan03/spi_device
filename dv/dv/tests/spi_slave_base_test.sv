// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

class spi_slave_base_test extends dv_base_test #(
    .CFG_T(spi_slave_env_cfg),
    .ENV_T(spi_slave_env)
  );

  `uvm_component_utils(spi_slave_base_test)
  `uvm_component_new

  // the base class dv_base_test creates the following instances:
  // spi_slave_env_cfg: cfg
  // spi_slave_env:     env

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg.has_ral = 1'b0;
  endfunction
  // the base class also looks up UVM_TEST_SEQ plusarg to create and run that seq in
  // the run_phase; as such, nothing more needs to be done

endclass : spi_slave_base_test
