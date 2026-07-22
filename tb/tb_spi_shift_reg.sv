`timescale 1ns/1ps

module tb_spi_frontend;

  //------------------------------------------------------------
  // Signals Declaration
  //------------------------------------------------------------
  logic sys_clk;
  logic sys_rst_n;

  // SPI Signals
  logic sclk_sync;
  logic cs_sync;
  logic mosi_sync;

  // Internal Wires
  logic sclk_rise;
  logic sclk_fall;

  // Shift Register Signals
  logic load;
  logic [7:0] miso_load_data;
  logic miso_o;
  logic [7:0] mosi_shift_reg_out;
  logic byte_done;

  // Loopback Control
  logic loopback_en;
  logic mosi_drive;
  
  // Mux logic for MOSI: Loopback MISO to MOSI when enabled
  assign mosi_sync = loopback_en ? miso_o : mosi_drive;

  //------------------------------------------------------------
  // Instantiations
  //------------------------------------------------------------
  spi_edge_detect u_edge_detect (
      .sys_clk   (sys_clk),
      .sys_rst_n (sys_rst_n),
      .sclk_sync (sclk_sync),
      .sclk_rise (sclk_rise),
      .sclk_fall (sclk_fall)
  );

  spi_shift_reg #(
      .WIDTH(8)
  ) u_shift_reg (
      .sys_clk        (sys_clk),
      .sys_rst_n      (sys_rst_n),
      .cs_sync        (cs_sync),
      .sclk_rise      (sclk_rise),
      .sclk_fall      (sclk_fall),
      .mosi_sync      (mosi_sync),
      .load           (load),
      .miso_load_data (miso_load_data),
      .miso_o         (miso_o),
      .mosi_shift_reg (mosi_shift_reg_out),
      .byte_done      (byte_done)
  );

  //------------------------------------------------------------
  // 100 MHz System Clock
  //------------------------------------------------------------
  initial sys_clk = 0;
  always #5 sys_clk = ~sys_clk;

  //------------------------------------------------------------
  // SPI Master Emulation Task
  //------------------------------------------------------------
  task automatic spi_master_transfer(
      input logic [7:0] tx_data,
      output logic [7:0] rx_data
  );
      integer i;
      begin
          cs_sync <= 1'b1; // Active High Chip Select
          
          for (i = 7; i >= 0; i--) begin
              // Master drives MOSI (MSB first)
              mosi_drive <= tx_data[i];

              // Wait half SCLK cycle
              repeat(4) @(posedge sys_clk);
              sclk_sync <= 1'b1; // Generate rising edge (Slave captures MOSI)

              // Wait half SCLK cycle
              repeat(4) @(posedge sys_clk);
              sclk_sync <= 1'b0; // Generate falling edge (Slave shifts MISO)
          end
          
          // Complete transfer, deassert Chip Select
          repeat(2) @(posedge sys_clk);
          cs_sync <= 1'b0;
          
          // Return data received from Slave's shift register
          rx_data = mosi_shift_reg_out; 
      end
  endtask

  //------------------------------------------------------------
  // Main Test Sequence
  //------------------------------------------------------------
  initial begin
      integer k;
      integer error_count;
      logic [7:0] rx_byte;
      logic byte_done_err;
      logic [7:0] test_data;
      logic [7:0] dummy_rx;

      // Initialize waveform dump
      $dumpfile("sim_spi_frontend.vcd");
      $dumpvars(0, tb_spi_frontend);

      // Initialize signals
      sys_rst_n      <= 0;
      sclk_sync      <= 0;
      cs_sync        <= 0;
      mosi_drive     <= 0;
      load           <= 0;
      miso_load_data <= 0;
      loopback_en    <= 0;

      repeat(5) @(posedge sys_clk);
      sys_rst_n <= 1;
      repeat(2) @(posedge sys_clk);

      //==================================================
      // TEST 1: Fixed 8'hA5 Transfer & byte_done Check
      //==================================================
      $display("\n==================================================");
      $display("TEST 1: Fixed 8'hA5 Transfer & byte_done Check");
      $display("==================================================");
      
      byte_done_err = 0;

      fork
          // Process 1: Master sends 8'hA5
          spi_master_transfer(8'hA5, rx_byte);
          
          // Process 2: Catch byte_done pulse and check width
          begin
              @(posedge byte_done); // Wait for byte_done to assert
              @(posedge sys_clk);   // Wait exactly 1 sys_clk cycle
              if (byte_done !== 1'b0) begin
                  byte_done_err = 1;
                  $display("-> [FAIL] byte_done asserted for more than 1 sys_clk cycle!");
              end else begin
                  $display("-> [PASS] byte_done asserted for exactly 1 sys_clk cycle.");
              end
          end
      join

      // Verify data integrity after 8 SCLK pulses
      if (rx_byte === 8'hA5)
          $display("-> [PASS] mosi_shift_reg == 8'hA5.");
      else
          $display("-> [FAIL] mosi_shift_reg = 8'h%h, expected 8'hA5.", rx_byte);

      //==================================================
      // TEST 2: Loopback MISO -> MOSI (25 transfers)
      //==================================================
      $display("\n==================================================");
      $display("TEST 2: Loopback Test (MISO -> MOSI, >= 20 transfers)");
      $display("==================================================");
      
      loopback_en <= 1'b1; // Enable Loopback via Testbench Mux
      error_count = 0;

      for (k = 0; k < 25; k++) begin
          // Generate random byte
          test_data = $urandom_range(0, 255);

          // Assert 'load' to push new byte into MISO Shift Register
          miso_load_data <= test_data;
          load <= 1'b1;
          @(posedge sys_clk);
          load <= 1'b0;

          // Run SPI cycle (mosi_drive is ignored due to loopback_en = 1)
          spi_master_transfer(8'h00, dummy_rx);

          // Compare loaded MISO data with data received via MOSI
          if (dummy_rx === test_data) begin
              $display("  Transfer %02d: TX=8'h%h, RX=8'h%h -> [PASS]", k+1, test_data, dummy_rx);
          end else begin
              $display("  Transfer %02d: TX=8'h%h, RX=8'h%h -> [FAIL]", k+1, test_data, dummy_rx);
              error_count++;
          end
      end

      if (error_count == 0)
          $display("-> [PASS] Loopback test successful: 25/25 data matches.");
      else
          $display("-> [FAIL] Loopback test failed with %0d errors.", error_count);

      $display("\n==================================================");
      $display("All SPI Frontend tests completed.");
      $display("==================================================");
      $finish;
  end

endmodule
