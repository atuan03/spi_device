`timescale 1ns/1ps

module tb_spi_edge_detect;

  //------------------------------------------------------------
  // DUT Signals
  //------------------------------------------------------------
  logic sys_clk;
  logic sys_rst_n;
  logic sclk_sync;

  logic sclk_rise;
  logic sclk_fall;

  //------------------------------------------------------------
  // DUT
  //------------------------------------------------------------
  spi_edge_detect dut (
      .sys_clk   (sys_clk),
      .sys_rst_n (sys_rst_n),
      .sclk_sync (sclk_sync),
      .sclk_rise (sclk_rise),
      .sclk_fall (sclk_fall)
  );

  //------------------------------------------------------------
  // 100 MHz system clock
  //------------------------------------------------------------
  initial sys_clk = 0;
  always #5 sys_clk = ~sys_clk;

  //------------------------------------------------------------
  // Counters
  //------------------------------------------------------------
  integer rise_ref;
  integer fall_ref;
  integer rise_det;
  integer fall_det;

  //------------------------------------------------------------
  // Count reference edges
  //------------------------------------------------------------
  always @(posedge sclk_sync)
      rise_ref <= rise_ref + 1;

  always @(negedge sclk_sync)
      fall_ref <= fall_ref +1;

  //------------------------------------------------------------
  // Count detector outputs
  //------------------------------------------------------------
  always @(posedge sys_clk) begin
	if (sys_rst_n)begin
  	    if (sclk_rise)
        	  rise_det <= rise_det +1;

  	    if (sclk_fall)
        	  fall_det <= fall_det +1;
	end
  end

  //------------------------------------------------------------
  // Generate one SCLK frequency
  // div = 2  -> sys_clk/4
  // div = 4  -> sys_clk/8
  // div = 8  -> sys_clk/16
  // div =16  -> sys_clk/32
  //------------------------------------------------------------
  task automatic run_test(
      input integer div,
      input integer cycles
  );

      integer i;

      begin

          rise_ref = 0;
          fall_ref = 0;
          rise_det = 0;
          fall_det = 0;

          sclk_sync = 0;

          repeat(4) @(posedge sys_clk);

          $display("");
          $display("-----------------------------------------");
          $display("Testing SCLK = sys_clk/%0d", div*2);
          $display("-----------------------------------------");

          for (i=0; i<cycles; i=i+1) begin

              repeat(div) @(posedge sys_clk);
              sclk_sync <= ~sclk_sync;

          end

          repeat(4) @(posedge sys_clk);

          $display("Expected Rise : %0d", rise_ref);
          $display("Detected Rise : %0d", rise_det);
          $display("Expected Fall : %0d", fall_ref);
          $display("Detected Fall : %0d", fall_det);

          if ((rise_ref == rise_det) &&
              (fall_ref == fall_det))
              $display("RESULT : PASS");
          else
              $display("RESULT : FAIL");

      end

  endtask

  //------------------------------------------------------------
  // Test sequence
  //------------------------------------------------------------
  initial begin
	$dumpfile("sim_waves.vcd");
      $dumpvars(0, tb_spi_edge_detect);
      sys_rst_n = 0;
      sclk_sync = 0;

      rise_ref = 0;
      fall_ref = 0;
      rise_det = 0;
      fall_det = 0;

      repeat(5) @(posedge sys_clk);
      sys_rst_n = 1;

      run_test(2 ,20);   // sys_clk/4
      run_test(4 ,20);   // sys_clk/8
      run_test(8 ,20);   // sys_clk/16
      run_test(16,20);   // sys_clk/32

      $display("");
      $display("=========================================");
      $display("All edge detect tests completed.");
      $display("=========================================");

      $finish;

  end

endmodule
