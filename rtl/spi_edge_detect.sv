`timescale 1ns / 1ps
module spi_edge_detect (
	input logic sys_clk,
	input logic sys_rst_n,
	input logic sclk_sync,
	output logic sclk_rise,
	output logic sclk_fall
);
logic sclk_d;
always_ff @(posedge sys_clk or negedge sys_rst_n)
	if (!sys_rst_n) sclk_d <= 1'b0;
	else sclk_d <= sclk_sync;
assign sclk_rise = sclk_sync & ~sclk_d;
assign sclk_fall = ~sclk_sync & sclk_d;
endmodule
