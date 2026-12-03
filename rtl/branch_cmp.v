`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/02 17:36:20
// Design Name: 
// Module Name: branch_cmp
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


module branch_cmp (
    input  wire [31:0] a,
    input  wire [31:0] b,

    output wire cmp_eq,
    output wire cmp_lt,
    output wire cmp_ltu
);

    assign cmp_eq = (a == b);
    assign cmp_lt = ($signed(a) < $signed(b));
    assign cmp_ltu = (a < b);

endmodule