`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/02 14:58:20
// Design Name: 
// Module Name: alu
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


module alu (
    input  wire [31:0] alu_a,
    input  wire [31:0] alu_b,
    input  wire [3:0]  alu_op,

    output reg  [31:0] alu_result
);

    always @(*) begin
        // 默认输出，避免遗漏赋值。
        alu_result = 32'd0;

        case (alu_op)
            4'b0000: begin
                // ADD：结果保留低32位。
                alu_result = alu_a + alu_b;
            end
            
            4'b0001: begin
                //SUB
                alu_result = alu_a - alu_b;
            end
            
            4'b0010: begin
                //AND
                alu_result = alu_a & alu_b;
            end
            
            4'b0011: begin
                //OR
                alu_result = alu_a | alu_b;
            end
            
            4'b0100: begin
                //XOR
                alu_result = alu_a ^ alu_b;
            end
            
            4'b0101: begin
                //SLL
                alu_result = alu_a << alu_b[4:0];
            end
            
            4'b0110: begin
                //SRL
                alu_result = alu_a >> alu_b[4:0];
            end
            
            4'b0111: begin
                //SRA
                alu_result = $signed(alu_a) >>> alu_b[4:0];
            end
            
            4'b1000: begin
                //SLT
                alu_result = ($signed(alu_a) < $signed(alu_b));
            end
            
            4'b1001: begin
                //SLTU
                alu_result = (alu_a < alu_b);
            end
            
            default: begin
                alu_result = 32'd0;
            end
        endcase
    end

endmodule