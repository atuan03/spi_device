`timescale 1ns / 1ps
module spi_shift_reg #(
parameter WIDTH = 8
) (
	input logic sys_clk,
	input logic sys_rst_n,
	input logic cs_sync,
	input logic sclk_rise,
	input logic sclk_fall,
	input logic mosi_sync,
	input logic load, // nap song song byte moi cho MISO
	input logic [WIDTH-1:0] miso_load_data,
	output logic miso_o,
	output logic [WIDTH-1:0] mosi_shift_reg,
	output logic byte_done // 1 xung khi vua nhan/gui du 1 byte
);
logic [2:0] bit_cnt; // 0..7, MSB-first
logic [WIDTH-1:0] miso_shift_reg;
// MOSI capture (canh len)
always_ff @(posedge sys_clk or negedge sys_rst_n) begin
	if (!sys_rst_n) begin
		mosi_shift_reg <= '0; bit_cnt <= '0;
	end else if (cs_sync && sclk_rise) begin
		mosi_shift_reg <= {mosi_shift_reg[WIDTH-2:0], mosi_sync};
		bit_cnt <= bit_cnt + 1'b1;
	end else if (!cs_sync) begin
		bit_cnt <= '0;
	end
end
assign byte_done = cs_sync & sclk_rise & (bit_cnt == 3'(WIDTH-1));
// MISO generate (canh xuong)
always_ff @(posedge sys_clk or negedge sys_rst_n) begin
	if (!sys_rst_n) miso_shift_reg <= '0;
	else if (load) miso_shift_reg <= miso_load_data;
	else if (cs_sync && sclk_fall)
		miso_shift_reg <= {miso_shift_reg[WIDTH-2:0], 1'b0};
	end
assign miso_o = miso_shift_reg[WIDTH-1];
endmodule
