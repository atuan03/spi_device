// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

class spi_slave_base_vseq extends dv_base_vseq #(
    .CFG_T               (spi_slave_env_cfg),
    .COV_T               (spi_slave_env_cov),
    .VIRTUAL_SEQUENCER_T (spi_slave_virtual_sequencer)
  );
  `uvm_object_utils(spi_slave_base_vseq)

  // various knobs to enable certain routines
  bit do_spi_slave_init = 1'b1;

  `uvm_object_new

  virtual task dut_init(string reset_kind = "HARD");
    super.dut_init();
    if (do_spi_slave_init) spi_slave_init();
  endtask

  virtual task dut_shutdown();
    // check for pending spi_slave operations and wait for them to complete
    // TODO
  endtask

  // setup basic spi_slave features
  virtual task spi_slave_init();
    `uvm_error(`gfn, "FIXME")
  endtask

endclass : spi_slave_base_vseq
