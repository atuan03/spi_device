// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

class spi_slave_env extends dv_base_env #(
    .CFG_T              (spi_slave_env_cfg),
    .COV_T              (spi_slave_env_cov),
    .VIRTUAL_SEQUENCER_T(spi_slave_virtual_sequencer),
    .SCOREBOARD_T       (spi_slave_scoreboard)
  );
  `uvm_component_utils(spi_slave_env)

  `uvm_component_new

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
  endfunction

endclass
