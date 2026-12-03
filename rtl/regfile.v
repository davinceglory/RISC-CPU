`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/02 15:57:27
// Design Name: 
// Module Name: regfile
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////



module regfile (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        reg_we,
    input  wire [4:0]  rd,
    input  wire [31:0] wdata,

    input  wire [4:0]  rs1,
    input  wire [4:0]  rs2,
    output wire [31:0] rdata1,
    output wire [31:0] rdata2
);

    // 32个32位通用寄存器。
    reg [31:0] regs [0:31];
    integer i;

    // 同步低有效复位；普通写入只在时钟上升沿发生。
    always @(posedge clk) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1)
                regs[i] <= 32'd0;
        end
        else begin
            if(reg_we && rd)
                regs[rd] <= wdata;
        end
    end

    
    assign rdata1 = rs1 ? regs[rs1] : 32'd0;
    assign rdata2 = rs2 ? regs[rs2] : 32'd0;

endmodule
