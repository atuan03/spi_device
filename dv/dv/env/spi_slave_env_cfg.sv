// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

class spi_slave_env_cfg extends dv_base_env_cfg;

  // ext component cfgs

  `uvm_object_utils_begin(spi_slave_env_cfg)
  `uvm_object_utils_end

  `uvm_object_new

  virtual function void initialize();
  endfunction

endclass
