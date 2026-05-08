`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 03/28/2026 12:22:51 PM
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


module interrupt_controller (
    // ---- System ----
    input  wire        clk,          // system clock
    input  wire        rst_n,        // active-low sync reset

    // ---- Peripheral IRQ lines ----
    input  wire [7:0] irq,          // irq[0]=highest priority

    // ---- CPU mask interface ----
    input  wire [7:0] mask_in,      // mask value to write
    input  wire        cpu_write,    // 1-cycle strobe: load mask_in

    // ---- CPU handshake ----
    input  wire        ack,          // CPU ack pulse (1 cycle)
    output reg         int_req,      // interrupt request to CPU
    output reg  [2:0] int_id        // interrupt ID for CPU vector table
);

// =====================================================================
//  PARAMETERS - FSM state encoding (one-hot or binary, binary here)
// =====================================================================
localparam [2:0]
    IDLE     = 3'b000,  // waiting - clock gate OFF
    CHECK    = 3'b001,  // validate irq_present (1-cycle debounce)
    SERVE    = 3'b010,  // latch irq_id, assert int_req
    WAIT_ACK = 3'b011,  // hold int_req HIGH, wait for CPU ack
    CLEAR    = 3'b100;  // deassert int_req, loop back to CHECK

// =====================================================================
//  INTERNAL SIGNALS
// =====================================================================
reg  [7:0] mask_reg;        // mask register (software controlled)
wire [7:0] effective_irq;   // combinational: irq & mask_reg
wire        irq_present;     // combinational: |effective_irq
wire [2:0] irq_id;          // priority encoder output (combinational)
reg  [2:0] state;           // FSM current state
reg         gate_enable;     // clock gate control signal
wire        clk_gated;       // gated clock from ICG cell

// =====================================================================
//  BLOCK 1 - MASK REGISTER
//  Loaded by CPU via cpu_write strobe. Defaults to 0xFF (all enabled).
// =====================================================================
always @(posedge clk) begin
    if (!rst_n)
        mask_reg <= 8'hFF;           // reset: all IRQs enabled
    else if (cpu_write)
        mask_reg <= mask_in;         // CPU writes new mask
end

// =====================================================================
//  BLOCK 2 - EFFECTIVE IRQ & irq_present
//  Pure combinational - no clock, no register.
//  Updates within the same cycle whenever irq or mask_reg changes.
// =====================================================================
assign effective_irq = irq & mask_reg;  // 8 AND gates
assign irq_present   = |effective_irq;  // 8-input OR reduction

// =====================================================================
//  BLOCK 3 - PRIORITY ENCODER (fixed priority, irq[0] wins)
//  casez allows 'don't care' bits (?) so lower-index bits take priority.
//  Combinational - result available in same cycle as effective_irq.
// =====================================================================
reg [2:0] irq_id_comb;

always @(*) begin
    casez (effective_irq)
        8'b???????1: irq_id_comb = 3'd0;  // IRQ0 - Timer (highest)
        8'b??????10: irq_id_comb = 3'd1;  // IRQ1 - UART
        8'b?????100: irq_id_comb = 3'd2;  // IRQ2 - DMA
        8'b????1000: irq_id_comb = 3'd3;  // IRQ3 - Keyboard
        8'b???10000: irq_id_comb = 3'd4;  // IRQ4 - Mouse
        8'b??100000: irq_id_comb = 3'd5;  // IRQ5 - Disk
        8'b?1000000: irq_id_comb = 3'd6;  // IRQ6 - Network
        8'b10000000: irq_id_comb = 3'd7;  // IRQ7 - USB (lowest)
        default:     irq_id_comb = 3'd0;  // no interrupt
    endcase
end

assign irq_id = irq_id_comb;

// =====================================================================
//  BLOCK 4 - GATE ENABLE LOGIC
//  gate_enable=1 whenever FSM is NOT in IDLE (or just about to wake).
//  Also goes HIGH combinationally when irq_present rises from IDLE.
// =====================================================================
always @(*) begin
    if (state == IDLE)
        gate_enable = irq_present;    // wake when interrupt arrives
    else
        gate_enable = 1'b1;           // keep alive during active states
end

// =====================================================================
//  BLOCK 5 - ICG CELL INSTANTIATION
//  clk_gated drives all FSM flip-flops below.
// =====================================================================
icg_cell u_icg (
    .clk        (clk),
    .gate_enable(gate_enable),
    .clk_gated  (clk_gated)
);

// =====================================================================
//  BLOCK 6 - FSM (clocked on clk_gated - power saving core)
//
//  State transitions:
//   IDLE ──(irq_present)──► CHECK ──(irq_present)──► SERVE ──► WAIT_ACK
//   IDLE ◄──(no irq)────── CHECK
//   WAIT_ACK ──(ack)──► CLEAR ──► CHECK
//   CHECK ──► IDLE (if still no irq after CLEAR)
// =====================================================================
always @(posedge clk_gated or negedge rst_n) begin
    if (!rst_n) begin
        // Synchronous reset - all outputs cleared
        state   <= IDLE;
        int_req <= 1'b0;
        int_id  <= 3'b000;
    end else begin
        case (state)

            IDLE: begin
                // gate_enable=irq_present (combinational above)
                // clk_gated starts toggling → this block executes
                // → on next edge we are in CHECK
                int_req <= 1'b0;
                int_id  <= 3'b000;
                if (irq_present)
                    state <= CHECK;
            end

            CHECK: begin
                // 1-cycle validation stage.
                // If IRQ is still present → proceed. Else → back to IDLE.
                // Acts as a 1-cycle debounce for glitchy IRQ lines.
                if (irq_present)
                    state <= SERVE;
                else
                    state <= IDLE;   // was a glitch - sleep again
            end

            SERVE: begin
                // Latch the highest-priority IRQ ID into int_id register.
                // Assert int_req to signal the CPU.
                // Immediately move to WAIT_ACK on next edge.
                int_req <= 1'b1;
                int_id  <= irq_id;     // latch from priority encoder
                state   <= WAIT_ACK;
            end

            WAIT_ACK: begin
                // Hold int_req and int_id stable.
                // CPU is saving context (stack push), then reads int_id,
                // then sends ack=1 pulse. This may take many cycles.
                if (ack)
                    state <= CLEAR;
                // else: hold - do nothing
            end

            CLEAR: begin
                // Deassert int_req. Clear int_id.
                // Loop back to CHECK - if more IRQs are pending,
                // CHECK will see irq_present=1 and go to SERVE again.
                // If no more IRQs, CHECK returns to IDLE (gate closes).
                int_req <= 1'b0;
                int_id  <= 3'b000;
                state   <= CHECK;
            end

            default: state <= IDLE;  // safety - unreachable
        endcase
    end
end

endmodule

