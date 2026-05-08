`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 03/28/2026 12:16:19 PM
// Design Name: 
// Module Name: top_module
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


// =============================================================
//  ICG_CELL - Integrated Clock Gate (glitch-free)
//  Latch captures gate_enable during clk=LOW phase only.
//  clk_gated = clk AND EN_Q  (EN_Q is latch output)
// =============================================================
module icg_cell (
    input  wire  clk,          // raw system clock
    input  wire  gate_enable,   // 1 = allow clock, 0 = freeze
    output wire  clk_gated      // gated clock to FSM flip-flops
);

    // Level-sensitive latch - transparent when clk=0
    // In synthesis: maps to ICG standard cell automatically
    reg EN_Q;

    always @(clk or gate_enable) begin
        if (!clk)                   // latch open during LOW phase
            EN_Q <= gate_enable;   // capture enable value
        // else: latch closed - EN_Q holds, no mid-pulse change
    end

    // AND gate: only pass clk when EN_Q=1
    assign clk_gated = clk & EN_Q;

endmodule
