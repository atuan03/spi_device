`timescale 1ns / 1ps
module spi_sync_2ff (
	input logic sys_clk,
	input logic sys_rst_n,
	input logic sclk_i,
	input logic cs_n_i,
	input logic mosi_i,
	output logic sclk_sync,
	output logic cs_sync, // active-high, da dao cs_n
	output logic mosi_sync
);
logic [1:0] sclk_meta, cs_meta, mosi_meta;
always_ff @(posedge sys_clk or negedge sys_rst_n) begin
	if (!sys_rst_n) begin
		sclk_meta <= '0; cs_meta <= '0; mosi_meta <= '0;
	end else begin
		sclk_meta <= {sclk_meta[0], sclk_i};
		cs_meta <= {cs_meta[0], ~cs_n_i};
		mosi_meta <= {mosi_meta[0], mosi_i};
	end
end
assign sclk_sync = sclk_meta[1];
assign cs_sync = cs_meta[1];
assign mosi_sync = mosi_meta[1];
endmodule

