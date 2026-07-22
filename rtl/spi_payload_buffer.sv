`timescale 1ns / 1ps
module spi_payload_buffer (
    input  logic       sys_clk,
    input  logic       sys_rst_n,

    // Giao tiếp với FSM (Cổng Ghi)
    input  logic       wr_en,     
    input  logic [6:0] wr_idx,    // Lưu ý: 7-bit để đếm được > 64
    input  logic [7:0] wr_data,
    output logic       overflow,  // Bật cờ nếu Master cố ghi byte thứ 65
    
    // Giao tiếp với CPU (Cổng Đọc)
    input  logic [5:0] rd_idx,    // Chỉ cần 6-bit vì CPU chỉ đọc trong vùng hợp lệ
    output logic [7:0] rd_data
);

    logic [7:0] mem [0:63];

    // Logic Ghi có bảo vệ chống đè (C6 Compliance)
    always_ff @(posedge sys_clk) begin
        if (wr_en && (wr_idx < 7'd64)) begin
            mem[wr_idx[5:0]] <= wr_data;
        end
        // Nếu wr_idx >= 64, mạch sẽ im lặng lờ đi byte mới (drop), bảo vệ nguyên vẹn 64 byte cũ.
    end

    // Mạch tổ hợp phát hiện tràn
    assign overflow = wr_en && (wr_idx >= 7'd64);

    // Mạch đọc độc lập
    assign rd_data = mem[rd_idx];

endmodule
